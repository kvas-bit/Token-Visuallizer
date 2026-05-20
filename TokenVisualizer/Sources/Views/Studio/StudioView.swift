import SwiftUI
import AppKit

/// Full analytics studio window for detailed token usage analysis.
/// Provides time range selection, import controls, source list, and comprehensive analytics panels.
@MainActor
struct StudioView: View {
    /// Store providing persistent event data
    let store: UsageStore

    /// Pure aggregator for computing summaries
    let aggregator: UsageAggregator

    /// Currently selected time range
    @State private var selectedRange: TimeRange = .last7Days

    /// Aggregated summary for current range
    @State private var summary: UsageSummary = UsageSummary.empty

    /// Whether the import panel is shown
    @State private var showingImportPanel = false

    /// Whether the clear confirmation alert is shown
    @State private var showingClearConfirm = false

    /// Unique sources from current events
    @State private var sources: [String] = []

    /// Selected source for filtering (nil = all sources)
    @State private var selectedSource: String?

    var body: some View {
        HSplitView {
            // MARK: - Left Panel: Controls and Navigation
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
                // Time range picker
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.sm) {
                    Text("TIME RANGE")
                        .font(DesignSystem.Typography.caption)
                        .foregroundColor(DesignSystem.Colors.secondaryText)
                        .tracking(0.5)

                    Picker("Range", selection: $selectedRange) {
                        Text("Today").tag(TimeRange.today)
                        Text("Yesterday").tag(TimeRange.yesterday)
                        Text("Last 7 Days").tag(TimeRange.last7Days)
                        Text("Week to Date").tag(TimeRange.weekToDate)
                        Text("Month to Date").tag(TimeRange.monthToDate)
                        Text("Last 30 Days").tag(TimeRange.last30Days)
                    }
                    .pickerStyle(.menu)
                }

                Divider()

                // Import section
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.sm) {
                    Text("IMPORT")
                        .font(DesignSystem.Typography.caption)
                        .foregroundColor(DesignSystem.Colors.secondaryText)
                        .tracking(0.5)

                    Button(action: { showingImportPanel = true }) {
                        Label("Import File", systemImage: "arrow.down.doc.fill")
                    }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity)

