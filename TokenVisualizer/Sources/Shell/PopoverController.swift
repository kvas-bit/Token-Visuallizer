import AppKit
import SwiftUI

@MainActor
class PopoverController {
    private let popover: NSPopover

    init(store: UsageStore, aggregator: UsageAggregator) {
        popover = NSPopover()
        popover.contentSize = CGSize(width: 380, height: 540)
        // .applicationDefined lets us control dismissal; we rely on the status-item
        // toggle rather than any automatic dismiss so button clicks always register.
        popover.behavior = .applicationDefined

        let hostingController = NSHostingController(
            rootView: MenuSurfaceView(store: store, aggregator: aggregator)
        )
        popover.contentViewController = hostingController
    }

    func show(relativeTo button: NSButton) {
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    func close() {
        popover.performClose(nil)
    }

    var isShown: Bool { popover.isShown }
}
