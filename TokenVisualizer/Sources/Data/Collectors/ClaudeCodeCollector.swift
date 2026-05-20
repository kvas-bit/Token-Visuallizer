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

            // Read cache tokens from the new nested cache_creation structure
            // Format: { "ephemeral_5m_input_tokens": N, "ephemeral_1h_input_tokens": M }
            let cacheRead = (usage["cache_read_input_tokens"] as? Int) ?? 0
            var cacheCreate5m = 0
            var cacheCreate1h = 0
            if let cacheCreation = usage["cache_creation"] as? [String: Any] {
                cacheCreate5m = (cacheCreation["ephemeral_5m_input_tokens"] as? Int) ?? 0
                cacheCreate1h = (cacheCreation["ephemeral_1h_input_tokens"] as? Int) ?? 0
            }
            let cachedTokens = cacheRead + cacheCreate5m + cacheCreate1h

            guard inputTokens + outputTokens > 0 else { continue }

            let cost = estimatedCost(
                model: model,
                input: inputTokens,
                cacheRead: cacheRead,
                cacheCreate5m: cacheCreate5m,
                cacheCreate1h: cacheCreate1h,
                output: outputTokens
            )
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
        if raw.contains("opus-4-7") { return "Claude Opus 4.7" }
        if raw.contains("opus-4-6") { return "Claude Opus 4.6" }
        if raw.contains("opus-4-5") { return "Claude Opus 4.5" }
        if raw.contains("opus") { return "Claude Opus" }
        if raw.contains("sonnet-4-6") { return "Claude Sonnet 4.6" }
        if raw.contains("sonnet-4-5") { return "Claude Sonnet 4.5" }
        if raw.contains("sonnet") { return "Claude Sonnet" }
        if raw.contains("haiku-4-5") { return "Claude Haiku 4.5" }
        if raw.contains("haiku") { return "Claude Haiku" }
        return raw
    }

    private func estimatedCost(
        model: String,
        input: Int,
        cacheRead: Int,
        cacheCreate5m: Int,
        cacheCreate1h: Int,
        output: Int
    ) -> Double {
        // Pricing per 1M tokens as of May 2026 (platform.claude.com)
        // Claude Opus 4.7 / 4.6 / 4.5: $5/MTok input, $0.50/MTok cache read,
        //   $6.25/MTok cache write (1h), $25/MTok output
        // Claude Sonnet 4.6 / 4.5: $3/MTok input, $0.30/MTok cache read,
        //   $3.75/MTok cache write (5m), $15/MTok output
        // Claude Haiku 4.5: $1/MTok input, $0.10/MTok cache read,
        //   $1.25/MTok cache write (5m), $5/MTok output
        let (inputRate, cacheReadRate, cacheWrite5mRate, outputRate): (Double, Double, Double, Double)
        if model.contains("opus") {
            (inputRate, cacheReadRate, cacheWrite5mRate, outputRate) = (5.0, 0.50, 6.25, 25.0)
        } else if model.contains("sonnet") {
            (inputRate, cacheReadRate, cacheWrite5mRate, outputRate) = (3.0, 0.30, 3.75, 15.0)
        } else {
            // Haiku
            (inputRate, cacheReadRate, cacheWrite5mRate, outputRate) = (1.0, 0.10, 1.25, 5.0)
        }
        return (Double(input) * inputRate
                + Double(cacheRead) * cacheReadRate
                + Double(cacheCreate5m) * cacheWrite5mRate
                + Double(cacheCreate1h) * (cacheWrite5mRate * 2) // 1h cache = 2x 5m rate
                + Double(output) * outputRate) / 1_000_000
    }

    private func inferTask(from obj: [String: Any]) -> String {
        if let cwd = obj["cwd"] as? String {
            let lower = cwd.lowercased()
            if lower.contains("test") || lower.contains("debug") { return "debugging" }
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