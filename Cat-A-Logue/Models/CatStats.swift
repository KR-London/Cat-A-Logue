import Foundation

/// The four Top-Trumps style attributes scored for every cat, each on a 0...10 scale.
struct CatStats: Equatable, Codable, Sendable {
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

extension CatStats {
    /// Stable metadata describing each attribute, so the UI can render/edit them generically.
    enum Attribute: String, CaseIterable, Identifiable, Sendable {
        case cuteness
        case shyness
        case huntingSkill
        case grumpiness

        var id: String { rawValue }

        var title: String {
            switch self {
            case .cuteness: "Cuteness"
            case .shyness: "Shyness"
            case .huntingSkill: "Hunting Skill"
            case .grumpiness: "Grumpiness"
            }
        }

        var symbolName: String {
            switch self {
            case .cuteness: "heart.fill"
            case .shyness: "eye.slash.fill"
            case .huntingSkill: "pawprint.fill"
            case .grumpiness: "flame.fill"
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
