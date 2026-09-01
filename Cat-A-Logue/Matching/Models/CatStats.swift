import Foundation

/// Four Top-Trumps style attribute scores, each on a 0...10 scale.
///
/// The stored property names are kept stable for compatibility with existing saved catalogues, while
/// the UI presents catalogue-specific labels and icons for cats, birds, and dogs.
struct AnimalStats: Equatable, Codable, Sendable {
    var cuteness: Int
    var shyness: Int
    var huntingSkill: Int
    var grumpiness: Int

    init(cuteness: Int = 5, shyness: Int = 5, huntingSkill: Int = 5, grumpiness: Int = 5) {
        self.cuteness = cuteness
        self.shyness = shyness
        self.huntingSkill = huntingSkill
        self.grumpiness = grumpiness
    }

    /// The valid range for every attribute.
    static let range = 0...10
}

extension AnimalStats {
    /// Stable metadata describing each stored stat slot, so the UI can render/edit them generically.
    enum Attribute: String, CaseIterable, Identifiable, Sendable {
        case cuteness
        case shyness
        case huntingSkill
        case grumpiness

        var id: String { rawValue }

        func title(for catalogueKind: CatalogueKind) -> String {
            switch catalogueKind {
            case .cats:
                switch self {
                case .cuteness: "Cuteness"
                case .shyness: "Shyness"
                case .huntingSkill: "Hunting Skill"
                case .grumpiness: "Grumpiness"
                }
            case .birds:
                switch self {
                case .cuteness: "Plumage"
                case .shyness: "Song"
                case .huntingSkill: "Flight Skill"
                case .grumpiness: "Boldness"
                }
            case .dogs:
                switch self {
                case .cuteness: "Friendliness"
                case .shyness: "Energy"
                case .huntingSkill: "Trainability"
                case .grumpiness: "Sniffing"
                }
            }
        }

        func symbolName(for catalogueKind: CatalogueKind) -> String {
            switch catalogueKind {
            case .cats:
                switch self {
                case .cuteness: "heart.fill"
                case .shyness: "eye.slash.fill"
                case .huntingSkill: "pawprint.fill"
                case .grumpiness: "flame.fill"
                }
            case .birds:
                switch self {
                case .cuteness: "sparkles"
                case .shyness: "music.note"
                case .huntingSkill: "bird.fill"
                case .grumpiness: "scope"
                }
            case .dogs:
                switch self {
                case .cuteness: "heart.fill"
                case .shyness: "bolt.fill"
                case .huntingSkill: "graduationcap.fill"
                case .grumpiness: "nose.fill"
                }
            }
        }
    }

    /// Read/write an attribute by its metadata case, enabling generic stat UIs.
    subscript(attribute: Attribute) -> Int {
        get {
            switch attribute {
            case .cuteness: cuteness
            case .shyness: shyness
            case .huntingSkill: huntingSkill
            case .grumpiness: grumpiness
            }
        }
        set {
            let clamped = min(Self.range.upperBound, max(Self.range.lowerBound, newValue))
            switch attribute {
            case .cuteness: cuteness = clamped
            case .shyness: shyness = clamped
            case .huntingSkill: huntingSkill = clamped
            case .grumpiness: grumpiness = clamped
            }
        }
    }
}
