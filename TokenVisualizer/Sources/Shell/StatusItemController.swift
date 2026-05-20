import AppKit
import os.log

@MainActor
class StatusItemController {
    private let logger = Logger(subsystem: "com.tokenvisualizer.shell", category: "StatusItemController")
    private let statusItem: NSStatusItem
    private var popoverController: PopoverController?

    init(store: UsageStore, aggregator: UsageAggregator) {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            if let icon = NSImage(systemSymbolName: "waveform.and.sparkles", accessibilityDescription: "Token Visualizer") {
                button.image = icon
                button.image?.isTemplate = true
            } else {
                button.title = "TV"
            }
            button.toolTip = "Token Visualizer"
            button.action = #selector(togglePopover(_:))
            button.target = self
        }

        logger.info("StatusItemController: status item installed, button=\(self.statusItem.button?.title ?? "nil")")

        popoverController = PopoverController(store: store, aggregator: aggregator)
    }

    @objc func togglePopover(_ sender: Any?) {
        guard let button = statusItem.button else { return }

        if let popoverController = popoverController, popoverController.isShown {
            popoverController.close()
        } else {
            popoverController?.show(relativeTo: button)
        }
    }
}