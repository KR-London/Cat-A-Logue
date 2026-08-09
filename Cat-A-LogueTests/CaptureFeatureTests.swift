import ComposableArchitecture
import Foundation
import Testing

@testable import Cat_A_Logue

@MainActor
struct CaptureFeatureTests {
    @Test func analysisSuggestsAndPreselectsTheMatchingCat() async {
        let catID = UUID.mock(0)
        let existing = Cat(
            id: catID,
            name: "Whiskers",
            sightings: [
                Sighting(
                    id: .mock(1),
                    date: Date(timeIntervalSince1970: 0),
                    photoFileName: "whiskers.jpg",
                    featurePrintData: Data([1])
                )
            ]
        )

        let store = TestStore(
            initialState: CaptureFeature.State(imageData: Data([9]), cats: [existing])
        ) {
            CaptureFeature()
        }

        await store.send(.analysisResponse(
            catFeaturePrint: Data([2]),
            featurePrint: Data([1]),
            classification: AnimalClassification(catalogueKind: .cats, confidence: 0.90),
            suggestion: MatchSuggestion(
                catID: catID,
                catVisualDistance: 0.1,
                sceneVisualDistance: 0.2,
                score: 0.92
            )
        )) {
            $0.isAnalyzing = false
            $0.catFeaturePrintData = Data([2])
            $0.featurePrintData = Data([1])
            $0.classification = AnimalClassification(catalogueKind: .cats, confidence: 0.90)
            $0.showNotACatWarning = false
            $0.suggestion = MatchSuggestion(
                catID: catID,
                catVisualDistance: 0.1,
                sceneVisualDistance: 0.2,
                score: 0.92
            )
            $0.selection = .existingCat(catID)
        }
    }

    @Test func warnsWhenNoCatIsDetectedAndDefaultsToNewCat() async {
        let store = TestStore(
            initialState: CaptureFeature.State(imageData: Data([9]), cats: [])
        ) {
            CaptureFeature()
        }

        await store.send(.analysisResponse(
            catFeaturePrint: nil,
            featurePrint: Data([1]),
            classification: nil,
            suggestion: nil
        )) {
            $0.isAnalyzing = false
            $0.featurePrintData = Data([1])
            $0.needsClassificationReview = true
            $0.isRejected = true
            $0.showNotACatWarning = false
            $0.selection = .newCat
        }
    }

    @Test func savingANewCatEmitsAddSightingDelegate() async {
        let store = TestStore(
            initialState: {
                var state = CaptureFeature.State(imageData: Data([9]), cats: [])
                state.isAnalyzing = false
                state.selection = .newCat
                state.draftName = "  Milo  "
                state.draftNotes = "  Likes the shed roof.  "
                state.catFeaturePrintData = Data([2])
                state.featurePrintData = Data([1])
                return state
            }()
        ) {
            CaptureFeature()
        }

        await store.send(.saveButtonTapped)
        await store.receive(.delegate(.addSighting(CaptureFeature.AddSightingRequest(
            imageData: Data([9]),
            coordinate: nil,
            notes: "Likes the shed roof.",
            catFeaturePrintData: Data([2]),
            featurePrintData: Data([1]),
            catalogueKind: .cats,
            target: .newCat(name: "Milo", breed: "", stats: CatStats())
        ))))
    }
}
