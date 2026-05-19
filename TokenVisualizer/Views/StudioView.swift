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
                VisualizationSceneView(snapshot: appModel.snapshot, cameraDistance: 17, showsTaskLabels: true, allowsCameraControl: true)
                    .id(appModel.selectedProvider)
                    .background(
                        LinearGradient(
                            colors: [Color(red: 0.05, green: 0.05, blue: 0.07), Color(red: 0.03, green: 0.03, blue: 0.04)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(alignment: .topLeading) {
                        sceneBadge
                            .padding(20)
                    }

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        UsageTimelinePanel()
                            .environment(appModel)

                        providerPanel
                        taskPanel
                        modelsPanel
                        sourcePanel
                    }
                    .padding(24)
                }
                .frame(minWidth: 350, idealWidth: 390, maxWidth: 420)
                .background(Color(red: 0.06, green: 0.06, blue: 0.07))
            }
        }
        .preferredColorScheme(.dark)
        .background(Color(red: 0.035, green: 0.035, blue: 0.04))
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
        HStack(spacing: 16) {
            Text("Token Visualizer Studio")
                .font(.system(size: 22, weight: .semibold))

            Spacer()

            rangeTabs
            providerTabs

            Button("Controls") {
                showingControls = true
            }
            .buttonStyle(.bordered)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
        .background(Color(red: 0.045, green: 0.045, blue: 0.05))
    }

    private var sceneBadge: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(appModel.selectedProvider == .all ? "ALL PROVIDERS" : appModel.selectedProvider.rawValue.uppercased())
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(1.0)
                .foregroundStyle(.secondary)

            Text(appModel.totalCostText)
                .font(.system(size: 36, weight: .medium, design: .monospaced))

            Text(appModel.taskBreakdownText)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(16)
        .background(.black.opacity(0.32))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(.white.opacity(0.06), lineWidth: 1)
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
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                Button("Sample JSON") {
                    appModel.loadBundledFixture(.json)
                }
                .buttonStyle(.borderedProminent)

                Button("Sample CSV") {
                    appModel.loadBundledFixture(.csv)
                }
                .buttonStyle(.bordered)

                Button("Import Data") {
                    appModel.isImporting = true
                    dismiss()
                }
                .buttonStyle(.bordered)
            }

            Button("Use Demo Data") {
                appModel.restoreDemoData()
            }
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
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("TIMELINE")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(.secondary)

                Text("\(appModel.totalTokensText) tokens")
                    .font(.system(size: 28, weight: .medium, design: .monospaced))

                HStack {
                    Text(appModel.usageDeltaText)
                    Spacer()
                    Text("≈ " + appModel.totalCostText)
                }
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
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
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .chartYAxis(.hidden)
            .chartLegend(.hidden)
            .frame(height: 190)

            Text(appModel.peakUsageText)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(18)
        .background(.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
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
        case .today:
            .stride(by: .hour, count: 6)
        case .week:
            .stride(by: .day)
        case .month:
            .stride(by: .day, count: 5)
        }
    }

    private func axisLabel(for date: Date) -> String {
        switch appModel.selectedRange {
        case .today:
            date.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)))
        case .week:
            date.formatted(.dateTime.weekday(.abbreviated))
        case .month:
            date.formatted(.dateTime.day())
        }
    }
}

private struct ModelUsageRow: View {
    let model: TokenSnapshot.ModelUsage

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.provider.displayName.uppercased())
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(.secondary)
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
        .background(.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct StudioMetric: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased())
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(.secondary)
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
                .font(.system(size: 10, weight: appModel.selectedProvider == provider ? .semibold : .medium, design: .monospaced))
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(appModel.selectedProvider == provider ? providerTint(for: provider) : .white.opacity(0.04))
                .clipShape(Capsule())
                .foregroundStyle(appModel.selectedProvider == provider ? .primary : .secondary)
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
                .foregroundStyle(appModel.selectedRange == range ? .primary : .secondary)
            }
        }
    }

    var providerPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("PROVIDERS")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(1.0)
                .foregroundStyle(.secondary)

            ForEach(appModel.providerSummaries) { summary in
                ProviderStudioRow(summary: summary, share: providerShare(for: summary))
            }
        }
    }

    var taskPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TASK MATERIALS")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(1.0)
                .foregroundStyle(.secondary)

            ForEach(appModel.snapshot.tasks.prefix(4)) { task in
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(.white.opacity(0.85))
                        .frame(width: 18, height: 18)
                        .overlay {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .strokeBorder(.white.opacity(0.10), lineWidth: 1)
                        }
                        .opacity(Double(1.0 - task.kind.roughnessValue * 0.45))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(task.kind.rawValue.uppercased())
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        Text(task.kind.materialName)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Text("\(Int((task.share * 100).rounded()))%")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                }
            }
        }
        .padding(18)
        .background(.white.opacity(0.035))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    var modelsPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("MODELS")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(1.0)
                .foregroundStyle(.secondary)

            ForEach(appModel.snapshot.models) { model in
                ModelUsageRow(model: model)
            }
        }
    }

    var sourcePanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(appModel.dataSourceLabel)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
            if let importMessage = appModel.importMessage {
                Text(importMessage)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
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
        case .all:
            .white.opacity(0.14)
        case .openAI:
            Provider.openAI.accentColor.opacity(0.22)
        case .anthropic:
            Provider.anthropic.accentColor.opacity(0.22)
        case .cursor:
            Provider.cursor.accentColor.opacity(0.22)
        case .google:
            Provider.google.accentColor.opacity(0.22)
        }
    }
}

private struct ProviderStudioRow: View {
    let summary: ProviderSummary
    let share: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(summary.provider.displayName.uppercased())
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                Spacer()
                Text(summary.cost.formatted(.currency(code: "USD")))
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
            }

            HStack(spacing: 10) {
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(.white.opacity(0.06))
                        Capsule()
                            .fill(summary.provider.accentColor)
                            .frame(width: max(16, geometry.size.width * share))
                    }
                }
                .frame(height: 6)

                Text(summary.tokens.formatted(.number.notation(.compactName)))
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(width: 58, alignment: .trailing)
            }
        }
        .padding(14)
        .background(summary.provider.accentColor.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