                    Button(action: loadSampleData) {
                        Label("Load Sample", systemImage: "sparkles.fill")
                    }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity)
                }

                Divider()

                // Source list
                if !sources.isEmpty {
                    VStack(alignment: .leading, spacing: DesignSystem.Spacing.sm) {
                        Text("SOURCES")
                            .font(DesignSystem.Typography.caption)
                            .foregroundColor(DesignSystem.Colors.secondaryText)
                            .tracking(0.5)

                        ScrollView(.vertical, showsIndicators: true) {
                            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                                Button(action: { selectedSource = nil }) {
                                    HStack {
                                        Text("All Sources")
                                            .font(DesignSystem.Typography.body)
                                        Spacer()
                                        if selectedSource == nil {
                                            Image(systemName: "checkmark")
                                                .font(.caption)
                                        }
                                    }
                                }
                                .buttonStyle(.bordered)

                                ForEach(sources, id: \.self) { source in
                                    Button(action: { selectedSource = source }) {
                                        HStack {
                                            Text(source)
                                                .font(DesignSystem.Typography.body)
                                                .lineLimit(1)
                                            Spacer()
                                            if selectedSource == source {
                                                Image(systemName: "checkmark")
                                                    .font(.caption)
                                            }
                                        }
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                        }
                    }

                    Divider()
                }

                // Clear data button
                Button(role: .destructive, action: { showingClearConfirm = true }) {
                    Label("Clear All Data", systemImage: "trash.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Spacer()
            }
            .frame(minWidth: 250, idealWidth: 300)
            .padding(DesignSystem.Spacing.md)
            .background(DesignSystem.Colors.secondaryBackground)

            // MARK: - Right Panel: Analytics
            analyticsPanel
        }
        .onAppear {
            updateData()
        }
        .onChange(of: selectedRange) {
            updateData()
        }
        .onChange(of: store.events) {
            updateData()
        }
        .onChange(of: selectedSource) {
            updateData()
        }
        .fileImporter(
            isPresented: $showingImportPanel,
            allowedContentTypes: [.json, .commaSeparatedText],
            onCompletion: handleFileImport
        )
        .alert("Clear All Data?", isPresented: $showingClearConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Clear", role: .destructive) {
                store.clearAll()
            }
        } message: {
            Text("This will permanently delete all imported token usage data. This action cannot be undone.")
        }
    }

    // MARK: - Right Panel Content

    @ViewBuilder
    private var analyticsPanel: some View {
        if summary.isEmpty {
            emptyAnalyticsView
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.lg) {
                    // 3D Token Sculpture
                    VStack(alignment: .leading, spacing: DesignSystem.Spacing.sm) {
                        Text("TOKEN SCULPTURE")
                            .font(DesignSystem.Typography.caption)
                            .foregroundColor(DesignSystem.Colors.secondaryText)
                            .tracking(0.5)

                        SculptureView(summary: summary)
                            .frame(height: 320)
                            .cornerRadius(DesignSystem.CornerRadius.lg)
                    }
                    .padding(DesignSystem.Spacing.md)
                    .background(DesignSystem.Colors.secondaryBackground)
                    .cornerRadius(DesignSystem.CornerRadius.lg)

                    // Summary header
                    if !summary.providers.isEmpty {
                        providerBreakdownView
                    }

                    // Model breakdown
                    if !summary.models.isEmpty {
                        modelBreakdownView
                    }

                    // Task breakdown
                    if !summary.tasks.isEmpty {
                        taskBreakdownView
                    }

                    // Timeline
                    if !summary.timeline.isEmpty {
                        timelineView
                    }

                    // Insights
                    let insights = InsightGenerator.insights(from: summary)
                    if !insights.isEmpty {
                        insightsView(insights)
                    }
                }
                .padding(DesignSystem.Spacing.lg)
            }
        }
    }

    private var emptyAnalyticsView: some View {
        VStack(spacing: DesignSystem.Spacing.lg) {
            Spacer()

            VStack(spacing: DesignSystem.Spacing.md) {
                Image(systemName: "chart.bar.xaxis.ascending")
                    .font(.system(size: 48))
                    .foregroundColor(DesignSystem.Colors.secondaryText)

                VStack(spacing: DesignSystem.Spacing.sm) {
                    Text("No Data Available")
                        .font(DesignSystem.Typography.headline)

                    Text("Import token usage data from JSON or CSV to view analytics.")
                        .font(DesignSystem.Typography.body)
                        .foregroundColor(DesignSystem.Colors.secondaryText)
                        .multilineTextAlignment(.center)
                }
            }

            Spacer()
        }
    }

    private var summaryHeaderView: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
            HStack(alignment: .top, spacing: DesignSystem.Spacing.lg) {
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                    Text("Total Tokens")
                        .font(DesignSystem.Typography.caption)
                        .foregroundColor(DesignSystem.Colors.secondaryText)

                    Text(summary.totalTokens.formattedTokens)
                        .font(DesignSystem.Typography.largeNumber)
                        .foregroundColor(DesignSystem.Colors.text)
                }

                VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                    Text("Total Cost")
                        .font(DesignSystem.Typography.caption)
                        .foregroundColor(DesignSystem.Colors.secondaryText)

                    Text(summary.totalCost.formattedCost)
                        .font(DesignSystem.Typography.largeNumber)
                        .foregroundColor(.green)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: DesignSystem.Spacing.xs) {
                    HStack(spacing: DesignSystem.Spacing.xs) {
                        Image(systemName: summary.changePercent >= 0 ? "arrow.up.right" : "arrow.down.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(summary.changePercent >= 0 ? .green : .red)

                        Text(String(format: "%.1f%%", abs(summary.changePercent)))
                            .font(DesignSystem.Typography.mediumNumber)
                            .foregroundColor(summary.changePercent >= 0 ? .green : .red)
                    }

                    Text("vs previous")
                        .font(DesignSystem.Typography.caption)
                        .foregroundColor(DesignSystem.Colors.secondaryText)
                }
            }

            HStack(spacing: DesignSystem.Spacing.md) {
                StatLabel(label: "Requests", value: "\(summary.eventCount)")
                StatLabel(label: "Input Tokens", value: summary.totalInputTokens.formattedTokens)
                StatLabel(label: "Output Tokens", value: summary.totalOutputTokens.formattedTokens)
                if summary.totalCachedTokens > 0 {
                    StatLabel(label: "Cached", value: summary.totalCachedTokens.formattedTokens)
                }
            }
        }
        .padding(DesignSystem.Spacing.md)
        .background(DesignSystem.Colors.secondaryBackground)
        .cornerRadius(DesignSystem.CornerRadius.lg)
    }

    private var providerBreakdownView: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
            Text("PROVIDER BREAKDOWN")
                .font(DesignSystem.Typography.caption)
                .foregroundColor(DesignSystem.Colors.secondaryText)
                .tracking(0.5)

            VStack(spacing: DesignSystem.Spacing.md) {
                ForEach(summary.providers) { provider in
                    BreakdownRow(
                        name: provider.provider,
                        tokens: provider.totalTokens,
                        percentage: provider.percentage,
                        cost: provider.estimatedCost,
                        color: DesignSystem.Colors.providerColor(provider.provider)
                    )
                }
            }
        }
        .padding(DesignSystem.Spacing.md)
        .background(DesignSystem.Colors.secondaryBackground)
        .cornerRadius(DesignSystem.CornerRadius.lg)
    }

    private var modelBreakdownView: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
            Text("MODEL BREAKDOWN")
                .font(DesignSystem.Typography.caption)
                .foregroundColor(DesignSystem.Colors.secondaryText)
                .tracking(0.5)

            VStack(spacing: DesignSystem.Spacing.sm) {
                ForEach(summary.models.prefix(8)) { model in
                    HStack(spacing: DesignSystem.Spacing.md) {
                        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                            Text(model.model)
                                .font(DesignSystem.Typography.body)
                                .foregroundColor(DesignSystem.Colors.text)

                            Text(model.provider)
                                .font(DesignSystem.Typography.caption)
                                .foregroundColor(DesignSystem.Colors.secondaryText)
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: DesignSystem.Spacing.xs) {
                            Text(model.totalTokens.formattedTokens)
                                .font(DesignSystem.Typography.caption)
                                .foregroundColor(DesignSystem.Colors.text)

                            Text(model.estimatedCost.formattedCost)
                                .font(DesignSystem.Typography.caption)
                                .foregroundColor(.green)
                        }
                    }
                    .padding(DesignSystem.Spacing.sm)
                    .background(DesignSystem.Colors.background)
                    .cornerRadius(DesignSystem.CornerRadius.sm)
                }
            }
        }
        .padding(DesignSystem.Spacing.md)
        .background(DesignSystem.Colors.secondaryBackground)
        .cornerRadius(DesignSystem.CornerRadius.lg)
    }

    private var taskBreakdownView: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
            Text("TASK BREAKDOWN")
                .font(DesignSystem.Typography.caption)
                .foregroundColor(DesignSystem.Colors.secondaryText)
                .tracking(0.5)

            VStack(spacing: DesignSystem.Spacing.md) {
                ForEach(summary.tasks) { task in
                    BreakdownRow(
                        name: task.task.capitalized,
                        tokens: task.totalTokens,
                        percentage: task.percentage,
                        cost: task.estimatedCost,
                        color: DesignSystem.Colors.taskColor(task.task)
                    )
                }
            }
        }
        .padding(DesignSystem.Spacing.md)
        .background(DesignSystem.Colors.secondaryBackground)
        .cornerRadius(DesignSystem.CornerRadius.lg)
    }

    private var timelineView: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
            Text("USAGE TIMELINE")
                .font(DesignSystem.Typography.caption)
                .foregroundColor(DesignSystem.Colors.secondaryText)
                .tracking(0.5)

            TimelineChart(timeline: summary.timeline)
        }
        .padding(DesignSystem.Spacing.md)
        .background(DesignSystem.Colors.secondaryBackground)
        .cornerRadius(DesignSystem.CornerRadius.lg)
    }

    private func insightsView(_ insights: [String]) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
            Text("INSIGHTS")
                .font(DesignSystem.Typography.caption)
                .foregroundColor(DesignSystem.Colors.secondaryText)
                .tracking(0.5)

            VStack(spacing: DesignSystem.Spacing.sm) {
                ForEach(insights, id: \.self) { insight in
                    HStack(alignment: .top, spacing: DesignSystem.Spacing.sm) {
                        Image(systemName: "lightbulb.fill")
                            .font(.caption)
                            .foregroundColor(DesignSystem.Colors.accent)
                            .padding(.top, 2)

                        Text(insight)
                            .font(DesignSystem.Typography.body)
                            .foregroundColor(DesignSystem.Colors.text)
                            .lineLimit(4)
                    }
                    .padding(DesignSystem.Spacing.sm)
                    .background(DesignSystem.Colors.background)
                    .cornerRadius(DesignSystem.CornerRadius.sm)
                }
            }
        }
        .padding(DesignSystem.Spacing.md)
        .background(DesignSystem.Colors.secondaryBackground)
        .cornerRadius(DesignSystem.CornerRadius.lg)
    }

    // MARK: - Helpers

    private func updateData() {
        let filteredEvents = selectedSource.map { source in
            store.events.filter { $0.source == source }
        } ?? store.events

        summary = UsageAggregator.summarize(events: filteredEvents, range: selectedRange)
        sources = Array(Set(store.events.map { $0.source })).sorted()
    }

    private func handleFileImport(result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            importFile(at: url)
        case .failure(let error):
            print("File import error: \(error)")
        }
    }

    private func importFile(at url: URL) {
        Task { @MainActor in
            guard url.startAccessingSecurityScopedResource() else { return }
            defer { url.stopAccessingSecurityScopedResource() }

            do {
                let data = try Data(contentsOf: url)
                let isJSON = url.pathExtension.lowercased() == "json"

                if isJSON {
                    let parser = JSONUsageParser()
                    let result = await parser.parse(data: data, source: url.lastPathComponent)
                    store.importEvents(result.events, errors: result.errors)
                } else {
                    let parser = CSVUsageParser()
                    let result = await parser.parse(data: data, source: url.lastPathComponent)
                    store.importEvents(result.events, errors: result.errors)
                }
            } catch {
                print("Failed to load file: \(error)")
            }
        }
    }

    private func loadSampleData() {
        store.addSampleData()
    }
}

