import Charts
import SwiftUI
import UniformTypeIdentifiers

struct MenuBarRootView: View {
    @Environment(AppModel.self) private var appModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        @Bindable var appModel = appModel

        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 12)

            Divider().opacity(0.10)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    metricsBlock
                    rangeStrip
                    sculpturePreview
                    providerList
                    taskLegend
                    footer
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
            }
        }
        .frame(width: 380, height: 540)
        .background(AppTheme.popoverBackground)
        .preferredColorScheme(.dark)
        .fileImporter(isPresented: $appModel.isImporting, allowedContentTypes: [.json, .commaSeparatedText, .plainText]) { result in
            if case let .success(url) = result {
                appModel.importUsage(from: url)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                AppTheme.sectionLabel("Token Visualizer")
                Text(appModel.dataSourceLabel)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppTheme.labelSecondary)
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    appModel.loadBundledFixture(.json)
                } label: {
                    Text("Sample")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(AppTheme.labelSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.white.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    appModel.isImporting = true
                } label: {
                    Text("Import")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.white.opacity(0.10))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var metricsBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    AppTheme.heroMetric(appModel.totalCostText)
                    Text("\(appModel.totalTokensText) tokens · \(appModel.cachedTokensText) cached")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(AppTheme.labelSecondary)
                }
                Spacer()
                MiniSparkline(appModel: appModel)
                    .frame(width: 72, height: 36)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.06))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.45), .white.opacity(0.85)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(20, geometry.size.width * appModel.costContextFraction))
                        .animation(.easeInOut(duration: 0.4), value: appModel.costContextFraction)
                }
            }
            .frame(height: 4)

            HStack {
                Label(appModel.usageDeltaText, systemImage: appModel.usageDeltaIsPositive ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(appModel.usageDeltaIsPositive ? .green.opacity(0.85) : AppTheme.labelTertiary)
                Spacer()
                Text(appModel.peakUsageText)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(AppTheme.labelTertiary)
                    .lineLimit(1)
            }
        }
        .padding(14)
        .background(AppTheme.cardBackground(cornerRadius: 14))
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
                        .font(.system(size: 11, weight: appModel.selectedRange == range ? .semibold : .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(appModel.selectedRange == range ? .white.opacity(0.12) : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .animation(.easeInOut(duration: 0.15), value: appModel.selectedRange)
                }
                .buttonStyle(.plain)
                .foregroundStyle(appModel.selectedRange == range ? .primary : AppTheme.labelSecondary)
            }
        }
        .padding(3)
        .background(.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var sculpturePreview: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                AppTheme.sectionLabel("3D Sculpture")
                Spacer()
                Text("drag · scroll to zoom")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(AppTheme.labelTertiary)
            }

            InteractiveVisualizationScene(
                snapshot: appModel.snapshot,
                defaultCameraDistance: 14,
                showsTaskLabels: true,
                allowsCameraControl: true,
                showsControls: true,
                showsAutoRotate: true
            )
            .id("\(appModel.selectedRange)-\(appModel.selectedProvider)-\(appModel.snapshot.totalTokens)")
            .frame(height: 160)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(AppTheme.border, lineWidth: 1)
            }
            .background(AppTheme.canvasGradient())
        }
    }

    private var providerList: some View {
        VStack(alignment: .leading, spacing: 8) {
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
            AppTheme.sectionLabel("Task mix")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                ForEach(appModel.snapshot.tasks.prefix(4)) { task in
                    HStack(spacing: 7) {
                        TaskMaterialSwatch(task: task.kind, size: 12)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(task.kind.rawValue)
                                .font(.system(size: 10, weight: .semibold))
                            Text(task.kind.materialName)
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(AppTheme.labelTertiary)
                        }
                        Spacer(minLength: 0)
                        Text("\(Int((task.share * 100).rounded()))%")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(AppTheme.labelSecondary)
                    }
                }
            }
        }
        .padding(12)
        .background(AppTheme.cardBackground(cornerRadius: 12))
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if let importMessage = appModel.importMessage {
                Text(importMessage)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AppTheme.labelSecondary)
                    .lineLimit(1)
            } else {
                Text(appModel.providerShareText)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(AppTheme.labelTertiary)
                    .lineLimit(1)
            }
            Spacer()
            Button {
                openWindow(id: "studio")
            } label: {
                Label("Studio", systemImage: "arrow.up.forward.square")
                    .font(.system(size: 11, weight: .semibold))
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
    }

    private func share(for summary: ProviderSummary) -> Double {
        guard appModel.snapshot.totalCost > 0 else { return 0 }
        return summary.cost / appModel.snapshot.totalCost
    }
}

private struct MiniSparkline: View {
    let appModel: AppModel

    private struct SparkPoint: Identifiable {
        let index: Int
        let tokens: Int
        var id: Int { index }
    }

    private var points: [SparkPoint] {
        appModel.timeline.enumerated().map { i, point in
            SparkPoint(index: i, tokens: point.totalTokens)
        }
    }

    var body: some View {
        Chart(points) { point in
            AreaMark(
                x: .value("Bucket", point.index),
                y: .value("Tokens", point.tokens)
            )
            .foregroundStyle(
                LinearGradient(
                    colors: [.white.opacity(0.28), .white.opacity(0.04)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            LineMark(
                x: .value("Bucket", point.index),
                y: .value("Tokens", point.tokens)
            )
            .foregroundStyle(.white.opacity(0.55))
            .lineStyle(StrokeStyle(lineWidth: 1.5))
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
    }
}

private struct ProviderBarRow: View {
    let provider: Provider
    let cost: Double
    let tokens: Int
    let share: Double
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(provider.accentColor)
                .frame(width: 3, height: 32)

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(provider.displayName)
                        .font(.system(size: 12, weight: .semibold))
                    Spacer()
                    Text(cost.formatted(.currency(code: "USD")))
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                }

                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.06))
                        Capsule()
                            .fill(provider.accentColor.opacity(0.8))
                            .frame(width: max(12, geometry.size.width * share))
                            .animation(.easeInOut(duration: 0.3), value: share)
                    }
                }
                .frame(height: 4)
            }

            Text(tokens.formatted(.number.notation(.compactName)))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(AppTheme.labelSecondary)
                .frame(width: 44, alignment: .trailing)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(isSelected ? provider.accentColor.opacity(0.12) : .white.opacity(0.03))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isSelected ? provider.accentColor.opacity(0.30) : AppTheme.borderSubtle, lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
