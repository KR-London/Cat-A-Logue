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
/// compare feature prints so photos of the same cat can be grouped.
@DependencyClient
struct ImageAnalysisClient: Sendable {
    /// Generates an archived `VNFeaturePrintObservation` for the whole image.
    var featurePrint: @Sendable (_ imageData: Data) async throws -> Data
    /// Generates an archived `VNFeaturePrintObservation` for the detected cat crop.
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
            try animalObservation(in: imageData, matching: .cats) != nil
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
    var candidates: [AnimalClassification] = []

    if let cat = try animalObservation(in: imageData, matching: .cats),
       let confidence = classificationConfidence(for: .cats, in: cat) {
        candidates.append(AnimalClassification(catalogueKind: .cats, confidence: confidence))
    }
    if let dog = try animalObservation(in: imageData, matching: .dogs),
       let confidence = classificationConfidence(for: .dogs, in: dog) {
        candidates.append(AnimalClassification(catalogueKind: .dogs, confidence: confidence))
    }
    if let birdConfidence = try birdClassificationConfidence(in: imageData) {
        candidates.append(AnimalClassification(catalogueKind: .birds, confidence: birdConfidence))
    }

    return candidates.max { $0.confidence < $1.confidence }
}

private func animalObservation(
    in imageData: Data,
    matching kind: CatalogueKind
) throws -> VNRecognizedObjectObservation? {
    let request = VNRecognizeAnimalsRequest()
    try VNImageRequestHandler(data: imageData).perform([request])
    return request.results?
        .filter { classificationConfidence(for: kind, in: $0) != nil }
        .max { $0.confidence < $1.confidence }
}

private func classificationConfidence(
    for kind: CatalogueKind,
    in observation: VNRecognizedObjectObservation
) -> Double? {
    let identifier: String
    switch kind {
    case .cats:
        identifier = "cat"
    case .dogs:
        identifier = "dog"
    case .birds:
        return nil
    }

    return observation.labels
        .first { $0.identifier.caseInsensitiveCompare(identifier) == .orderedSame }
        .map { Double($0.confidence * observation.confidence) }
}

private func birdClassificationConfidence(in imageData: Data) throws -> Double? {
    let request = VNClassifyImageRequest()
    try VNImageRequestHandler(data: imageData).perform([request])
    return request.results?
        .filter { $0.identifier.localizedCaseInsensitiveContains("bird") }
        .map { Double($0.confidence) }
        .max()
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
