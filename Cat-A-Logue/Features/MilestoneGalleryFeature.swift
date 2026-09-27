import ComposableArchitecture
import Foundation

/// Drives the milestone gallery ceremony: a brief celebratory intro, then an auto-advancing walk
/// through the catalogue's photos — grouped into one "exhibit" per animal, each with its own
/// placard — framed as paintings and statues.
@Reducer
struct MilestoneGalleryFeature {
    @ObservableState
    struct State: Equatable {
        var catalogueKind: CatalogueKind
        /// The threshold that was crossed to trigger this ceremony (10, 25, 50, …) — gates *when*
        /// the gallery fires, but the celebratory copy uses ``count`` (the true live total) so the
        /// two never disagree.
        var milestone: Int
        /// One "exhibit" per animal, oldest sighting first, ordered by the animal's most recent
        /// sighting so the walk ends on whoever was seen last.
        var exhibits: [Exhibit]
        var currentIndex = 0
        var phase: Phase = .intro

        /// The catalogue's true live sighting count at celebration time.
        var count: Int { exhibits.reduce(0) { $0 + $1.photoFileNames.count } }

        /// Every exhibit contributes one placard frame plus its photos; auto-advance stops once
        /// the walk has passed the last one.
        var itemCount: Int { exhibits.reduce(0) { $0 + 1 + $1.photoFileNames.count } }

        enum Phase: Equatable {
            case intro
            case walking
        }

        /// One animal's cluster of photos on the wall, with a placard summarising where it's been
        /// spotted.
        struct Exhibit: Equatable, Identifiable {
            var id: UUID
            var name: String
            /// Oldest first, so the walk through this exhibit ends on its newest photo.
            var photoFileNames: [String]
            /// Distinct place names across this animal's sightings, in first-seen order.
            var placeNames: [String]

            /// A short flourish for the placard, built from ``placeNames``, or `nil` if none of
            /// this animal's sightings were tagged with a place.
            var subtitle: String? {
                switch placeNames.count {
                case 0:
                    return nil
                case 1:
                    return "Spotted in \(placeNames[0])"
                case 2:
                    return "Spotted in \(placeNames[0]) & \(placeNames[1])"
                default:
                    return "Spotted in \(placeNames[0]), \(placeNames[1]) & \(placeNames.count - 2) more"
                }
            }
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
                guard state.currentIndex < state.itemCount - 1 else {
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
