import SwiftUI

/// Comprehensive design system for Token Visualizer macOS app.
/// Defines colors, spacing, typography, and token formatting conventions.
enum DesignSystem {
    enum Colors {
        /// Platform standard background color matching system appearance.
        static let background = Color(nsColor: .windowBackgroundColor)

        /// Secondary background for elevated surfaces.
        static let secondaryBackground = Color(nsColor: .controlBackgroundColor)

        /// Primary accent color for interactive elements.
        static let accent = Color.blue

        /// Primary text color matching system appearance.
        static let text = Color(nsColor: .labelColor)

        /// Secondary text color for metadata and supplementary info.
        static let secondaryText = Color(nsColor: .secondaryLabelColor)

        /// Tertiary text color for subtle content.
        static let tertiaryText = Color(nsColor: .tertiaryLabelColor)

        /// Divider color for separating content.
        static let divider = Color(nsColor: .separatorColor)

        /// Success indicator color (green).
        static let success = Color(red: 0.2, green: 0.8, blue: 0.3)

        /// Warning indicator color (orange).
        static let warning = Color(red: 0.9, green: 0.6, blue: 0.2)

        /// Error indicator color (red).
        static let error = Color(red: 0.9, green: 0.3, blue: 0.3)

        /// Returns the distinctive color for an AI provider.
        /// - Parameter provider: The provider name (e.g., "OpenAI", "Anthropic")
        /// - Returns: A Color uniquely associated with the provider
        static func providerColor(_ provider: String) -> Color {
            switch provider.lowercased() {
            case "openai":
                return Color(red: 0.07, green: 0.07, blue: 0.07)
            case "anthropic":
                return Color(red: 0.8, green: 0.4, blue: 0.2)
            case "cursor":
                return Color(red: 0.2, green: 0.5, blue: 0.9)
            case "google":
                return Color(red: 0.3, green: 0.7, blue: 0.4)
            case "deepseek":
                return Color(red: 0.1, green: 0.4, blue: 0.8)
            case "xai":
                return Color(red: 0.6, green: 0.1, blue: 0.8)
            default:
                return Color.gray
            }
        }

        /// Returns the distinctive color for a task category.
        /// - Parameter task: The task name (e.g., "coding", "writing")
        /// - Returns: A Color uniquely associated with the task type
        static func taskColor(_ task: String) -> Color {
            switch task.lowercased() {
            case "coding":
                return Color(red: 0.2, green: 0.6, blue: 0.9)
            case "writing":
                return Color(red: 0.9, green: 0.7, blue: 0.3)
            case "research":
                return Color(red: 0.5, green: 0.8, blue: 0.7)
            case "planning":
                return Color(red: 0.7, green: 0.5, blue: 0.9)
            case "debugging":
                return Color(red: 0.9, green: 0.4, blue: 0.3)
            case "design":
                return Color(red: 0.9, green: 0.5, blue: 0.7)
            case "orchestration":
                return Color(red: 0.6, green: 0.7, blue: 0.4)
            case "analysis":
                return Color(red: 0.4, green: 0.7, blue: 0.8)
            case "chat":
                return Color(red: 0.5, green: 0.5, blue: 0.7)
            default:
                return Color.gray
            }
        }
    }

    enum Spacing {
        /// Extra-small spacing: 4pt
        static let xs: CGFloat = 4

        /// Small spacing: 8pt
        static let sm: CGFloat = 8

        /// Medium spacing: 16pt
        static let md: CGFloat = 16

        /// Large spacing: 24pt
        static let lg: CGFloat = 24

        /// Extra-large spacing: 32pt
        static let xl: CGFloat = 32

        /// XXL spacing: 48pt
        static let xxl: CGFloat = 48
    }

    enum Typography {
        /// Headline font: system, semibold, monospaced
        static let headline = Font.system(.headline, design: .monospaced)

        /// Standard body font
        static let body = Font.system(.body, design: .default)

        /// Caption font: monospaced
        static let caption = Font.system(.caption, design: .monospaced)

        /// Large number font for prominent display (28pt, bold, monospaced)
        static let largeNumber = Font.system(size: 28, weight: .bold, design: .monospaced)

        /// Medium number font (18pt, semibold, monospaced)
        static let mediumNumber = Font.system(size: 18, weight: .semibold, design: .monospaced)

        /// Small number font (14pt, semibold, monospaced)
        static let smallNumber = Font.system(size: 14, weight: .semibold, design: .monospaced)
    }

    enum CornerRadius {
        /// Small corner radius: 4pt
        static let sm: CGFloat = 4

        /// Medium corner radius: 8pt
        static let md: CGFloat = 8

        /// Large corner radius: 12pt
        static let lg: CGFloat = 12
    }
}

// MARK: - Number Formatting Extensions

extension Double {
    /// Format as currency (USD with 2 decimal places).
    /// - Returns: String formatted as "$X.XX"
    var formattedCost: String {
        String(format: "$%.2f", self)
    }

    /// Format as percentage with 1 decimal place.
    /// - Returns: String formatted as "X.X%"
    var formattedPercent: String {
        String(format: "%.1f%%", self)
    }
}

extension Int {
    /// Format tokens with K/M abbreviations for readability.
    /// - Returns: String formatted as "123", "1.2K", or "1.5M"
    var formattedTokens: String {
        if self >= 1_000_000 {
            return String(format: "%.1fM", Double(self) / 1_000_000)
        }
        if self >= 1_000 {
            return String(format: "%.1fK", Double(self) / 1_000)
        }
        return "\(self)"
    }

    /// Format with thousand separators (1,000 format).
    /// - Returns: String with comma separators
    var formattedWithCommas: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: self)) ?? "\(self)"
    }
}
