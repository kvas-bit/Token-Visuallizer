import SwiftUI
import UniformTypeIdentifiers

struct MenuBarRootView: View {
    @Environment(AppModel.self) private var appModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        @Bindable var appModel = appModel

        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 14)

            Divider().opacity(0.12)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    sculpturePreview
                    metricsBlock
                    rangeStrip
                    providerList
                    taskLegend
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
        }
        .frame(width: 380, height: 520)
        .background(AppTheme.popoverBackground)
        .preferredColorScheme(.dark)
        .fileImporter(isPresented: $appModel.isImporting, allowedContentTypes: [.json, .commaSeparatedText, .plainText]) { result in
            if case let .success(url) = result {
                appModel.importUsage(from: url)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                AppTheme.sectionLabel("Token Visualizer")
                Text("Usage sculpture")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AppTheme.labelSecondary)
            }

            Spacer()

            HStack(spacing: 12) {
                Button("Sample") { appModel.loadBundledFixture(.json) }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppTheme.labelSecondary)

                Button("Import") { appModel.isImporting = true }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.primary)
            }
        }
    }

    private var sculpturePreview: some View {
        VStack(alignment: .leading, spacing: 8) {
            AppTheme.sectionLabel("Sculpture")

            InteractiveVisualizationScene(
                snapshot: appModel.snapshot,
                defaultCameraDistance: 14,
                showsTaskLabels: true,
                allowsCameraControl: true,
                showsControls: true,
                showsAutoRotate: true
            )
            .id("\(appModel.selectedRange)-\(appModel.selectedProvider)-\(appModel.snapshot.totalTokens)")
            .frame(height: 168)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(AppTheme.border, lineWidth: 1)
            }
            .background(AppTheme.canvasGradient())

            Text("Drag to orbit · scroll to zoom · tower height = usage")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(AppTheme.labelTertiary)
        }
    }

    private var metricsBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            AppTheme.heroMetric(appModel.totalCostText)

            Text("\(appModel.totalTokensText) tokens  ·  \(appModel.cachedTokensText) cached")
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(AppTheme.labelSecondary)

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.06))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.55), .white.opacity(0.92)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(24, geometry.size.width * appModel.costContextFraction))
                }
            }
            .frame(height: 6)

            HStack {
                Text(appModel.usageDeltaText)
                Spacer()
                Text(appModel.dataSourceLabel)
                    .lineLimit(1)
            }
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .foregroundStyle(AppTheme.labelTertiary)
        }
    }

    private var rangeStrip: some View {
        HStack(spacing: 0) {
            ForEach(TimeRange.allCases) { range in
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        appModel.selectedRange = range
                    }
                } label: {
                    Text(range.rawValue)
                        .font(.system(size: 12, weight: appModel.selectedRange == range ? .semibold : .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(appModel.selectedRange == range ? .white.opacity(0.10) : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .foregroundStyle(appModel.selectedRange == range ? .primary : AppTheme.labelSecondary)
            }
        }
        .padding(4)
        .background(.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var providerList: some View {
        VStack(alignment: .leading, spacing: 10) {
            AppTheme.sectionLabel("Providers")

            ForEach(appModel.providerSummaries) { summary in
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        appModel.selectedProvider = appModel.selectedProvider.rawValue == summary.provider.rawValue
                            ? .all
                            : ProviderFilter(rawValue: summary.provider.rawValue) ?? .all
                    }
                } label: {
                    ProviderBarRow(
                        provider: summary.provider,
                        cost: summary.cost,
                        tokens: summary.tokens,
                        share: share(for: summary),
                        isSelected: appModel.selectedProvider == .all || appModel.selectedProvider.rawValue == summary.provider.rawValue
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var taskLegend: some View {
        VStack(alignment: .leading, spacing: 8) {
            AppTheme.sectionLabel("Task strata")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(appModel.snapshot.tasks.prefix(4)) { task in
                    HStack(spacing: 8) {
                        TaskMaterialSwatch(task: task.kind, size: 14)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(task.kind.rawValue)
                                .font(.system(size: 10, weight: .semibold))
                            Text(task.kind.materialName)
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(AppTheme.labelTertiary)
                        }
                        Spacer(minLength: 0)
                        Text("\(Int((task.share * 100).rounded()))%")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(AppTheme.labelSecondary)
                    }
                }
            }
        }
        .padding(12)
        .background(AppTheme.cardBackground(cornerRadius: 12))
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let importMessage = appModel.importMessage {
                Text(importMessage)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AppTheme.labelSecondary)
                    .lineLimit(2)
            }

            Text(appModel.peakUsageText)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(AppTheme.labelTertiary)
                .lineLimit(2)

            HStack {
                Spacer()
                Button {
                    openWindow(id: "studio")
                } label: {
                    Label("Open Studio", systemImage: "arrow.up.forward.square")
                        .font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
    }

    private func share(for summary: ProviderSummary) -> Double {
        guard appModel.snapshot.totalCost > 0 else { return 0 }
        return summary.cost / appModel.snapshot.totalCost
    }
}

private struct ProviderBarRow: View {
    let provider: Provider
    let cost: Double
    let tokens: Int
    let share: Double
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(provider.accentColor)
                    .frame(width: 8, height: 8)

                Text(provider.displayName)
                    .font(.system(size: 12, weight: .semibold))

                Spacer()

                Text(cost.formatted(.currency(code: "USD")))
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
            }

            HStack(spacing: 10) {
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.06))
                        Capsule()
                            .fill(provider.accentColor)
                            .frame(width: max(16, geometry.size.width * share))
                    }
                }
                .frame(height: 5)

                Text(tokens.formatted(.number.notation(.compactName)))
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(AppTheme.labelSecondary)
                    .frame(width: 52, alignment: .trailing)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(isSelected ? provider.accentColor.opacity(0.14) : .white.opacity(0.03))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isSelected ? provider.accentColor.opacity(0.35) : AppTheme.borderSubtle, lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
