import Foundation
import os.log

private let logger = Logger(subsystem: "com.tokenvisualizer", category: "AutoDataCollector")

@MainActor
final class AutoDataCollector {
    private let store: UsageStore
    private var refreshTimer: Timer?

    init(store: UsageStore) {
        self.store = store
    }

    func startAutoCollection() {
        Task { await runCollection() }
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.runCollection() }
        }
        logger.info("AutoDataCollector: started")
    }

    func stopAutoCollection() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    private func runCollection() async {
        let allEvents = await collectInBackground()
        store.importEvents(allEvents, errors: [])
        logger.info("AutoDataCollector: stored \(allEvents.count) total events")
    }

    private func collectInBackground() async -> [UsageEvent] {
        // Run parsers on a background thread via detached task
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .background).async {
                var events: [UsageEvent] = []

                let claude = ClaudeCodeCollector().collect()
                logger.info("ClaudeCode: \(claude.count) events")
                events += claude

                let codex = CodexCollector().collect()
                logger.info("Codex: \(codex.count) events")
                events += codex

                let gemini = GeminiCollector().collect()
                logger.info("Gemini: \(gemini.count) events")
                events += gemini

                let cursor = CursorCollector().collect()
                logger.info("Cursor: \(cursor.count) events")
                events += cursor

                continuation.resume(returning: events)
            }
        }
    }
}
