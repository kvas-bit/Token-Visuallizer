import SwiftUI

enum AppTheme {
    static let canvasTop = Color(red: 0.055, green: 0.055, blue: 0.075)
    static let canvasBottom = Color(red: 0.028, green: 0.028, blue: 0.038)
    static let surface = Color(red: 0.075, green: 0.075, blue: 0.085)
    static let surfaceElevated = Color(red: 0.095, green: 0.095, blue: 0.108)
    static let popoverBackground = Color(red: 0.045, green: 0.045, blue: 0.052)
    static let border = Color.white.opacity(0.08)
    static let borderSubtle = Color.white.opacity(0.04)
    static let labelSecondary = Color.white.opacity(0.52)
    static let labelTertiary = Color.white.opacity(0.34)

    static func canvasGradient() -> LinearGradient {
        LinearGradient(
            colors: [canvasTop, canvasBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .tracking(1.2)
            .foregroundStyle(labelSecondary)
    }

    static func heroMetric(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 44, weight: .light, design: .rounded))
            .monospacedDigit()
            .contentTransition(.numericText())
    }

    static func studioHeroMetric(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 32, weight: .light, design: .rounded))
            .monospacedDigit()
            .contentTransition(.numericText())
    }

    static func cardBackground(cornerRadius: CGFloat = 14) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(surface.opacity(0.55))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(borderSubtle, lineWidth: 1)
            }
    }
}

struct SceneControlButton: View {
    let symbol: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 28, height: 28)
                .background(.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(label)
    }
}

struct SceneControlsOverlay: View {
    let onZoomIn: () -> Void
    let onZoomOut: () -> Void
    let onReset: () -> Void
    var showsAutoRotate: Bool = true
    @Binding var autoRotate: Bool

    var body: some View {
        HStack(spacing: 6) {
            SceneControlButton(symbol: "minus.magnifyingglass", label: "Zoom out", action: onZoomOut)
            SceneControlButton(symbol: "plus.magnifyingglass", label: "Zoom in", action: onZoomIn)
            SceneControlButton(symbol: "arrow.counterclockwise", label: "Reset view", action: onReset)

            if showsAutoRotate {
                Button {
                    autoRotate.toggle()
                } label: {
                    Image(systemName: autoRotate ? "rotate.3d.fill" : "rotate.3d")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 28, height: 28)
                        .background(autoRotate ? .white.opacity(0.16) : .white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .help(autoRotate ? "Pause rotation" : "Resume rotation")
            }
        }
        .padding(8)
        .background(.black.opacity(0.38))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(AppTheme.border, lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct TaskMaterialSwatch: View {
    let task: TaskKind
    var provider: Provider? = nil
    var size: CGFloat = 18

    var body: some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        (provider?.accentColor ?? .white).opacity(1.0 - task.roughnessValue * 0.35),
                        (provider?.accentColor ?? .white).opacity(0.55 + task.metalnessValue * 0.25)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: size, height: size)
            .overlay {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(.white.opacity(0.12 + task.metalnessValue * 0.18), lineWidth: 1)
            }
            .shadow(color: (provider?.accentColor ?? .white).opacity(0.18), radius: task.metalnessValue * 4)
    }
}
