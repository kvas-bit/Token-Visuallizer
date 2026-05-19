import XCTest
@testable import TokenVisualizer

final class UsageParserTests: XCTestCase {

    // MARK: - JSONUsageParser

    func testParseValidJSONArray() throws {
        let json = """
        [
          {"timestamp":"2026-05-19T09:15:00Z","provider":"OpenAI","model":"GPT-5.4",
           "input_tokens":48000,"output_tokens":62000,"cached_tokens":9000,"cost":2.91,"task":"coding"},
          {"timestamp":"2026-05-19T11:45:00Z","provider":"Anthropic","model":"Sonnet 4.6",
           "input_tokens":32000,"output_tokens":28000,"cached_tokens":12000,"cost":1.94,"task":"design"}
        ]
        """.data(using: .utf8)!

        let result = JSONUsageParser().parse(data: json, source: "test.json")

        XCTAssertEqual(result.events.count, 2)
        XCTAssertTrue(result.errors.isEmpty)

        let first = result.events[0]
        XCTAssertEqual(first.provider, "OpenAI")
        XCTAssertEqual(first.model, "GPT-5.4")
        XCTAssertEqual(first.inputTokens, 48000)
        XCTAssertEqual(first.outputTokens, 62000)
        XCTAssertEqual(first.cachedTokens, 9000)
        XCTAssertEqual(first.estimatedCost, 2.91, accuracy: 0.001)
        XCTAssertEqual(first.task, "coding")
        XCTAssertEqual(first.source, "test.json")
    }

    func testParseHandlesMissingOptionalCost() {
        let json = """
        [{"timestamp":"2026-05-19T09:15:00Z","provider":"OpenAI","model":"GPT-5.4",
          "input_tokens":1000,"output_tokens":500,"task":"coding"}]
        """.data(using: .utf8)!

        let result = JSONUsageParser().parse(data: json, source: "test.json")
        // Missing "cost" should not crash — event is created with cost=0
        XCTAssertEqual(result.events.count, 1)
        XCTAssertEqual(result.events[0].estimatedCost, 0.0, accuracy: 0.001)
    }

    func testParseISO8601Timestamp() {
        let json = """
        [{"timestamp":"2026-05-19T09:15:00Z","provider":"OpenAI","model":"GPT-5",
          "input_tokens":100,"output_tokens":50,"cost":0.5,"task":"coding"}]
        """.data(using: .utf8)!

        let result = JSONUsageParser().parse(data: json, source: "test.json")

        XCTAssertEqual(result.events.count, 1)
        let ts = result.events[0].timestamp
        let calendar = Calendar.current
        var components = calendar.dateComponents(in: TimeZone(identifier: "UTC")!, from: ts)
        XCTAssertEqual(components.year, 2026)
        XCTAssertEqual(components.month, 5)
        XCTAssertEqual(components.day, 19)
        XCTAssertEqual(components.hour, 9)
    }

    func testParseDuplicateDetectionProducesSameSourceRecordID() {
        let json = """
        [{"timestamp":"2026-05-19T09:15:00Z","provider":"OpenAI","model":"GPT-5",
          "input_tokens":1000,"output_tokens":500,"cost":0.5,"task":"coding"}]
        """.data(using: .utf8)!

        let r1 = JSONUsageParser().parse(data: json, source: "file.json")
        let r2 = JSONUsageParser().parse(data: json, source: "file.json")

        XCTAssertEqual(r1.events.first?.sourceRecordID, r2.events.first?.sourceRecordID)
    }

    func testParseMissingRequiredFieldProducesRowError() {
        // Missing "provider"
        let json = """
        [{"timestamp":"2026-05-19T09:15:00Z","model":"GPT-5",
          "input_tokens":100,"output_tokens":50,"cost":0.5,"task":"coding"}]
        """.data(using: .utf8)!

        let result = JSONUsageParser().parse(data: json, source: "test.json")
        XCTAssertFalse(result.errors.isEmpty, "Expected a row error for missing provider")
    }

    func testParseEmptyArrayProducesNoEvents() {
        let json = "[]".data(using: .utf8)!
        let result = JSONUsageParser().parse(data: json, source: "empty.json")
        XCTAssertTrue(result.events.isEmpty)
        XCTAssertTrue(result.errors.isEmpty)
    }

    func testParseInvalidJSONProducesError() {
        let json = "not valid json".data(using: .utf8)!
        let result = JSONUsageParser().parse(data: json, source: "bad.json")
        // Should return empty events with an error, not crash
        XCTAssertTrue(result.events.isEmpty)
        XCTAssertFalse(result.errors.isEmpty)
    }

    // MARK: - CSVUsageParser

    func testParseValidCSV() {
        let csv = """
        timestamp,provider,model,input_tokens,output_tokens,cached_tokens,cost,task
        2026-05-19T09:15:00Z,OpenAI,GPT-5.4,48000,62000,9000,2.91,coding
        2026-05-19T11:45:00Z,Anthropic,Sonnet 4.6,32000,28000,12000,1.94,design
        """.data(using: .utf8)!

        let result = CSVUsageParser().parse(data: csv, source: "test.csv")

        XCTAssertEqual(result.events.count, 2)
        XCTAssertTrue(result.errors.isEmpty)
        XCTAssertEqual(result.events[0].provider, "OpenAI")
        XCTAssertEqual(result.events[1].provider, "Anthropic")
    }

    func testParseCSVSkipsEmptyRows() {
        let csv = """
        timestamp,provider,model,input_tokens,output_tokens,cached_tokens,cost,task
        2026-05-19T09:15:00Z,OpenAI,GPT-5.4,1000,500,0,0.5,coding

        """.data(using: .utf8)!

        let result = CSVUsageParser().parse(data: csv, source: "test.csv")
        XCTAssertEqual(result.events.count, 1)
    }

    func testParseCSVInvalidNumberProducesRowError() {
        let csv = """
        timestamp,provider,model,input_tokens,output_tokens,cached_tokens,cost,task
        2026-05-19T09:15:00Z,OpenAI,GPT-5.4,NOT_A_NUMBER,500,0,0.5,coding
        """.data(using: .utf8)!

        let result = CSVUsageParser().parse(data: csv, source: "test.csv")
        XCTAssertFalse(result.errors.isEmpty, "Expected row error for invalid token count")
    }

    func testParseCSVMissingTimestampProducesRowError() {
        let csv = """
        timestamp,provider,model,input_tokens,output_tokens,cached_tokens,cost,task
        ,OpenAI,GPT-5.4,1000,500,0,0.5,coding
        """.data(using: .utf8)!

        let result = CSVUsageParser().parse(data: csv, source: "test.csv")
        XCTAssertFalse(result.errors.isEmpty, "Expected row error for missing timestamp")
    }
}
