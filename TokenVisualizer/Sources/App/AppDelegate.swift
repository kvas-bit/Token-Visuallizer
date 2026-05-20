import AppKit
import os.log

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    private let logger = Logger(subsystem: "com.tokenvisualizer.app", category: "AppDelegate")

    private var statusItemController: StatusItemController?
    var artWindowController: ArtWindowController?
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

        // Listen for openStudio notification from MenuSurfaceView
        NotificationCenter.default.addObserver(
            forName: NSNotification.Name("openStudio"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.showArtWindow()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    func showArtWindow() {
        if artWindowController == nil {
            artWindowController = ArtWindowController(store: store, aggregator: aggregator)
        }
        artWindowController?.showWindow(nil)
    }

    func openStudio() {
        showArtWindow()
    }
}
