import AppKit
import SwiftUI

@MainActor
class PopoverController {
    private let popover: NSPopover
    private var eventMonitor: Any?

    init(store: UsageStore, aggregator: UsageAggregator) {
        popover = NSPopover()
        popover.contentSize = CGSize(width: 380, height: 540)
        popover.behavior = .transient

        let hostingController = NSHostingController(rootView: MenuSurfaceView(store: store, aggregator: aggregator))
        popover.contentViewController = hostingController
    }

    func show(relativeTo button: NSButton) {
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        setupEventMonitor()
    }

    func close() {
        popover.performClose(nil)
        removeEventMonitor()
    }

    var isShown: Bool {
        popover.isShown
    }

    private func setupEventMonitor() {
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self, self.popover.isShown else { return event }
            guard let popoverWindow = self.popover.contentViewController?.view.window else { return event }
            if !popoverWindow.frame.contains(event.locationInWindow) {
                self.close()
            }
            return event
        }
    }

    private func removeEventMonitor() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
}
