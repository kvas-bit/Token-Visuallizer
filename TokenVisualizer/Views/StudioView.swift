import Charts
import SwiftUI
import UniformTypeIdentifiers

struct StudioView: View {
    @Environment(AppModel.self) private var appModel
    @State private var showingControls = false

    var body: some View {
        @Bindable var appModel = appModel

        VStack(spacing: 0) {
            studioHeader

            HSplitView {
                ZStack(alignment: .topLeading) {
                    InteractiveVisualizationScene(
                        snapshot: appModel.snapshot,
                        defaultCameraDistance: 17,
                        showsTaskLabels: true,
                        allowsCameraControl: true,
                        showsControls: true,
                        showsAutoRotate: true
                    )
                    .id(appModel.selectedProvider)
                    .background(AppTheme.canvasGradient())

                    sceneBadge
                        .padding(20)
                }
                .frame(minWidth: 560)

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        UsageTimelinePanel()
                            .environment(appModel)
                        providerPanel
                        taskPanel
                        modelsPanel
                        sourcePanel
                    }
                    .padding(24)
                }
                .frame(minWidth: 360, idealWidth: 400, maxWidth: 440)
                .background(AppTheme.surface.opacity(0.65))
            }
        }
        .preferredColorScheme(.dark)
        .background(AppTheme.popoverBackground)
        .fileImporter(isPresented: $appModel.isImporting, allowedContentTypes: [.json, .commaSeparatedText, .plainText]) { result in
            if case let .success(url) = result {
                appModel.importUsage(from: url)
            }
        }
        .sheet(isPresented: $showingControls) {
            StudioControlsSheet()
                .environment(appModel)
        }
    }

    private var studioHeader: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("Token Visualizer")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Studio")
                        .font(.system(size: 18, weight: .light))
                        .foregroundStyle(AppTheme.labelSecondary)
                }
                Text(appModel.providerShareText)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(AppTheme.labelTertiary)
            }

            Spacer()

            rangeTabs
            providerTabs

            Button {
                showingControls = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 30, height: 30)
                    .background(.white.opacity(0.07))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Data controls")
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .background(AppTheme.surfaceElevated.opacity(0.85))
        .overlay(alignment: .bottom) {
            Divider().opacity(0.10)
        }
    }

    private var sceneBadge: some View {
        VStack(alignment: .leading, spacing: 5) {
            AppTheme.sectionLabel(appModel.selectedProvider == .all ? "All providers" : appModel.selectedProvider.rawValue)

            AppTheme.studioHeroMetric(appModel.totalCostText)

            Text("\(appModel.totalTokensText) tokens")
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(AppTheme.labelSecondary)

            Text(appModel.taskBreakdownText)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(AppTheme.labelTertiary)
                .lineLimit(2)
        }
        .padding(14)
        .background(.black.opacity(0.48))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(AppTheme.border, lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct StudioControlsSheet: View {
    @Environment(AppModel.self) private var appModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Controls")
                .font(.system(size: 22, weight: .semibold))

            Text("Import or swap data sources without leaving the studio view.")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(AppTheme.labelSecondary)

            HStack(spacing: 10) {
                Button("Sample JSON") { appModel.loadBundledFixture(.json) }
                    .buttonStyle(.borderedProminent)
                Button("Sample CSV") { appModel.loadBundledFixture(.csv) }
                    .buttonStyle(.bordered)
                Button("Import Data") {
                    appModel.isImporting = true
                    dismiss()
                }
                .buttonStyle(.bordered)
            }

            Button("Use Demo Data") { appModel.restoreDemoData() }
                .buttonStyle(.bordered)

            Spacer()
        }
        .padding(24)
        .frame(minWidth: 420, minHeight: 220)
        .preferredColorScheme(.dark)
    }
}

private struct UsageTimelinePanel: View {
    @Environment(AppModel.self) private var appModel

    private struct ChartEntry: Identifiable {
        let bucketStart: Date
        let provider: Provider
        let tokens: Int
        var id: String { "\(provider.rawValue)-\(bucketStart.timeIntervalSince1970)" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                AppTheme.sectionLabel("Timeline")
                AppTheme.studioHeroMetric(appModel.totalTokensText)
                    .font(.system(size: 26, weight: .light, design: .rounded))

                HStack {
                    Text(appModel.usageDeltaText)
                    Spacer()
                    Text("≈ " + appModel.totalCostText)
                }
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(AppTheme.labelSecondary)
            }

            Chart(chartEntries) { entry in
                BarMark(
                    x: .value("Bucket", entry.bucketStart),
                    y: .value("Tokens", entry.tokens)
                )
                .foregroundStyle(by: .value("Provider", entry.provider.rawValue))
                .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
            }
            .chartForegroundStyleScale([
                Provider.openAI.rawValue: Provider.openAI.accentColor,
                Provider.anthropic.rawValue: Provider.anthropic.accentColor,
                Provider.cursor.rawValue: Provider.cursor.accentColor,
                Provider.google.rawValue: Provider.google.accentColor
            ])
            .chartXAxis {
                AxisMarks(values: axisStride) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(.white.opacity(0.06))
                    AxisValueLabel {
                        if let date = value.as(Date.self) {
                            Text(axisLabel(for: date))
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(AppTheme.labelSecondary)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(.white.opacity(0.05))
                    AxisValueLabel {
                        if let count = value.as(Int.self) {
                            Text(count.formatted(.number.notation(.compactName)))
                                .font(.system(size: 9, weight: .medium, design: .monospaced))
                                .foregroundStyle(AppTheme.labelTertiary)
                        }
                    }
                }
            }
            .chartLegend(.hidden)
            .frame(height: 200)

            Text(appModel.peakUsageText)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(AppTheme.labelSecondary)
                .lineLimit(2)
        }
        .padding(18)
        .background(AppTheme.cardBackground())
    }

