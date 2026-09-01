import ComposableArchitecture
import CoreGraphics
import Foundation
import ImageIO
import Vision

/// Errors surfaced by on-device image analysis.
enum ImageAnalysisError: Error, Equatable {
    case featurePrintUnavailable
    case invalidImageData
}

/// On-device image analysis used to (a) confirm a photo actually contains a cat and (b) produce and
/// compare feature prints so photos of the same subject can be grouped.
@DependencyClient
struct ImageAnalysisClient: Sendable {
    /// Generates an archived `VNFeaturePrintObservation` for the whole image.
    var featurePrint: @Sendable (_ imageData: Data) async throws -> Data
    /// Generates an archived `VNFeaturePrintObservation` for the detected cat crop, falling back to
    /// the whole image when Vision doesn't localize a cat (e.g. bird/dog photos) — see `catCrop`.
    var catFeaturePrint: @Sendable (_ imageData: Data) async throws -> Data
    /// Visual distance between two archived feature prints. Smaller = more similar.
    var distance: @Sendable (_ lhs: Data, _ rhs: Data) throws -> Float
    /// Best catalogue classification Vision can infer from the image.
    var classifyCatalogue: @Sendable (_ imageData: Data) async throws -> AnimalClassification?
    /// Whether Vision recognises a cat in the image.
    var containsCat: @Sendable (_ imageData: Data) async throws -> Bool
}

extension ImageAnalysisClient: DependencyKey {
    static let liveValue = ImageAnalysisClient(
        featurePrint: { imageData in
            try archivedFeaturePrint(for: imageData)
        },
        catFeaturePrint: { imageData in
            if let croppedImage = try catCrop(from: imageData) {
                return try archivedFeaturePrint(for: croppedImage)
            }
            return try archivedFeaturePrint(for: imageData)
        },
        distance: { lhs, rhs in
            let lhsObservation = try unarchiveFeaturePrint(lhs)
            let rhsObservation = try unarchiveFeaturePrint(rhs)
            var value: Float = 0
            try lhsObservation.computeDistance(&value, to: rhsObservation)
            return value
        },
        classifyCatalogue: { imageData in
            try catalogueClassification(in: imageData)
        },
        containsCat: { imageData in
            try catObservation(in: imageData) != nil
        }
    )

    /// Fails on use; tests override only the endpoints they exercise.
    static let testValue = ImageAnalysisClient()
}

private func archivedFeaturePrint(for imageData: Data) throws -> Data {
    let request = VNGenerateImageFeaturePrintRequest()
    try VNImageRequestHandler(data: imageData).perform([request])
    guard let observation = request.results?.first else {
        throw ImageAnalysisError.featurePrintUnavailable
    }
    return try archiveFeaturePrint(observation)
}

private func archivedFeaturePrint(for image: CGImage) throws -> Data {
    let request = VNGenerateImageFeaturePrintRequest()
    try VNImageRequestHandler(cgImage: image).perform([request])
    guard let observation = request.results?.first else {
        throw ImageAnalysisError.featurePrintUnavailable
    }
    return try archiveFeaturePrint(observation)
}

private func archiveFeaturePrint(_ observation: VNFeaturePrintObservation) throws -> Data {
    try NSKeyedArchiver.archivedData(withRootObject: observation, requiringSecureCoding: true)
}

private func catalogueClassification(in imageData: Data) throws -> AnimalClassification? {
    let animalObservations = try animalObservations(in: imageData)
    let imageClassifications = try imageClassifications(in: imageData)
    var candidates: [AnimalClassification] = []

    for kind in CatalogueKind.allCases {
        if let confidence = animalObservations
            .compactMap({ animalClassificationConfidence(for: kind, in: $0) })
            .max() {
            candidates.append(AnimalClassification(catalogueKind: kind, confidence: confidence))
        }
        if let confidence = imageClassificationConfidence(for: kind, in: imageClassifications) {
            candidates.append(AnimalClassification(catalogueKind: kind, confidence: confidence))
        }
    }

    return candidates.max { $0.confidence < $1.confidence }
}

