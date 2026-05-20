import Foundation
import os.log

private let logger = Logger(subsystem: "com.tokenvisualizer", category: "GeminiCollector")

// Gemini CLI does not store per-message token counts locally.
// We infer session activity from history markers and project metadata.
struct GeminiCollector {
    static let historyDir = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".gemini/history")

    func collect() -> [UsageEvent] {
        guard FileManager.default.fileExists(atPath: Self.historyDir.path) else {
            logger.info("Gemini: history dir not found — skipping")
            return []
        }

        var events: [UsageEvent] = []
        let fm = FileManager.default
        let enumerator = fm.enumerator(at: Self.historyDir, includingPropertiesForKeys: [.contentModificationDateKey], options: [])

        while let url = enumerator?.nextObject() as? URL {
            // .project_root marker = a project session exists
            guard url.lastPathComponent == ".project_root" else { continue }

            // Get modification date of the marker as the session date
            let attrs = try? fm.attributesOfItem(atPath: url.path)
            let modDate = (attrs?[.modificationDate] as? Date) ?? Date()

            let project = url.deletingLastPathComponent().lastPathComponent

            // Emit a synthetic "session" event — actual token counts not available locally
            // We use a fixed baseline representing average Gemini CLI session (~50K tokens)
            let inputEstimate = 35_000
            let outputEstimate = 15_000
            let cost = estimatedCost(input: inputEstimate, output: outputEstimate)
            let recordID = "\(project):\(modDate.timeIntervalSince1970)"

            events.append(UsageEvent(
                timestamp: modDate,
                provider: "Google",
                model: "Gemini 3.1 Pro",
                inputTokens: inputEstimate,
                outputTokens: outputEstimate,
                cachedTokens: 0,
                estimatedCost: cost,
                task: "coding",
                source: "gemini-cli",
                sourceRecordID: String(recordID.hashValue),
                project: project,
                tool: "Gemini CLI"
            ))
        }

        logger.info("Gemini: synthesized \(events.count) session events from history markers")
        return events
    }

    private func estimatedCost(input: Int, output: Int) -> Double {
        // Gemini 3.1 Pro (May 2026): $0.70/MTok input, output FREE standard tier
        return (Double(input) * 0.70 + Double(output) * 0.0) / 1_000_000
    }
}
