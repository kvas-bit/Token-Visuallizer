import AppKit
import SwiftUI

extension Provider {
    var accentColor: Color {
        switch self {
        case .openAI:
            Color(hex: 0x10A37F)
        case .anthropic:
            Color(hex: 0xD4622A)
        case .cursor:
            Color(hex: 0xA3A3A3)
        case .google:
            Color(hex: 0x4285F4)
        }
    }

    var accentNSColor: NSColor {
        switch self {
        case .openAI:
            NSColor(red: 0.063, green: 0.639, blue: 0.498, alpha: 1.0)
        case .anthropic:
            NSColor(red: 0.831, green: 0.384, blue: 0.165, alpha: 1.0)
        case .cursor:
            NSColor(red: 0.639, green: 0.639, blue: 0.639, alpha: 1.0)
        case .google:
            NSColor(red: 0.259, green: 0.522, blue: 0.957, alpha: 1.0)
        }
    }
}

extension TaskKind {
    var materialName: String {
        switch self {
        case .coding:
            "Polished"
        case .design:
            "Brushed"
        case .research:
            "Satin"
        case .writing:
            "Matte"
        case .planning:
            "Chalk"
        case .orchestration:
            "Raw"
        }
    }

    var roughnessValue: CGFloat {
        switch self {
        case .coding:
            0.05
        case .design:
            0.25
        case .research:
            0.45
        case .writing:
            0.65
        case .planning:
            0.80
        case .orchestration:
            0.95
        }
    }

    var metalnessValue: CGFloat {
        switch self {
        case .coding:
            0.90
        case .design:
            0.70
        case .research:
            0.45
        case .writing:
            0.25
        case .planning:
            0.10
        case .orchestration:
            0.05
        }
    }
}

extension Color {
    init(hex: Int, opacity: Double = 1.0) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}
