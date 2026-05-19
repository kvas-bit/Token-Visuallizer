import XCTest
@testable import TokenVisualizer

final class TokenDataPipelineTests: XCTestCase {
    func testBuildsTimelineBucketsForJSONImport() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = ISO8601DateFormatter().date(from: "2026-05-19T12:00:00Z")!
        let json = """
        [
          {
            "timestamp": "2026-05-19T09:00:00Z",
            "provider": "OpenAI",
            "model": "GPT-5.4",
            "input_tokens": 1000,
            "output_tokens": 2000,
            "cached_tokens": 500,
            "cost": 0.75,
            "task": "coding"
          },
          {
            "timestamp": "2026-05-18T10:00:00Z",
            "provider": "Anthropic",
            "model": "Sonnet 4.6",
            "input_tokens": 800,
            "output_tokens": 900,
            "cached_tokens": 200,
            "cost": 0.42,
            "task": "design"
          },
          {
            "timestamp": "2026-05-05T10:00:00Z",
            "provider": "Google",
            "model": "Gemini 3.1",
            "input_tokens": 700,
            "output_tokens": 600,
            "cached_tokens": 100,
            "cost": 0.31,
            "task": "research"
          }
        ]
        """

        let url = try writeTempFile(named: "usage.json", contents: json)
        let snapshots = try TokenDataPipeline.loadSnapshots(from: url, now: now, calendar: calendar)

        XCTAssertEqual(snapshots[.today]?.totalTokens, 3500)
        XCTAssertEqual(snapshots[.week]?.timeline.count, 7)
        XCTAssertEqual(snapshots[.month]?.timeline.count, 31)
        XCTAssertEqual(snapshots[.month]?.providerSummaries.count, 3)
    }

    func testBuildsTimelineBucketsForCSVImport() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = ISO8601DateFormatter().date(from: "2026-05-19T12:00:00Z")!
        let csv = """
        timestamp,provider,model,input_tokens,output_tokens,cached_tokens,cost,task
        2026-05-19T08:00:00Z,OpenAI,GPT-5.4,1200,1000,200,0.61,coding
        2026-05-19T10:00:00Z,OpenAI,GPT-5.4,800,700,100,0.39,coding
        2026-05-17T11:00:00Z,Cursor,Composer 2.5,500,400,100,0.22,orchestration
        """

        let url = try writeTempFile(named: "usage.csv", contents: csv)
        let snapshots = try TokenDataPipeline.loadSnapshots(from: url, now: now, calendar: calendar)
        let week = try XCTUnwrap(snapshots[.week])
        let openAI = ProviderFilter.openAI.apply(to: week)

        XCTAssertEqual(week.totalTokens, 5000)
        XCTAssertEqual(openAI.totalTokens, 4000)
        XCTAssertEqual(openAI.timeline.count, 7)
        XCTAssertEqual(openAI.timeline.reduce(0) { $0 + $1.totalTokens }, 4000)
    }

    private func writeTempFile(named name: String, contents: String) throws -> URL {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        let url = directory.appendingPathComponent(UUID().uuidString + "-" + name)
        try XCTUnwrap(contents.data(using: .utf8)).write(to: url)
        return url
    }
}
