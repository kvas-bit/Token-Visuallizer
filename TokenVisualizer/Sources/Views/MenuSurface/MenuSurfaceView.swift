import SwiftUI
import AppKit

/// Main menu bar popover view (380x540pt) showing token usage summary and quick actions.
/// Displays time range selector, primary stats, provider breakdown, and action buttons.
@MainActor
struct MenuSurfaceView: View {
    /// Store providing persistent event data
    let store: UsageStore

    /// Pure aggregator for computing summaries
    let aggregator: UsageAggregator

    /// Currently selected time range
    @State private var selectedRange: TimeRange = .today

    /// Aggregated summary for current range
    @State private var summary: UsageSummary = UsageSummary.empty

    /// Whether the import file panel is presented
    @State private var showingImportPanel = false

    /// Whether the clear confirmation alert is shown
    @State private var showingClearConfirm = false

    var body: some View {
        ZStack {
            DesignSystem.Colors.background
                .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
                    // MARK: - Header
                    headerView

                    // MARK: - Time Range Selector
                    timeRangeSelector

                    if summary.isEmpty {
                        // MARK: - Empty State
                        emptyStateView
                    } else {
                        // MARK: - Primary Stats Grid
                        primaryStatsGrid

                        // MARK: - Mini Provider Bar
                        if !summary.providers.isEmpty {
                            MiniProviderBar(providers: summary.providers)
                        }

                        // MARK: - Change Indicator
                        changeIndicatorView
                    }

                    Spacer()

                    // MARK: - Action Buttons
                    actionsSection
                }
                .padding(DesignSystem.Spacing.md)
            }
        }
        .onAppear {
            updateSummary()
        }
        .onChange(of: selectedRange) {
            updateSummary()
        }
        .onChange(of: store.events) {
            updateSummary()
        }
    }

    // MARK: - Subviews

    private var headerView: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
            Text("TOKEN VISUALIZER")
                .font(DesignSystem.Typography.caption)
                .foregroundColor(DesignSystem.Colors.secondaryText)
                .tracking(1.0)

            HStack(spacing: DesignSystem.Spacing.sm) {
                Image(systemName: "clock.fill")
                    .font(.system(size: 10))
                    .foregroundColor(DesignSystem.Colors.accent)

                Text(formattedCurrentTime)
                    .font(DesignSystem.Typography.caption)
                    .foregroundColor(DesignSystem.Colors.text)
            }
        }
    }

    private var timeRangeSelector: some View {
        HStack(spacing: DesignSystem.Spacing.sm) {
            ForEach(timeRangeOptions, id: \.self) { range in
                Button(action: { selectedRange = range }) {
                    Text(range.displayString)
                        .font(DesignSystem.Typography.caption)
                        .padding(.horizontal, DesignSystem.Spacing.sm)
                        .padding(.vertical, DesignSystem.Spacing.xs)
                }
                .buttonStyle(TimeRangeButtonStyle(isSelected: selectedRange == range))
            }
            Spacer()
        }
    }

    private var primaryStatsGrid: some View {
        VStack(spacing: DesignSystem.Spacing.md) {
            // Top row: Total Tokens & Cost
            HStack(spacing: DesignSystem.Spacing.md) {
                StatCard(
                    label: "Total Tokens",
                    value: summary.totalTokens.formattedTokens,
                    sublabel: "\(summary.totalInputTokens.formattedTokens) input"
                )

                StatCard(
                    label: "Estimated Cost",
                    value: summary.totalCost.formattedCost,
                    sublabel: "\(summary.eventCount) events",
                    valueColor: .green
                )
            }

            // Bottom row: Provider & Task
            HStack(spacing: DesignSystem.Spacing.md) {
                if let provider = summary.dominantProvider {
                    StatCard(
                        label: "Top Provider",
                        value: provider,
                        sublabel: providerPercentage(provider),
                        accentColor: DesignSystem.Colors.providerColor(provider)
                    )
                } else {
                    StatCard(
                        label: "Top Provider",
                        value: "—",
                        sublabel: "No data"
                    )
                }

                if let task = summary.dominantTask {
                    StatCard(
                        label: "Top Task",
                        value: task.capitalized,
                        sublabel: taskPercentage(task),
                        accentColor: DesignSystem.Colors.taskColor(task)
                    )
                } else {
                    StatCard(
                        label: "Top Task",
                        value: "—",
                        sublabel: "No data"
                    )
                }
            }
        }
    }

    private var changeIndicatorView: some View {
        HStack(spacing: DesignSystem.Spacing.sm) {
            Image(systemName: summary.changePercent >= 0 ? "arrow.up.right" : "arrow.down.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(summary.changePercent >= 0 ? .green : .red)

            Text(String(format: "%.0f%%", abs(summary.changePercent)))
                .font(DesignSystem.Typography.caption)
                .foregroundColor(summary.changePercent >= 0 ? .green : .red)

            Text("vs previous period")
                .font(DesignSystem.Typography.caption)
                .foregroundColor(DesignSystem.Colors.secondaryText)

            Spacer()
        }
        .padding(.horizontal, DesignSystem.Spacing.sm)
        .padding(.vertical, DesignSystem.Spacing.xs)
        .background(DesignSystem.Colors.secondaryBackground)
        .cornerRadius(DesignSystem.CornerRadius.sm)
    }

    private var emptyStateView: some View {
        VStack(spacing: DesignSystem.Spacing.md) {
            Image(systemName: "doc.text.image")
                .font(.system(size: 32))
                .foregroundColor(DesignSystem.Colors.secondaryText)

            VStack(spacing: DesignSystem.Spacing.xs) {
                Text("No Token Data")
                    .font(DesignSystem.Typography.headline)
                    .foregroundColor(DesignSystem.Colors.text)

                Text("Import a JSON or CSV file to begin tracking your AI token usage.")
                    .font(DesignSystem.Typography.body)
                    .foregroundColor(DesignSystem.Colors.secondaryText)
                    .lineLimit(3)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: DesignSystem.Spacing.md) {
                Button(action: loadSampleData) {
                    Label("Load Sample", systemImage: "sparkles")
                        .font(DesignSystem.Typography.caption)
                }
                .buttonStyle(.bordered)

                Button(action: { showingImportPanel = true }) {
                    Label("Import File", systemImage: "doc.badge.plus")
                        .font(DesignSystem.Typography.caption)
                }
                .buttonStyle(.borderedProminent)
            }

            Spacer()
        }
        .frame(maxHeight: .infinity)
        .padding(.vertical, DesignSystem.Spacing.lg)
    }

    private var actionsSection: some View {
        VStack(spacing: DesignSystem.Spacing.sm) {
            Divider()
                .padding(.vertical, DesignSystem.Spacing.sm)

            HStack(spacing: DesignSystem.Spacing.sm) {
                Button(action: { showingImportPanel = true }) {
                    Image(systemName: "arrow.down.doc")
                        .frame(width: 16)
                    Text("Import")
                }
                .buttonStyle(.bordered)
                .help("Import JSON or CSV file")

                Button(action: openStudio) {
                    Image(systemName: "chart.bar.xaxis")
                        .frame(width: 16)
                    Text("Studio")
                }
                .buttonStyle(.bordered)
                .help("Open analytics studio")

                Button(action: { showingClearConfirm = true }) {
                    Image(systemName: "trash")
                        .frame(width: 16)
                }
                .buttonStyle(.bordered)
                .help("Clear all data")

                Spacer()

                Button(action: quitApp) {
                    Image(systemName: "power")
                        .frame(width: 16)
                }
                .buttonStyle(.bordered)
                .help("Quit app")
            }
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

    // MARK: - Helpers

    private func updateSummary() {
        summary = UsageAggregator.summarize(events: store.events, range: selectedRange)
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

    private func openStudio() {
        NotificationCenter.default.post(name: NSNotification.Name("openStudio"), object: nil)
    }

    private func quitApp() {
        NSApp.terminate(nil)
    }

    private func providerPercentage(_ provider: String) -> String {
        guard let agg = summary.providers.first(where: { $0.provider == provider }) else {
            return "0%"
        }
        return agg.percentage.formattedPercent
    }

    private func taskPercentage(_ task: String) -> String {
        guard let agg = summary.tasks.first(where: { $0.task == task }) else {
            return "0%"
        }
        return agg.percentage.formattedPercent
    }

    private var formattedCurrentTime: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: Date.now)
    }

    private let timeRangeOptions: [TimeRange] = [
        .today,
        .last7Days,
        .last30Days,
    ]
}

// MARK: - Stat Card Component

private struct StatCard: View {
    let label: String
    let value: String
    let sublabel: String
    var valueColor: Color = .primary
    var accentColor: Color? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
            Text(label)
                .font(DesignSystem.Typography.caption)
                .foregroundColor(DesignSystem.Colors.secondaryText)

            if accentColor != nil {
                HStack(spacing: DesignSystem.Spacing.xs) {
                    Circle()
                        .fill(accentColor ?? .clear)
                        .frame(width: 4, height: 4)

                    Text(value)
                        .font(DesignSystem.Typography.mediumNumber)
                        .foregroundColor(valueColor)
                }
            } else {
                Text(value)
                    .font(DesignSystem.Typography.mediumNumber)
                    .foregroundColor(valueColor)
            }

            Text(sublabel)
                .font(DesignSystem.Typography.caption)
                .foregroundColor(DesignSystem.Colors.tertiaryText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DesignSystem.Spacing.sm)
        .background(DesignSystem.Colors.secondaryBackground)
        .cornerRadius(DesignSystem.CornerRadius.sm)
    }
}

