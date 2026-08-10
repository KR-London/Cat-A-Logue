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
            ),
            analysisFailed: false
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

    @Test func unclassifiablePhotoAsksForReviewButIsNotRejected() async {
        let store = TestStore(
            initialState: CaptureFeature.State(imageData: Data([9]), cats: [])
        ) {
            CaptureFeature()
        }

        await store.send(.analysisResponse(
            catFeaturePrint: nil,
            featurePrint: Data([1]),
            classification: nil,
            suggestion: nil,
            analysisFailed: false
        )) {
            $0.isAnalyzing = false
            $0.featurePrintData = Data([1])
            // Unsure of the kind, so we ask the user to confirm the catalogue — but the photo is
            // still fully usable (not rejected), so they can save it as a new entry.
            $0.needsClassificationReview = true
            $0.showNotACatWarning = false
            $0.selection = .newCat
        }
    }

    @Test func failedAnalysisIsSurfacedButKeepsThePhotoSavable() async {
        let store = TestStore(
            initialState: CaptureFeature.State(imageData: Data([9]), cats: [], catalogueKind: .cats)
        ) {
            CaptureFeature()
        }

        // Vision's ML stack is unavailable (e.g. in the simulator): everything comes back nil, but
        // the flag distinguishes this from "no animal found" and the photo stays usable.
        await store.send(.analysisResponse(
            catFeaturePrint: nil,
            featurePrint: nil,
            classification: nil,
            suggestion: nil,
            analysisFailed: true
        )) {
            $0.isAnalyzing = false
            $0.analysisFailed = true
            $0.needsClassificationReview = true
            $0.showNotACatWarning = false
            $0.selection = .newCat
        }

        #expect(store.state.isRejected == false)
    }

    @Test func lowClassificationConfidenceStillRoutesToDetectedCatalogue() async {
        let store = TestStore(
            initialState: CaptureFeature.State(imageData: Data([9]), cats: [], catalogueKind: .cats)
        ) {
            CaptureFeature()
        }

        await store.send(.analysisResponse(
            catFeaturePrint: Data([2]),
            featurePrint: Data([1]),
            classification: AnimalClassification(catalogueKind: .dogs, confidence: 0.20),
            suggestion: nil,
            analysisFailed: false
        )) {
            $0.isAnalyzing = false
            $0.catFeaturePrintData = Data([2])
            $0.featurePrintData = Data([1])
            $0.classification = AnimalClassification(catalogueKind: .dogs, confidence: 0.20)
            $0.selectedCatalogueKind = .dogs
            $0.showNotACatWarning = true
            $0.selection = .newCat
        }
    }

    @Test func existingSuggestionAvoidsRejectingLowConfidenceClassification() async {
        let catID = UUID.mock(0)
        let existing = Cat(id: catID, name: "Whiskers")
        let suggestion = MatchSuggestion(
            catID: catID,
            catVisualDistance: 0.2,
            sceneVisualDistance: nil,
            score: 0.80
        )
        let store = TestStore(
            initialState: CaptureFeature.State(imageData: Data([9]), cats: [existing], catalogueKind: .cats)
        ) {
            CaptureFeature()
        }

        await store.send(.analysisResponse(
            catFeaturePrint: Data([2]),
            featurePrint: Data([1]),
            classification: AnimalClassification(catalogueKind: .cats, confidence: 0.10),
            suggestion: suggestion,
            analysisFailed: false
        )) {
            $0.isAnalyzing = false
            $0.catFeaturePrintData = Data([2])
            $0.featurePrintData = Data([1])
            $0.classification = AnimalClassification(catalogueKind: .cats, confidence: 0.10)
            $0.showNotACatWarning = false
            $0.suggestion = suggestion
            $0.selection = .existingCat(catID)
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
