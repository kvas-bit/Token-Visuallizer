import AppKit
import SwiftUI

@MainActor
class StudioWindowController: NSWindowController {
    init(store: UsageStore, aggregator: UsageAggregator) {
        let window = NSWindow(
            contentRect: NSRect(x: 100, y: 100, width: 900, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )

        window.title = "Token Visualizer Studio"
        window.minSize = NSSize(width: 900, height: 600)

        let studioView = StudioView(store: store, aggregator: aggregator)
        let hostingController = NSHostingController(rootView: studioView)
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
}