// MARK: - Time Range Button Style

private struct TimeRangeButtonStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(isSelected ? .white : DesignSystem.Colors.text)
            .background(
                Capsule()
                    .fill(isSelected ? DesignSystem.Colors.accent : DesignSystem.Colors.secondaryBackground)
            )
            .opacity(configuration.isPressed ? 0.8 : 1.0)
    }
}

// MARK: - TimeRange Extension

extension TimeRange: Equatable {
    var displayString: String {
        switch self {
        case .today:
            return "Today"
        case .yesterday:
            return "Yesterday"
        case .last7Days:
            return "7 Days"
        case .weekToDate:
            return "Week"
        case .monthToDate:
            return "Month"
        case .last30Days:
            return "30 Days"
        case .custom:
            return "Custom"
        }
    }

    static func == (lhs: TimeRange, rhs: TimeRange) -> Bool {
        switch (lhs, rhs) {
        case (.today, .today): return true
        case (.yesterday, .yesterday): return true
        case (.last7Days, .last7Days): return true
        case (.weekToDate, .weekToDate): return true
        case (.monthToDate, .monthToDate): return true
        case (.last30Days, .last30Days): return true
        case (.custom(let ls, let le), .custom(let rs, let re)):
            return ls == rs && le == re
        default:
            return false
        }
    }
}

// MARK: - UsageSummary Extension

extension UsageSummary {
    /// Empty summary for initial state or error conditions.
    static let empty = UsageSummary(
        totalTokens: 0,
        totalInputTokens: 0,
        totalOutputTokens: 0,
        totalCachedTokens: 0,
        totalCost: 0.0,
        eventCount: 0,
        dominantProvider: nil,
        dominantTask: nil,
        providers: [],
        models: [],
        tasks: [],
        timeline: [],
        previousPeriodTokens: 0,
        changePercent: 0.0,
        largestSpike: nil,
        isEmpty: true
    )
}

#Preview {
    @State var store = UsageStore()
    return MenuSurfaceView(store: store, aggregator: UsageAggregator())
        .frame(width: 380, height: 540)
}
