import ComposableArchitecture
import Foundation

/// Drives the "new sighting" flow: analyse a freshly captured photo, suggest which known cat it is
/// (or a new cat), let the user confirm/override, then hand the confirmed sighting to the parent.
@Reducer
struct CaptureFeature {
    @ObservableState
    struct State: Equatable {
        /// The captured photo being catalogued.
        var imageData: Data
        /// Read-only snapshot of the current catalogue, used only to rank matches.
        var cats: IdentifiedArrayOf<Cat>

        var isAnalyzing = true
        var showNotACatWarning = false
        var coordinate: Coordinate?
        var catFeaturePrintData: Data?
        var featurePrintData: Data?
        var suggestion: MatchSuggestion?
        var catalogueKind: CatalogueKind
        var selectedCatalogueKind: CatalogueKind
        var classification: AnimalClassification?
        var needsClassificationReview = false
        var isRejected = false
        var matchThreshold = 0.70

        var selection: Selection = .newCat
        var draftName = ""
        var draftBreed = ""
        var draftNotes = ""
        var draftStats = CatStats()

        init(
            imageData: Data,
            cats: IdentifiedArrayOf<Cat> = [],
            catalogueKind: CatalogueKind = .cats,
            matchThreshold: Double = 0.70
        ) {
            self.imageData = imageData
            self.cats = cats
            self.catalogueKind = catalogueKind
            self.selectedCatalogueKind = catalogueKind
            self.matchThreshold = matchThreshold
        }

        /// Whether the new photo attaches to an existing cat or creates a new one.
        enum Selection: Equatable {
            case existingCat(Cat.ID)
            case newCat
        }

        /// The cat the matcher suggested, if any.
        var suggestedCat: Cat? {
            guard let suggestion else { return nil }
            return cats[id: suggestion.catID]
        }

        /// A save is valid when the sighting is accepted and either attaches to an existing cat or a new cat has a non-blank name.
        var canSave: Bool {
            guard !isRejected else { return false }
            switch selection {
            case .existingCat:
                return true
            case .newCat:
                return !draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
        }
    }

    enum Action: BindableAction, Equatable {
        case binding(BindingAction<State>)
        case task
        case locationResponse(Coordinate?)
        case analysisResponse(
            catFeaturePrint: Data?,
            featurePrint: Data?,
            classification: AnimalClassification?,
            suggestion: MatchSuggestion?
        )
        case selectCatalogueKind(CatalogueKind)
        case rejectClassificationChanged(Bool)
        case selectCat(State.Selection)
        case saveButtonTapped
        case cancelButtonTapped
        case delegate(Delegate)

        enum Delegate: Equatable {
            case addSighting(AddSightingRequest)
        }
    }

    /// Everything the parent needs to persist a confirmed sighting.
    struct AddSightingRequest: Equatable {
        var imageData: Data
        var coordinate: Coordinate?
        var notes: String
        var catFeaturePrintData: Data?
        var featurePrintData: Data?
        var catalogueKind: CatalogueKind
        var target: Target

        enum Target: Equatable {
            case existing(Cat.ID)
            case newCat(name: String, breed: String, stats: CatStats)
        }
    }

    var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .task:
                @Dependency(\.imageAnalysis) var imageAnalysis
                @Dependency(\.locationClient) var locationClient
                state.isAnalyzing = true
                let imageData = state.imageData
                let cats = state.cats
                let matcher = CatMatcher(minimumCatSimilarity: state.matchThreshold)
                let catFeaturePrint = imageAnalysis.catFeaturePrint
                let featurePrint = imageAnalysis.featurePrint
                let classifyCatalogue = imageAnalysis.classifyCatalogue
                let distance = imageAnalysis.distance
                let currentLocation = locationClient.currentLocation
                return .run { send in
                    let classification = try? await classifyCatalogue(imageData)
                    let catFeaturePrint = try? await catFeaturePrint(imageData)
                    let featurePrint = try? await featurePrint(imageData)
                    let suggestion = matcher.bestMatch(
                        candidateCatFeaturePrint: catFeaturePrint,
                        candidateSceneFeaturePrint: featurePrint,
                        candidateCoordinate: nil,
                        cats: cats,
                        distance: { try distance($0, $1) }
                    )
                    await send(.analysisResponse(
                        catFeaturePrint: catFeaturePrint,
                        featurePrint: featurePrint,
                        classification: classification,
                        suggestion: suggestion
                    ))

                    let coordinate = try? await currentLocation()
                    await send(.locationResponse(coordinate))
                }

            case let .locationResponse(coordinate):
                state.coordinate = coordinate
                return .none

            case let .analysisResponse(catFeaturePrint, featurePrint, classification, suggestion):
                state.isAnalyzing = false
                state.catFeaturePrintData = catFeaturePrint
                state.featurePrintData = featurePrint
                state.classification = classification
                let confidentKind = classification?.confidence ?? 0 >= state.matchThreshold
                state.needsClassificationReview = !confidentKind
                state.isRejected = !confidentKind
                state.selectedCatalogueKind = confidentKind ? classification?.catalogueKind ?? state.catalogueKind : state.catalogueKind
                state.showNotACatWarning = state.selectedCatalogueKind != .cats
                let suggestionIsForCurrentCatalogue = state.selectedCatalogueKind == state.catalogueKind
                state.suggestion = suggestionIsForCurrentCatalogue ? suggestion : nil
                // Default to the suggested item so the common case is a single tap to confirm.
                state.selection = state.suggestion.map { .existingCat($0.catID) } ?? .newCat
                return .none

            case let .selectCatalogueKind(kind):
                state.selectedCatalogueKind = kind
                state.isRejected = false
                state.suggestion = nil
                state.selection = .newCat
                return .none

            case let .rejectClassificationChanged(isRejected):
                state.isRejected = isRejected
                return .none

            case let .selectCat(selection):
                state.selection = selection
                return .none

            case .saveButtonTapped:
                guard state.canSave else { return .none }
                let target: AddSightingRequest.Target
                switch state.selection {
                case let .existingCat(id):
                    target = .existing(id)
                case .newCat:
                    target = .newCat(
                        name: state.draftName.trimmingCharacters(in: .whitespacesAndNewlines),
                        breed: state.draftBreed.trimmingCharacters(in: .whitespacesAndNewlines),
                        stats: state.draftStats
                    )
                }
                let request = AddSightingRequest(
                    imageData: state.imageData,
                    coordinate: state.coordinate,
                    notes: state.draftNotes.trimmingCharacters(in: .whitespacesAndNewlines),
                    catFeaturePrintData: state.catFeaturePrintData,
                    featurePrintData: state.featurePrintData,
                    catalogueKind: state.selectedCatalogueKind,
                    target: target
                )
                // The parent dismisses the sheet when it handles this delegate (sets `capture = nil`).
                return .send(.delegate(.addSighting(request)))

            case .cancelButtonTapped:
                @Dependency(\.dismiss) var dismiss
                return .run { _ in await dismiss() }

            case .delegate:
                return .none
            }
        }
    }
}
