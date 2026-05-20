import SwiftUI
import AppKit

/// Main menu bar popover view (380x540pt).
/// When opened: "bam, it's a visualization" — the 3D sculpture fills the entire popover.
/// Thin translucent overlay controls float at the bottom.
@MainActor
struct MenuSurfaceView: View {
    let store: UsageStore
    let aggregator: UsageAggregator

    @State private var selectedRange: TimeRange = .today
    @State private var summary: UsageSummary = UsageSummary.empty
    @State private var showingImportPanel = false
    @State private var showingClearConfirm = false

    var body: some View {
        ZStack {
            // Full-bleed 3D art piece — the sculpture fills entire 380x540pt
            SculptureView(summary: summary)
                .frame(width: 380, height: 540)

            // Thin translucent overlay at bottom
            VStack(spacing: 4) {
                Spacer()

                // Time range pills
                HStack(spacing: 8) {
                    ForEach(timeRangeOptions, id: \.self) { range in
                        Button(action: { selectedRange = range }) {
                            Text(range.displayString)
                                .font(.system(size: 11, weight: .medium))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                        }
                        .buttonStyle(TimeRangePillStyle(isSelected: selectedRange == range))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial)
                .cornerRadius(20)

                // Action buttons
                HStack(spacing: 8) {
                    ActionButton(icon: "arrow.down.doc", label: "Import") {
                        showingImportPanel = true
                    }
                    ActionButton(icon: "square.stack.3d.up", label: "Studio") {
                        openStudio()
                    }
                    ActionButton(icon: "trash", label: "Clear") {
                        showingClearConfirm = true
                    }
                    ActionButton(icon: "power", label: "Quit") {
                        quitApp()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial)
                .cornerRadius(20)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .onAppear {
            updateSummary()
        }
        .onChange(of: store.events.count) {
            updateSummary()
        }
        .onChange(of: selectedRange) {
            updateSummary()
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
            Text("This will permanently delete all token usage data. This action cannot be undone.")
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
                if url.pathExtension.lowercased() == "json" {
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

    private func openStudio() {
        NotificationCenter.default.post(name: NSNotification.Name("openStudio"), object: nil)
    }

    private func quitApp() {
        NSApp.terminate(nil)
    }

    private let timeRangeOptions: [TimeRange] = [.today, .last7Days, .last30Days]
}

// MARK: - Action Button

private struct ActionButton: View {
    let icon: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10))
                Text(label)
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundColor(.primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Time Range Pill Style

private struct TimeRangePillStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(isSelected ? Color.white : Color.primary.opacity(0.8))
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(isSelected ? Color.accentColor : Color.clear)
            )
            .opacity(configuration.isPressed ? 0.7 : 1.0)
    }
}

// MARK: - TimeRange Extension

extension TimeRange {
    var displayString: String {
        switch self {
        case .today: return "Today"
        case .yesterday: return "Yesterday"
        case .last7Days: return "7 Days"
        case .weekToDate: return "Week"
        case .monthToDate: return "Month"
        case .last30Days: return "30 Days"
        case .allTime: return "All Time"
        case .custom: return "Custom"
        }
    }
}

// MARK: - UsageSummary Extension

extension UsageSummary {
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
    MenuSurfaceView(store: UsageStore(), aggregator: UsageAggregator())
        .frame(width: 380, height: 540)
}