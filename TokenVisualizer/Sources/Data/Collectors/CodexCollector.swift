import Foundation
import os.log

private let logger = Logger(subsystem: "com.tokenvisualizer", category: "CodexCollector")

struct CodexCollector {
    static let sessionsDir = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".codex/sessions")

    func collect() -> [UsageEvent] {
        guard FileManager.default.fileExists(atPath: Self.sessionsDir.path) else {
            logger.warning("Codex: sessions dir not found at \(Self.sessionsDir.path)")
            return []
        }

        var sessionMeta: [String: [String: Any]] = [:]
        var tokenEvents: [UsageEvent] = []

        let enumerator = FileManager.default.enumerator(
            at: Self.sessionsDir,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: []
        )

        while let url = enumerator?.nextObject() as? URL {
            guard url.pathExtension == "jsonl" else { continue }
            let (meta, events) = parseSessionJSONL(at: url)
            if let m = meta { sessionMeta[m["id"] as? String ?? ""] = m }
            tokenEvents += events
        }

        logger.info("Codex: collected \(tokenEvents.count) events")
        return tokenEvents
    }

    private func parseSessionJSONL(at url: URL) -> (meta: [String: Any]?, events: [UsageEvent]) {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else { return (nil, []) }

        var meta: [String: Any]?
        var modelProvider = "openai"
        var model = "GPT-4o"
        var sessionTimestamp: Date?
        var cwd = ""
        var events: [UsageEvent] = []

        // Track cumulative vs per-message usage
        var lastTotalInput = 0
        var lastTotalOutput = 0
        var lastTotalCached = 0

        for line in content.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, trimmed.hasPrefix("{") else { continue }
            guard let data = trimmed.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else { continue }

            let type_ = obj["type"] as? String ?? ""

            if type_ == "session_meta", let payload = obj["payload"] as? [String: Any] {
                meta = payload
                modelProvider = (payload["model_provider"] as? String) ?? "openai"
                cwd = (payload["cwd"] as? String) ?? ""
                if let tsStr = payload["timestamp"] as? String {
                    sessionTimestamp = parseISO8601(tsStr)
                }
                // Infer model name based on provider
                model = inferModel(provider: modelProvider)
            }

            if type_ == "event_msg",
               let payload = obj["payload"] as? [String: Any],
               payload["type"] as? String == "token_count",
               let info = payload["info"] as? [String: Any],
               let totalUsage = info["total_token_usage"] as? [String: Any] {

                let tsStr = obj["timestamp"] as? String ?? ""
                let timestamp = parseISO8601(tsStr) ?? sessionTimestamp ?? Date()

                let totalInput = (totalUsage["input_tokens"] as? Int) ?? 0
                let totalOutput = (totalUsage["output_tokens"] as? Int) ?? 0
                let totalCached = (totalUsage["cached_input_tokens"] as? Int) ?? 0

                // Compute deltas (Codex reports cumulative totals per session)
                let deltaInput = max(0, totalInput - lastTotalInput)
                let deltaOutput = max(0, totalOutput - lastTotalOutput)
                let deltaCached = max(0, totalCached - lastTotalCached)

                if deltaInput + deltaOutput > 0 {
                    let cost = estimatedCost(provider: modelProvider, input: deltaInput, cached: deltaCached, output: deltaOutput)
                    let task = inferTask(from: cwd)
                    let recordID = sourceRecordID(url: url.path, timestamp: tsStr, input: totalInput, output: totalOutput)

                    events.append(UsageEvent(
                        timestamp: timestamp,
                        provider: providerName(modelProvider),
                        model: model,
                        inputTokens: deltaInput,
                        outputTokens: deltaOutput,
                        cachedTokens: deltaCached,
                        estimatedCost: cost,
                        task: task,
                        source: "codex",
                        sourceRecordID: recordID,
                        tool: "Codex"
                    ))
                }

                lastTotalInput = totalInput
                lastTotalOutput = totalOutput
                lastTotalCached = totalCached
            }
        }

        return (meta, events)
    }

    private func inferModel(provider: String) -> String {
        switch provider.lowercased() {
        case "openai": return "GPT-5.3 Codex"
        case "anthropic": return "Claude Sonnet 4.6"
        case "google": return "Gemini 3.1 Pro"
        default: return provider
        }
    }

    private func providerName(_ raw: String) -> String {
        switch raw.lowercased() {
        case "openai": return "OpenAI"
        case "anthropic": return "Anthropic"
        case "google": return "Google"
        default: return raw.capitalized
        }
    }

    private func estimatedCost(provider: String, input: Int, cached: Int, output: Int) -> Double {
        // Pricing per 1M tokens as of May 2026 (verified from platform.openai.com/docs/pricing)
        let (inputRate, cacheReadRate, outputRate): (Double, Double, Double)
        switch provider.lowercased() {
        case "openai":
            // GPT-5.3 Codex: $1.75/MTok input, $0.175/MTok cache read, $14.00/MTok output
            (inputRate, cacheReadRate, outputRate) = (1.75, 0.175, 14.0)
        case "anthropic":
            // Claude Sonnet 4.6: $3.00/MTok input, $0.30/MTok cache read, $15.00/MTok output
            (inputRate, cacheReadRate, outputRate) = (3.0, 0.30, 15.0)
        case "google":
            // Gemini 3.1 Pro: $0.70/MTok input, output FREE (standard tier)
            (inputRate, cacheReadRate, outputRate) = (0.70, 0.0, 0.0)
        default:
            (inputRate, cacheReadRate, outputRate) = (1.0, 0.1, 5.0)
        }
        return (Double(input) * inputRate + Double(cached) * cacheReadRate + Double(output) * outputRate) / 1_000_000
    }

    private func inferTask(from cwd: String) -> String {
        let lower = cwd.lowercased()
        if lower.contains("test") || lower.contains("debug") { return "debugging" }
        if lower.contains("design") || lower.contains("ui") { return "design" }
        return "coding"
    }

    private func sourceRecordID(url: String, timestamp: String, input: Int, output: Int) -> String {
        let raw = "\(url):\(timestamp):\(input):\(output)"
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
