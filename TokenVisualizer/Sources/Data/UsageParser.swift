import Foundation
import CryptoKit

/// Error details for a single row during parsing.
struct RowError: Identifiable, Sendable {
    let id: UUID = UUID()
    let row: Int
    let message: String
}

/// Result of parsing a data file containing events and potential errors.
struct ParseResult: Sendable {
    let events: [UsageEvent]
    let errors: [RowError]

    var isEmpty: Bool {
        events.isEmpty
    }

    var hasErrors: Bool {
        !errors.isEmpty
    }
}

/// JSON parser for token usage data.
struct JSONUsageParser {
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    /// Parse JSON data (array or single object) into usage events.
    func parse(data: Data, source: String) -> ParseResult {
        do {
            // Try to decode as array first
            if let jsonArray = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
                return parseArray(jsonArray, source: source)
            }
            // Fall back to single object
            else if let jsonObject = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                return parseArray([jsonObject], source: source)
            } else {
                return ParseResult(events: [], errors: [RowError(row: 0, message: "Invalid JSON structure")])
            }
        } catch {
            return ParseResult(events: [], errors: [RowError(row: 0, message: "JSON decode error: \(error.localizedDescription)")])
        }
    }

    private func parseArray(_ array: [[String: Any]], source: String) -> ParseResult {
        var events: [UsageEvent] = []
        var errors: [RowError] = []

        for (index, dict) in array.enumerated() {
            let rowNumber = index + 1
            do {
                // Extract required fields with type safety
                guard let timestamp = extractDate(dict["timestamp"]) else {
                    errors.append(RowError(row: rowNumber, message: "Missing or invalid timestamp"))
                    continue
                }

                guard let provider = dict["provider"] as? String, !provider.isEmpty else {
                    errors.append(RowError(row: rowNumber, message: "Missing provider"))
                    continue
                }

                guard let model = dict["model"] as? String, !model.isEmpty else {
                    errors.append(RowError(row: rowNumber, message: "Missing model"))
                    continue
                }

                guard let inputTokens = extractInt(dict["input_tokens"]) else {
                    errors.append(RowError(row: rowNumber, message: "Missing or invalid input_tokens"))
                    continue
                }

                guard let outputTokens = extractInt(dict["output_tokens"]) else {
                    errors.append(RowError(row: rowNumber, message: "Missing or invalid output_tokens"))
                    continue
                }

                let cachedTokens = extractInt(dict["cached_tokens"]) ?? 0
                let estimatedCost = extractDouble(dict["cost"]) ?? 0.0
                let task = dict["task"] as? String ?? "chat"
                let project = dict["project"] as? String
                let conversationID = dict["conversation_id"] as? String
                let tool = dict["tool"] as? String

                let sourceRecordID = generateSourceRecordID(
                    timestamp: timestamp,
                    provider: provider,
                    model: model,
                    inputTokens: inputTokens
                )

                let event = UsageEvent(
                    timestamp: timestamp,
                    provider: provider,
                    model: model,
                    inputTokens: inputTokens,
                    outputTokens: outputTokens,
                    cachedTokens: cachedTokens,
                    estimatedCost: estimatedCost,
                    task: task,
                    source: source,
                    sourceRecordID: sourceRecordID,
                    project: project,
                    conversationID: conversationID,
                    tool: tool
                )

                events.append(event)
            }
        }

        return ParseResult(events: events, errors: errors)
    }

    private func extractDate(_ value: Any?) -> Date? {
        if let dateString = value as? String {
            let formatter = ISO8601DateFormatter()
            return formatter.date(from: dateString)
        }
        if let timestamp = value as? TimeInterval {
            return Date(timeIntervalSince1970: timestamp)
        }
        return nil
    }

    private func extractInt(_ value: Any?) -> Int? {
        if let int = value as? Int {
            return int
        }
        if let double = value as? Double {
            return Int(double)
        }
        if let string = value as? String {
            return Int(string)
        }
        return nil
    }

    private func extractDouble(_ value: Any?) -> Double? {
        if let double = value as? Double {
            return double
        }
        if let int = value as? Int {
            return Double(int)
        }
        if let string = value as? String {
            return Double(string)
        }
        return nil
    }

    private func generateSourceRecordID(
        timestamp: Date,
        provider: String,
        model: String,
        inputTokens: Int
    ) -> String {
        let combined = "\(timestamp.timeIntervalSince1970)|\(provider)|\(model)|\(inputTokens)"
        let data = combined.data(using: .utf8) ?? Data()
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02hhx", $0) }.joined()
    }
}

