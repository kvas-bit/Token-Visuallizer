import Foundation
import os.log

private let logger = Logger(subsystem: "com.tokenvisualizer", category: "ClaudeCodeCollector")

struct ClaudeCodeCollector {
    static let baseDir = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".claude")

    func collect() -> [UsageEvent] {
        let projectsDir = Self.baseDir.appendingPathComponent("projects")
        guard FileManager.default.fileExists(atPath: projectsDir.path) else {
            logger.warning("ClaudeCode: projects dir not found at \(projectsDir.path)")
            return []
        }

        var events: [UsageEvent] = []
        let enumerator = FileManager.default.enumerator(
            at: projectsDir,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )

        while let url = enumerator?.nextObject() as? URL {
            guard url.pathExtension == "jsonl" else { continue }
            events += parseJSONL(at: url)
        }

        logger.info("ClaudeCode: collected \(events.count) events from \(projectsDir.path)")
        return events
    }

    private func parseJSONL(at url: URL) -> [UsageEvent] {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        let sessionID = url.deletingPathExtension().lastPathComponent
        var events: [UsageEvent] = []

        for line in content.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, trimmed.hasPrefix("{") else { continue }
            guard let data = trimmed.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else { continue }

            // Only process assistant messages with usage
            guard let message = obj["message"] as? [String: Any],
                  message["role"] as? String == "assistant",
                  let usage = message["usage"] as? [String: Any]
            else { continue }

            let model = (message["model"] as? String) ?? "claude-unknown"
            let timestampStr = obj["timestamp"] as? String ?? ""
            let timestamp = parseISO8601(timestampStr) ?? Date()

            let inputTokens = (usage["input_tokens"] as? Int) ?? 0
            let outputTokens = (usage["output_tokens"] as? Int) ?? 0
            let cacheRead = (usage["cache_read_input_tokens"] as? Int) ?? 0
            let cacheCreate = (usage["cache_creation_input_tokens"] as? Int) ?? 0
            let cachedTokens = cacheRead + cacheCreate

            guard inputTokens + outputTokens > 0 else { continue }

            let cost = estimatedCost(model: model, input: inputTokens + cacheCreate, cacheRead: cacheRead, output: outputTokens)
            let task = inferTask(from: obj)
            let recordID = sourceRecordID(sessionID: sessionID, timestamp: timestampStr, input: inputTokens, output: outputTokens)

            events.append(UsageEvent(
                timestamp: timestamp,
                provider: "Anthropic",
                model: canonicalModel(model),
                inputTokens: inputTokens,
                outputTokens: outputTokens,
                cachedTokens: cachedTokens,
                estimatedCost: cost,
                task: task,
                source: "claude-code",
                sourceRecordID: recordID,
                tool: "Claude Code"
            ))
        }

        return events
    }

    private func canonicalModel(_ raw: String) -> String {
        if raw.contains("opus") { return "Claude Opus" }
        if raw.contains("sonnet") { return "Claude Sonnet" }
        if raw.contains("haiku") { return "Claude Haiku" }
        return raw
    }

    private func estimatedCost(model: String, input: Int, cacheRead: Int, output: Int) -> Double {
        // Approximate pricing per 1M tokens (as of 2026)
        let (inputRate, cacheReadRate, outputRate): (Double, Double, Double)
        if model.contains("opus") {
            (inputRate, cacheReadRate, outputRate) = (15.0, 1.5, 75.0)
        } else if model.contains("sonnet") {
            (inputRate, cacheReadRate, outputRate) = (3.0, 0.3, 15.0)
        } else {
            (inputRate, cacheReadRate, outputRate) = (0.8, 0.08, 4.0)
        }
        return (Double(input) * inputRate + Double(cacheRead) * cacheReadRate + Double(output) * outputRate) / 1_000_000
    }

    private func inferTask(from obj: [String: Any]) -> String {
        // Try to infer task from git branch or cwd in the session
        if let cwd = obj["cwd"] as? String {
            let lower = cwd.lowercased()
            if lower.contains("test") { return "debugging" }
            if lower.contains("design") { return "design" }
        }
        return "coding"
    }

    private func sourceRecordID(sessionID: String, timestamp: String, input: Int, output: Int) -> String {
        let raw = "\(sessionID):\(timestamp):\(input):\(output)"
        return String(raw.hashValue)
    }

    private func parseISO8601(_ str: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = formatter.date(from: str) { return d }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: str)
    }
}
