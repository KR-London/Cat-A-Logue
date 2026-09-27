import Foundation

// MARK: - Milestone

/// Sighting-count thresholds that unlock the milestone gallery ceremony, tracked separately per
/// `CatalogueKind`: 10, then every 25 (10, 25, 50, 75, 100, 125, …).
enum Milestone {
    /// The first threshold. Free users are capped at ``AppFeature/freeEntryLimit`` (12), so this
    /// is the only threshold a free user can ever reach.
    static let first = 10

    /// The step between every threshold after ``first``.
    private static let step = 25

    /// All thresholds at or below `count`, ascending.
    static func thresholds(upTo count: Int) -> [Int] {
        guard count >= first else { return [] }
        var result = [first]
        var next = step
        while next <= count {
            result.append(next)
            next += step
        }
        return result
    }

    /// The highest threshold newly reached by `count` that hasn't already been acknowledged
    /// (celebrated or teased), or `nil` if none has. If `count` jumps past more than one
    /// threshold since `acknowledged`, only the highest is returned — the skipped ones are
    /// implicitly acknowledged too, so no back-to-back ceremonies fire for a single capture.
    static func highestCrossed(count: Int, since acknowledged: Int) -> Int? {
        thresholds(upTo: count).last { $0 > acknowledged }
    }
}
