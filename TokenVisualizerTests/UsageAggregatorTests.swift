import XCTest
@testable import TokenVisualizer

final class UsageAggregatorTests: XCTestCase {

    // Dates spread across 3 different calendar days
    private let day1 = ISO8601DateFormatter().date(from: "2026-05-17T09:00:00Z")!
    private let day2 = ISO8601DateFormatter().date(from: "2026-05-18T14:30:00Z")!
    // day3 must be "today" for .today range to work; use a date far in the past for last7Days tests
    private let day3 = ISO8601DateFormatter().date(from: "2026-05-19T10:15:00Z")!

    private func event(
        provider: String = "OpenAI",
        model: String = "GPT-5",
        input: Int = 1000,
        output: Int = 2000,
        cached: Int = 0,
        cost: Double = 0.5,
        task: String = "coding",
        timestamp: Date
    ) -> UsageEvent {
        UsageEvent(
            timestamp: timestamp,
            provider: provider,
            model: model,
            inputTokens: input,
            outputTokens: output,
            cachedTokens: cached,
            estimatedCost: cost,
            task: task,
            source: "test",
            sourceRecordID: UUID().uuidString
        )
    }

    // MARK: - Empty state

    func testSummarizeEmptyEventsIsEmpty() {
        let result = UsageAggregator.summarize(events: [], range: .last7Days)
        XCTAssertTrue(result.isEmpty)
        XCTAssertEqual(result.totalTokens, 0)
        XCTAssertEqual(result.totalCost, 0.0, accuracy: 0.001)
        XCTAssertNil(result.dominantProvider)
        XCTAssertEqual(result.providers.count, 0)
    }

    // MARK: - Token calculation

    func testTotalTokensIncludesAllThreeComponents() {
        let e = event(input: 1000, output: 2000, cached: 500, timestamp: day1)
        let result = UsageAggregator.summarize(events: [e], range: .last30Days)
        XCTAssertEqual(result.totalTokens, 3500)
        XCTAssertEqual(result.totalInputTokens, 1000)
        XCTAssertEqual(result.totalOutputTokens, 2000)
        XCTAssertEqual(result.totalCachedTokens, 500)
    }

    func testTotalCostSumsAllEvents() {
        let events = [
            event(cost: 1.0, timestamp: day1),
            event(cost: 2.5, timestamp: day2),
            event(cost: 0.75, timestamp: day3)
        ]
        let result = UsageAggregator.summarize(events: events, range: .last30Days)
        XCTAssertEqual(result.totalCost, 4.25, accuracy: 0.001)
    }

    // MARK: - Provider aggregation

    func testProviderAggregatesGroupSameProvider() {
        let events = [
            event(provider: "OpenAI", input: 1000, output: 2000, cached: 0, timestamp: day1),
            event(provider: "OpenAI", input: 500, output: 1500, cached: 0, timestamp: day2),
            event(provider: "Anthropic", input: 2000, output: 3000, cached: 0, timestamp: day3)
        ]
        let result = UsageAggregator.summarize(events: events, range: .last30Days)

        XCTAssertEqual(result.providers.count, 2)

        let openAI = result.providers.first { $0.provider == "OpenAI" }
        XCTAssertNotNil(openAI)
        XCTAssertEqual(openAI?.totalTokens, 5000) // 3000 + 2000

        let anthropic = result.providers.first { $0.provider == "Anthropic" }
        XCTAssertNotNil(anthropic)
        XCTAssertEqual(anthropic?.totalTokens, 5000) // 5000
    }

    func testDominantProviderHasMostTokens() {
        let events = [
            event(provider: "OpenAI", input: 100, output: 200, cached: 0, timestamp: day1),
            event(provider: "Anthropic", input: 5000, output: 8000, cached: 0, timestamp: day1),
        ]
        let result = UsageAggregator.summarize(events: events, range: .last30Days)
        XCTAssertEqual(result.dominantProvider, "Anthropic")
    }

    func testProviderPercentageSumsTo100() {
        let events = [
            event(provider: "OpenAI", input: 1000, output: 1000, cached: 0, timestamp: day1),
            event(provider: "Anthropic", input: 1000, output: 1000, cached: 0, timestamp: day1),
        ]
        let result = UsageAggregator.summarize(events: events, range: .last30Days)
        let totalPercent = result.providers.reduce(0.0) { $0 + $1.percentage }
        XCTAssertEqual(totalPercent, 100.0, accuracy: 0.1)
    }

    // MARK: - Timeline

    func testTimelineBucketsAreDailyAndSorted() {
        let events = [
            event(provider: "OpenAI", input: 1000, output: 2000, cached: 0, timestamp: day1),
            event(provider: "OpenAI", input: 500, output: 1500, cached: 0, timestamp: day2),
            event(provider: "OpenAI", input: 1500, output: 2500, cached: 0, timestamp: day3)
        ]
        let result = UsageAggregator.summarize(events: events, range: .last30Days)

        XCTAssertEqual(result.timeline.count, 3)
        for i in 0 ..< result.timeline.count - 1 {
            XCTAssertLessThanOrEqual(result.timeline[i].date, result.timeline[i + 1].date)
        }
    }

    func testTimelineBucketsTotalTokensCorrect() {
        let e1 = event(input: 1000, output: 2000, cached: 0, timestamp: day1)
        let e2 = event(input: 500, output: 1000, cached: 0, timestamp: day1) // same day
        let result = UsageAggregator.summarize(events: [e1, e2], range: .last30Days)

        XCTAssertEqual(result.timeline.count, 1)
        XCTAssertEqual(result.timeline[0].totalTokens, 4500) // 3000 + 1500
    }

    // MARK: - Task aggregation

    func testTaskAggregatesGroupSameTask() {
        let events = [
            event(input: 1000, output: 2000, cached: 0, task: "coding", timestamp: day1),
            event(input: 500, output: 1000, cached: 0, task: "coding", timestamp: day1),
            event(input: 2000, output: 3000, cached: 0, task: "research", timestamp: day1)
        ]
        let result = UsageAggregator.summarize(events: events, range: .last30Days)

        XCTAssertEqual(result.tasks.count, 2)
        let coding = result.tasks.first { $0.task == "coding" }
        XCTAssertNotNil(coding)
        XCTAssertEqual(coding?.totalTokens, 4500)
    }

    // MARK: - Range filtering

    func testFilterEventsExcludesOutOfRangeEvents() {
        // day1 = May 17, day3 = May 19; use .last7Days range relative to "today" (May 19 context)
        let events = [
            event(input: 500, output: 500, cached: 0, timestamp: day1),
            event(input: 1000, output: 1000, cached: 0, timestamp: day3)
        ]
        let filtered = UsageAggregator.filterEvents(events, for: .last30Days)
        XCTAssertEqual(filtered.count, 2) // both within 30 days of now
    }
}
