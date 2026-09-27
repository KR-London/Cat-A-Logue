import ComposableArchitecture
import Foundation

/// Drives the milestone gallery ceremony: a brief celebratory intro, then an auto-advancing walk
/// through the catalogue's photos, framed as paintings and statues.
@Reducer
struct MilestoneGalleryFeature {
    @ObservableState
    struct State: Equatable {
        var catalogueKind: CatalogueKind
        var milestone: Int
        /// The catalogue's sighting photos, oldest first, so the walk ends on the newest.
        var photoFileNames: [String]
        var currentIndex = 0
        var phase: Phase = .intro

        enum Phase: Equatable {
            case intro
            case walking
        }
    }

    enum Action: Equatable {
        case task
        case beginWalking
        case advance
        case userInteracted(currentIndex: Int)
        case closeButtonTapped
    }

    private enum CancelID {
        case autoAdvance
    }

    @Dependency(\.continuousClock) var clock

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .task:
                return .run { send in
                    try await clock.sleep(for: .seconds(1.6))
                    await send(.beginWalking)
                }

            case .beginWalking:
                state.phase = .walking
                return startAutoAdvance()

            case .advance:
                guard state.currentIndex < state.photoFileNames.count - 1 else {
                    return .cancel(id: CancelID.autoAdvance)
                }
                state.currentIndex += 1
                return .none

            case let .userInteracted(currentIndex):
                state.currentIndex = currentIndex
                // A visitor took over — pause, then resume the automated walk from wherever
                // they left off.
                return startAutoAdvance()

            case .closeButtonTapped:
                @Dependency(\.dismiss) var dismiss
                return .concatenate(
                    .cancel(id: CancelID.autoAdvance),
                    .run { _ in await dismiss() }
                )
            }
        }
    }

    private func startAutoAdvance() -> Effect<Action> {
        .run { send in
            while true {
                try await clock.sleep(for: .seconds(3))
                await send(.advance)
            }
        }
        .cancellable(id: CancelID.autoAdvance, cancelInFlight: true)
    }
}
