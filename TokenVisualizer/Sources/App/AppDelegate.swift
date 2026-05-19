import AppKit
import os.log

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    private let logger = Logger(subsystem: "com.tokenvisualizer.app", category: "AppDelegate")

    private var statusItemController: StatusItemController?
    private var studioWindowController: StudioWindowController?

    let store = UsageStore()
    let aggregator = UsageAggregator()

    func applicationDidFinishLaunching(_ notification: Notification) {
        logger.info("AppDelegate: applicationDidFinishLaunching")

        NSApp.setActivationPolicy(.accessory)

        statusItemController = StatusItemController(store: store, aggregator: aggregator)
        logger.info("AppDelegate: status item created")
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    func openStudio() {
        if studioWindowController == nil {
            studioWindowController = StudioWindowController(store: store, aggregator: aggregator)
        }
        studioWindowController?.showWindow(nil)
    }
}
