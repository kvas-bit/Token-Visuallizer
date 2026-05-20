import AppKit
import SwiftUI

/// Art window — 900x600pt focused entirely on the 3D sculpture.
/// No chrome, no top bar — pure immersive art.
@MainActor
class ArtWindowController: NSWindowController {
    init(store: UsageStore, aggregator: UsageAggregator) {
        let window = NSWindow(
            contentRect: NSRect(x: 150, y: 150, width: 900, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )

        window.title = "Token Visualizer"
        window.minSize = NSSize(width: 700, height: 500)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden

        let contentView = ArtContentView(store: store, aggregator: aggregator)
        let hostingController = NSHostingController(rootView: contentView)
        window.contentViewController = hostingController

        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        window?.makeKeyAndOrderFront(sender)
        NSApp.activate(ignoringOtherApps: true)
    }

    var isVisible: Bool {
        window?.isVisible ?? false
    }
}

// MARK: - Art Content View

private struct ArtContentView: View {
    let store: UsageStore
    let aggregator: UsageAggregator

    @State private var selectedRange: TimeRange = .last7Days
    @State private var summary: UsageSummary = UsageSummary.empty

    var body: some View {
        ZStack {
            // Full-bleed 3D sculpture — no chrome
            SculptureView(summary: summary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Floating time range pills at bottom center
            VStack {
                Spacer()
                HStack(spacing: 8) {
                    ForEach(timeRangeOptions, id: \.self) { range in
                        Button(action: { selectedRange = range }) {
                            Text(range.displayString)
                                .font(.system(size: 11, weight: .medium))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(TimeRangePillStyle(isSelected: selectedRange == range))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial)
                .cornerRadius(24)
                .padding(.bottom, 24)
            }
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
    }

    private func updateSummary() {
        summary = UsageAggregator.summarize(events: store.events, range: selectedRange)
    }

    private let timeRangeOptions: [TimeRange] = [.today, .last7Days, .last30Days]
}

// MARK: - Time Range Pill Style

private struct TimeRangePillStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(isSelected ? Color.white : Color.primary.opacity(0.8))
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(isSelected ? Color.accentColor : Color.clear)
            )
            .opacity(configuration.isPressed ? 0.7 : 1.0)
    }
}