// MARK: - Subcomponents

private struct StatLabel: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
            Text(label)
                .font(DesignSystem.Typography.caption)
                .foregroundColor(DesignSystem.Colors.secondaryText)

            Text(value)
                .font(DesignSystem.Typography.smallNumber)
                .foregroundColor(DesignSystem.Colors.text)
        }
    }
}

private struct BreakdownRow: View {
    let name: String
    let tokens: Int
    let percentage: Double
    let cost: Double
    let color: Color

    var body: some View {
        VStack(spacing: DesignSystem.Spacing.sm) {
            HStack(spacing: DesignSystem.Spacing.md) {
                HStack(spacing: DesignSystem.Spacing.sm) {
                    Circle()
                        .fill(color)
                        .frame(width: 8, height: 8)

                    Text(name)
                        .font(DesignSystem.Typography.body)
                        .foregroundColor(DesignSystem.Colors.text)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: DesignSystem.Spacing.xs) {
                    HStack(spacing: DesignSystem.Spacing.md) {
                        Text(tokens.formattedTokens)
                            .font(DesignSystem.Typography.caption)
                            .foregroundColor(DesignSystem.Colors.text)

                        Text(percentage.formattedPercent)
                            .font(DesignSystem.Typography.caption)
                            .foregroundColor(DesignSystem.Colors.secondaryText)

                        Text(cost.formattedCost)
                            .font(DesignSystem.Typography.caption)
                            .foregroundColor(.green)
                    }
                }
            }

            // Progress bar
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm)
                        .fill(DesignSystem.Colors.background)

                    RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm)
                        .fill(color.opacity(0.7))
                        .frame(width: geometry.size.width * CGFloat(percentage) / 100.0)
                }
            }
            .frame(height: 6)
        }
    }
}