private func animalObservation(
    in imageData: Data,
    matching kind: CatalogueKind
) throws -> VNRecognizedObjectObservation? {
    try animalObservations(in: imageData)
        .filter { animalClassificationConfidence(for: kind, in: $0) != nil }
        .max { $0.confidence < $1.confidence }
}

private func animalObservations(in imageData: Data) throws -> [VNRecognizedObjectObservation] {
    let request = VNRecognizeAnimalsRequest()
    try VNImageRequestHandler(data: imageData).perform([request])
    return request.results ?? []
}

private func animalClassificationConfidence(
    for kind: CatalogueKind,
    in observation: VNRecognizedObjectObservation
) -> Double? {
    observation.labels
        .filter { matchesCatalogueKeyword($0.identifier, for: kind) }
        .map { Double($0.confidence) }
        .max()
}

private func imageClassifications(in imageData: Data) throws -> [VNClassificationObservation] {
    let request = VNClassifyImageRequest()
    try VNImageRequestHandler(data: imageData).perform([request])
    return request.results ?? []
}

private func imageClassificationConfidence(
    for kind: CatalogueKind,
    in observations: [VNClassificationObservation]
) -> Double? {
    observations
        .filter { matchesCatalogueKeyword($0.identifier, for: kind) }
        .map { Double($0.confidence) }
        .max()
}

private func matchesCatalogueKeyword(_ identifier: String, for kind: CatalogueKind) -> Bool {
    let normalized = identifier.lowercased()
    return catalogueKeywords(for: kind).contains { normalized.contains($0) }
}

private func catalogueKeywords(for kind: CatalogueKind) -> [String] {
    switch kind {
    case .cats:
        return [
            "cat", "kitten", "feline", "tabby", "siamese", "persian", "ragdoll", "maine coon",
            "british shorthair", "egyptian", "tortoiseshell", "calico"
        ]
    case .birds:
        return [
            "bird", "sparrow", "robin", "crow", "raven", "duck", "goose", "swan", "gull", "owl",
            "hawk", "eagle", "falcon", "parrot", "pigeon", "dove", "chicken", "hen", "finch"
        ]
    case .dogs:
        return [
            "dog", "puppy", "canine", "hound", "retriever", "terrier", "spaniel", "poodle",
            "shepherd", "chihuahua", "corgi", "bulldog", "beagle", "collie", "husky", "dachshund"
        ]
    }
}

private func catObservation(in imageData: Data) throws -> VNRecognizedObjectObservation? {
    try animalObservation(in: imageData, matching: .cats)
}

private func catCrop(from imageData: Data) throws -> CGImage? {
    guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
          let observation = try catObservation(in: imageData) else {
        return nil
    }

    let cropRect = pixelCropRect(
        forVisionBoundingBox: observation.boundingBox,
        imageWidth: image.width,
        imageHeight: image.height
    )
    return image.cropping(to: cropRect)
}

private func pixelCropRect(
    forVisionBoundingBox boundingBox: CGRect,
    imageWidth: Int,
    imageHeight: Int
) -> CGRect {
    let width = CGFloat(imageWidth)
    let height = CGFloat(imageHeight)
    let expanded = boundingBox.insetBy(dx: -boundingBox.width * 0.15, dy: -boundingBox.height * 0.15)
    let normalized = expanded.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))

    return CGRect(
        x: normalized.minX * width,
        y: (1 - normalized.maxY) * height,
        width: normalized.width * width,
        height: normalized.height * height
    ).integral
}

/// Restores a `VNFeaturePrintObservation` archived by ``ImageAnalysisClient``.
private func unarchiveFeaturePrint(_ data: Data) throws -> VNFeaturePrintObservation {
    guard let observation = try NSKeyedUnarchiver.unarchivedObject(
        ofClass: VNFeaturePrintObservation.self, from: data
    ) else {
        throw ImageAnalysisError.featurePrintUnavailable
    }
    return observation
}

extension DependencyValues {
    var imageAnalysis: ImageAnalysisClient {
        get { self[ImageAnalysisClient.self] }
        set { self[ImageAnalysisClient.self] = newValue }
    }
}
