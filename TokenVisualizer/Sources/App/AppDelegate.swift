import AppKit
import os.log

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    private let logger = Logger(subsystem: "com.tokenvisualizer.app", category: "AppDelegate")

    private var statusItemController: StatusItemController?
    private var studioWindowController: StudioWindowController?

    let store = UsageStore()
    let aggregator = UsageAggregator()
    private var dataCollector: AutoDataCollector?

    func applicationDidFinishLaunching(_ notification: Notification) {
        logger.info("AppDelegate: applicationDidFinishLaunching")

        NSApp.setActivationPolicy(.accessory)

        statusItemController = StatusItemController(store: store, aggregator: aggregator)
        logger.info("AppDelegate: status item created")

        // Auto-collect from all AI tools immediately
        dataCollector = AutoDataCollector(store: store)
        dataCollector?.startAutoCollection()
        logger.info("AppDelegate: auto data collection started")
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