    private var chartEntries: [ChartEntry] {
        appModel.timeline.flatMap { point in
            point.providerUsages.map { usage in
                ChartEntry(bucketStart: point.bucketStart, provider: usage.provider, tokens: usage.tokens)
            }
        }
    }

    private var axisStride: AxisMarkValues {
        switch appModel.selectedRange {
        case .today: .stride(by: .hour, count: 6)
        case .week: .stride(by: .day)
        case .month: .stride(by: .day, count: 5)
        }
    }

    private func axisLabel(for date: Date) -> String {
        switch appModel.selectedRange {
        case .today: date.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)))
        case .week: date.formatted(.dateTime.weekday(.abbreviated))
        case .month: date.formatted(.dateTime.day())
        }
    }
}

private struct ModelUsageRow: View {
    let model: TokenSnapshot.ModelUsage

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    AppTheme.sectionLabel(model.provider.displayName)
                    Text(model.name)
                        .font(.system(size: 15, weight: .medium))
                }
                Spacer()
                Text(model.cost.formatted(.currency(code: "USD")))
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
            }

            HStack(spacing: 12) {
                StudioMetric(label: "Tokens", value: model.totalTokens.formatted(.number.notation(.compactName)))
                StudioMetric(label: "Input", value: model.inputTokens.formatted(.number.notation(.compactName)))
                StudioMetric(label: "Output", value: model.outputTokens.formatted(.number.notation(.compactName)))
            }
        }
        .padding(14)
        .background(AppTheme.cardBackground(cornerRadius: 12))
    }
}

private struct StudioMetric: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            AppTheme.sectionLabel(label)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
        }
    }
}

private extension StudioView {
    var providerTabs: some View {
        HStack(spacing: 6) {
            ForEach(ProviderFilter.allCases) { provider in
                Button(provider == .all ? "All" : provider.rawValue) {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        appModel.selectedProvider = provider
                    }
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: appModel.selectedProvider == provider ? .semibold : .medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(appModel.selectedProvider == provider ? providerTint(for: provider) : .white.opacity(0.04))
                .clipShape(Capsule())
                .foregroundStyle(appModel.selectedProvider == provider ? .primary : AppTheme.labelSecondary)
            }
        }
    }

    var rangeTabs: some View {
        HStack(spacing: 12) {
            ForEach(TimeRange.allCases) { range in
                Button(range.rawValue.uppercased()) {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        appModel.selectedRange = range
                    }
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: appModel.selectedRange == range ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(appModel.selectedRange == range ? .primary : AppTheme.labelSecondary)
            }
        }
    }

    var providerPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            AppTheme.sectionLabel("Providers")
            ForEach(appModel.providerSummaries) { summary in
                ProviderStudioRow(summary: summary, share: providerShare(for: summary))
            }
        }
    }

    var taskPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            AppTheme.sectionLabel("Task materials")

            ForEach(appModel.snapshot.tasks.prefix(6)) { task in
                HStack(spacing: 12) {
                    TaskMaterialSwatch(task: task.kind, size: 20)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(task.kind.rawValue)
                            .font(.system(size: 12, weight: .semibold))
                        Text(task.kind.materialName)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AppTheme.labelSecondary)
                    }
                    Spacer()
                    Text("\(Int((task.share * 100).rounded()))%")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AppTheme.labelSecondary)
                }
            }
        }
        .padding(18)
        .background(AppTheme.cardBackground())
    }

    var modelsPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            AppTheme.sectionLabel("Models")
            ForEach(appModel.snapshot.models) { model in
                ModelUsageRow(model: model)
            }
        }
    }

    var sourcePanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(appModel.dataSourceLabel)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(AppTheme.labelSecondary)
            if let importMessage = appModel.importMessage {
                Text(importMessage)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppTheme.labelTertiary)
                    .lineLimit(2)
            }
        }
        .padding(.top, 4)
    }

    func providerShare(for summary: ProviderSummary) -> Double {
        guard appModel.snapshot.totalCost > 0 else { return 0 }
        return summary.cost / appModel.snapshot.totalCost
    }

    func providerTint(for filter: ProviderFilter) -> Color {
        switch filter {
        case .all: .white.opacity(0.14)
        case .openAI: Provider.openAI.accentColor.opacity(0.22)
        case .anthropic: Provider.anthropic.accentColor.opacity(0.22)
        case .cursor: Provider.cursor.accentColor.opacity(0.22)
        case .google: Provider.google.accentColor.opacity(0.22)
        }
    }
}

private struct ProviderStudioRow: View {
    let summary: ProviderSummary
    let share: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(summary.provider.displayName)
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Text(summary.cost.formatted(.currency(code: "USD")))
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
            }

            HStack(spacing: 10) {
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.06))
                        Capsule()
                            .fill(summary.provider.accentColor)
                            .frame(width: max(16, geometry.size.width * share))
                    }
                }
                .frame(height: 6)

                Text(summary.tokens.formatted(.number.notation(.compactName)))
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(AppTheme.labelSecondary)
                    .frame(width: 58, alignment: .trailing)
            }
        }
        .padding(14)
        .background(summary.provider.accentColor.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