private struct TimelineChart: View {
    let timeline: [TimelineBucket]

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
            if timeline.isEmpty {
                Text("No timeline data")
                    .font(DesignSystem.Typography.body)
                    .foregroundColor(DesignSystem.Colors.secondaryText)
            } else {
                let maxTokens = timeline.map { $0.totalTokens }.max() ?? 1

                HStack(alignment: .bottom, spacing: DesignSystem.Spacing.xs) {
                    ForEach(timeline.suffix(14)) { bucket in
                        VStack(spacing: DesignSystem.Spacing.xs) {
                            // Bar
                            GeometryReader { geometry in
                                let dominantProvider = bucket.providers.max(by: { $0.value < $1.value })?.key ?? ""
                                let height = geometry.size.height * CGFloat(bucket.totalTokens) / CGFloat(maxTokens)

                                VStack(spacing: 0) {
                                    Spacer()
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(DesignSystem.Colors.providerColor(dominantProvider))
                                        .frame(height: max(2, height))
                                }
                            }
                            .frame(minHeight: 20)

                            // Date label
                            Text(formatDate(bucket.date))
                                .font(.system(size: 8))
                                .foregroundColor(DesignSystem.Colors.secondaryText)
                                .lineLimit(1)
                        }
                    }
                }
            }
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM/dd"
        return formatter.string(from: date)
    }
}

// MARK: - Preview

#Preview {
    @State var store = UsageStore()
    return StudioView(store: store, aggregator: UsageAggregator())
}
