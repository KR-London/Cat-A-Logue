import ComposableArchitecture
import Foundation
import Testing

@testable import Cat_A_Logue

@MainActor
struct MilestoneTests {
    @Test func noMilestoneBelowFirstThreshold() {
        #expect(Milestone.highestCrossed(count: 9, since: 0) == nil)
    }

    @Test func crossesFirstThreshold() {
        #expect(Milestone.highestCrossed(count: 10, since: 0) == 10)
    }

    @Test func doesNotRecrossAnAlreadyAcknowledgedThreshold() {
        #expect(Milestone.highestCrossed(count: 12, since: 10) == nil)
    }

    @Test func crossesSecondThresholdAfterFirst() {
        #expect(Milestone.highestCrossed(count: 25, since: 10) == 25)
    }

    @Test func skipsToTheHighestThresholdOnABigJump() {
        #expect(Milestone.highestCrossed(count: 80, since: 10) == 75)
    }

    @Test func continuesEvery25PastTheFirstStep() {
        #expect(Milestone.highestCrossed(count: 100, since: 75) == 100)
        #expect(Milestone.highestCrossed(count: 125, since: 100) == 125)
    }

    @Test func thresholdsUpToReturnsAscendingList() {
        #expect(Milestone.thresholds(upTo: 9) == [])
        #expect(Milestone.thresholds(upTo: 10) == [10])
        #expect(Milestone.thresholds(upTo: 24) == [10])
        #expect(Milestone.thresholds(upTo: 25) == [10, 25])
        #expect(Milestone.thresholds(upTo: 100) == [10, 25, 50, 75, 100])
    }

    // MARK: - MilestoneGalleryFeature.State

    private func exhibit(name: String, photoCount: Int, placeNames: [String] = []) -> MilestoneGalleryFeature.State.Exhibit {
        MilestoneGalleryFeature.State.Exhibit(
            id: UUID(),
            name: name,
            photoFileNames: (0..<photoCount).map { "\(name)-\($0).jpg" },
            placeNames: placeNames
        )
    }

    @Test func countSumsPhotosAcrossExhibitsRegardlessOfTheMilestoneThreshold() {
        let state = MilestoneGalleryFeature.State(
            catalogueKind: .cats,
            milestone: 10,
            exhibits: [exhibit(name: "Milo", photoCount: 8), exhibit(name: "Cleo", photoCount: 5)]
        )

        // 13 real photos even though the threshold that triggered this ceremony was only 10 —
        // this is exactly the mismatch a visitor would notice in the copy.
        #expect(state.count == 13)
    }

    @Test func itemCountAddsOnePlacardPerExhibit() {
        let state = MilestoneGalleryFeature.State(
            catalogueKind: .cats,
            milestone: 10,
            exhibits: [exhibit(name: "Milo", photoCount: 8), exhibit(name: "Cleo", photoCount: 5)]
        )

        #expect(state.itemCount == 13 + 2)
    }

    @Test func exhibitSubtitleReflectsKnownPlaceNames() {
        #expect(exhibit(name: "Milo", photoCount: 1, placeNames: []).subtitle == nil)
        #expect(exhibit(name: "Milo", photoCount: 1, placeNames: ["Regent's Park"]).subtitle == "Spotted in Regent's Park")
        #expect(
            exhibit(name: "Milo", photoCount: 1, placeNames: ["Regent's Park", "Camden Lock"]).subtitle
                == "Spotted in Regent's Park & Camden Lock"
        )
        #expect(
            exhibit(name: "Milo", photoCount: 1, placeNames: ["Regent's Park", "Camden Lock", "Primrose Hill", "Soho"]).subtitle
                == "Spotted in Regent's Park, Camden Lock & 2 more"
        )
    }
}
