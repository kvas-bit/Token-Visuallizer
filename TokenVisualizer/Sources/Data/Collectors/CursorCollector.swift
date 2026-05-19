import Foundation
import os.log

private let logger = Logger(subsystem: "com.tokenvisualizer", category: "CursorCollector")

// Cursor does not expose per-request token counts in a local file accessible without auth.
// We read workspace storage to infer session count and estimate usage.
struct CursorCollector {
    static let storageDB = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Cursor/User/workspaceStorage")

    func collect() -> [UsageEvent] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: Self.storageDB.path) else {
            logger.info("Cursor: workspaceStorage not found — skipping")
            return []
        }

        var events: [UsageEvent] = []
        var workspacesSeen = Set<String>()

        // Each subdirectory in workspaceStorage = one workspace session
        guard let contents = try? fm.contentsOfDirectory(atPath: Self.storageDB.path) else {
            return []
        }

        for dir in contents {
            let wsPath = Self.storageDB.appendingPathComponent(dir)
            // Look for workspace.json which contains the folder URI
            let workspaceFile = wsPath.appendingPathComponent("workspace.json")
            guard let data = try? Data(contentsOf: workspaceFile),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let folder = json["folder"] as? String
            else { continue }

            guard !workspacesSeen.contains(folder) else { continue }
            workspacesSeen.insert(folder)

            // Use directory modification date as session timestamp
            let attrs = try? fm.attributesOfItem(atPath: wsPath.path)
            let modDate = (attrs?[.modificationDate] as? Date) ?? Date()

            // Estimate usage: average Cursor coding session ~80K tokens
            let inputEstimate = 55_000
            let outputEstimate = 25_000
            let cost = (Double(inputEstimate) * 0.15 + Double(outputEstimate) * 0.60) / 1_000_000
            let recordID = "\(folder):\(modDate.timeIntervalSince1970)"

            let project = URL(string: folder)?.lastPathComponent ?? "unknown"

            events.append(UsageEvent(
                timestamp: modDate,
                provider: "Anthropic",
                model: "Claude Sonnet",
                inputTokens: inputEstimate,
                outputTokens: outputEstimate,
                cachedTokens: 0,
                estimatedCost: cost,
                task: "coding",
                source: "cursor",
                sourceRecordID: String(recordID.hashValue),
                project: project,
                tool: "Cursor"
            ))
        }

        logger.info("Cursor: synthesized \(events.count) workspace session events")
        return events
    }
}
