import ComposableArchitecture
import Foundation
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
    /// Generates an archived `VNFeaturePrintObservation` for the given image data.
    var featurePrint: @Sendable (_ imageData: Data) async throws -> Data
    /// Visual distance between two archived feature prints. Smaller = more similar.
    var distance: @Sendable (_ lhs: Data, _ rhs: Data) throws -> Float
    /// Whether Vision recognises a cat in the image.
    var containsCat: @Sendable (_ imageData: Data) async throws -> Bool
}

extension ImageAnalysisClient: DependencyKey {
    static let liveValue = ImageAnalysisClient(
        featurePrint: { imageData in
            let request = VNGenerateImageFeaturePrintRequest()
            try VNImageRequestHandler(data: imageData).perform([request])
            guard let observation = request.results?.first else {
                throw ImageAnalysisError.featurePrintUnavailable
            }
            return try NSKeyedArchiver.archivedData(withRootObject: observation, requiringSecureCoding: true)
        },
        distance: { lhs, rhs in
            let lhsObservation = try unarchiveFeaturePrint(lhs)
            let rhsObservation = try unarchiveFeaturePrint(rhs)
            var value: Float = 0
            try lhsObservation.computeDistance(&value, to: rhsObservation)
            return value
        },
        containsCat: { imageData in
            let request = VNRecognizeAnimalsRequest()
            try VNImageRequestHandler(data: imageData).perform([request])
            let objects = request.results ?? []
            return objects.contains { object in
                object.labels.contains { $0.identifier.caseInsensitiveCompare("cat") == .orderedSame }
            }
        }
    )

    /// Fails on use; tests override only the endpoints they exercise.
    static let testValue = ImageAnalysisClient()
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