/// Actor-based CSV parser for token usage data.
struct CSVUsageParser {
    /// Parse CSV data into usage events.
    func parse(data: Data, source: String) -> ParseResult {
        guard let content = String(data: data, encoding: .utf8) else {
            return ParseResult(events: [], errors: [RowError(row: 0, message: "Could not decode CSV as UTF-8")])
        }

        let lines = content.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        guard lines.count > 1 else {
            return ParseResult(events: [], errors: [RowError(row: 0, message: "CSV has no data rows")])
        }

        let headerLine = lines[0]
        let headers = parseCSVLine(headerLine)

        var events: [UsageEvent] = []
        var errors: [RowError] = []

        // Find column indices
        guard
            let timestampIdx = headers.firstIndex(of: "timestamp"),
            let providerIdx = headers.firstIndex(of: "provider"),
            let modelIdx = headers.firstIndex(of: "model"),
            let inputTokensIdx = headers.firstIndex(of: "input_tokens"),
            let outputTokensIdx = headers.firstIndex(of: "output_tokens")
        else {
            return ParseResult(
                events: [],
                errors: [RowError(row: 1, message: "CSV missing required headers: timestamp, provider, model, input_tokens, output_tokens")]
            )
        }

        let cachedTokensIdx = headers.firstIndex(of: "cached_tokens")
        let costIdx = headers.firstIndex(of: "cost")
        let taskIdx = headers.firstIndex(of: "task")

        for (lineIndex, line) in lines.dropFirst().enumerated() {
            let rowNumber = lineIndex + 2
            let columns = parseCSVLine(line)

            guard columns.count == headers.count else {
                errors.append(RowError(row: rowNumber, message: "Column count mismatch"))
                continue
            }

            do {
                guard let timestamp = parseDate(columns[timestampIdx]) else {
                    errors.append(RowError(row: rowNumber, message: "Invalid timestamp"))
                    continue
                }

                let provider = columns[providerIdx].trimmingCharacters(in: .whitespaces)
                guard !provider.isEmpty else {
                    errors.append(RowError(row: rowNumber, message: "Empty provider"))
                    continue
                }

                let model = columns[modelIdx].trimmingCharacters(in: .whitespaces)
                guard !model.isEmpty else {
                    errors.append(RowError(row: rowNumber, message: "Empty model"))
                    continue
                }

                guard let inputTokens = Int(columns[inputTokensIdx].trimmingCharacters(in: .whitespaces)) else {
                    errors.append(RowError(row: rowNumber, message: "Invalid input_tokens"))
                    continue
                }

                guard let outputTokens = Int(columns[outputTokensIdx].trimmingCharacters(in: .whitespaces)) else {
                    errors.append(RowError(row: rowNumber, message: "Invalid output_tokens"))
                    continue
                }

                let cachedTokens = cachedTokensIdx.map { Int(columns[$0].trimmingCharacters(in: .whitespaces)) ?? 0 } ?? 0
                let estimatedCost = costIdx.map { Double(columns[$0].trimmingCharacters(in: .whitespaces)) ?? 0.0 } ?? 0.0
                let task = taskIdx.map { columns[$0].trimmingCharacters(in: .whitespaces) } ?? "chat"

                let sourceRecordID = generateSourceRecordID(
                    timestamp: timestamp,
                    provider: provider,
                    model: model,
                    inputTokens: inputTokens
                )

                let event = UsageEvent(
                    timestamp: timestamp,
                    provider: provider,
                    model: model,
                    inputTokens: inputTokens,
                    outputTokens: outputTokens,
                    cachedTokens: cachedTokens,
                    estimatedCost: estimatedCost,
                    task: task,
                    source: source,
                    sourceRecordID: sourceRecordID
                )

                events.append(event)
            }
        }

        return ParseResult(events: events, errors: errors)
    }

    private func parseCSVLine(_ line: String) -> [String] {
        var columns: [String] = []
        var current = ""
        var inQuotes = false
        var i = line.startIndex

        while i < line.endIndex {
            let char = line[i]

            if char == "\"" {
                inQuotes.toggle()
                i = line.index(after: i)
            } else if char == "," && !inQuotes {
                columns.append(current)
                current = ""
                i = line.index(after: i)
            } else {
                current.append(char)
                i = line.index(after: i)
            }
        }

        columns.append(current)
        return columns
    }

    private func parseDate(_ dateString: String) -> Date? {
        let trimmed = dateString.trimmingCharacters(in: .whitespaces)

        // Try ISO8601
        let iso8601Formatter = ISO8601DateFormatter()
        if let date = iso8601Formatter.date(from: trimmed) {
            return date
        }

        // Try common formats
        let formatters: [DateFormatter] = [
            {
                let f = DateFormatter()
                f.dateFormat = "yyyy-MM-dd HH:mm:ss"
                return f
            }(),
            {
                let f = DateFormatter()
                f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
                return f
            }(),
            {
                let f = DateFormatter()
                f.dateFormat = "yyyy-MM-dd"
                return f
            }()
        ]

        for formatter in formatters {
            if let date = formatter.date(from: trimmed) {
                return date
            }
        }

        return nil
    }

    private func generateSourceRecordID(
        timestamp: Date,
        provider: String,
        model: String,
        inputTokens: Int
    ) -> String {
        let combined = "\(timestamp.timeIntervalSince1970)|\(provider)|\(model)|\(inputTokens)"
        let data = combined.data(using: .utf8) ?? Data()
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02hhx", $0) }.joined()
    }
}
