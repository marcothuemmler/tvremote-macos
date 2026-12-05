import SwiftUI

enum PadHintVisibility: String, CaseIterable {
    case firstUse
    case always
    case never

    var label: LocalizedStringResource {
        switch self {
        case .firstUse: "First Use"
        case .always: "Always Visible"
        case .never: "Never on Pad"
        }
    }
}

enum SwipeSensitivity: String, CaseIterable {
    case slow
    case standard
    case fast

    var label: LocalizedStringResource {
        switch self {
        case .slow: "Slow"
        case .standard: "Standard"
        case .fast: "Fast"
        }
    }

    var multiplier: CGFloat {
        switch self {
        case .slow: 0.22
        case .standard: 0.30
        case .fast: 0.42
        }
    }
}

enum PadHeight: String, CaseIterable {
    case compact
    case standard
    case tall

    var label: LocalizedStringResource {
        switch self {
        case .compact: "Compact"
        case .standard: "Standard"
        case .tall: "Tall"
        }
    }

    var points: CGFloat {
        switch self {
        case .compact: 132
        case .standard: 174
        case .tall: 222
        }
    }
}
