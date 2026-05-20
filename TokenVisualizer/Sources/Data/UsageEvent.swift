import Foundation

/// A single AI token usage record with metadata for aggregation and filtering.
struct UsageEvent: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    let timestamp: Date
    let provider: String
    let model: String
    let inputTokens: Int
    let outputTokens: Int
    let cachedTokens: Int
    let estimatedCost: Double
    let task: String
    let source: String
    let sourceRecordID: String
    let importedAt: Date

    let project: String?
    let conversationID: String?
    let tool: String?

    /// Computed total tokens (input + output + cached).
    var totalTokens: Int {
        inputTokens + outputTokens + cachedTokens
    }

    /// CodingKeys for mapping snake_case JSON to camelCase properties.
    enum CodingKeys: String, CodingKey {
        case id
        case timestamp
        case provider
        case model
        case inputTokens = "input_tokens"
        case outputTokens = "output_tokens"
        case cachedTokens = "cached_tokens"
        case estimatedCost
        case task
        case source
        case sourceRecordID
        case importedAt
        case project
        case conversationID
        case tool
    }

    init(
        id: UUID = UUID(),
        timestamp: Date,
        provider: String,
        model: String,
        inputTokens: Int,
        outputTokens: Int,
        cachedTokens: Int = 0,
        estimatedCost: Double,
        task: String,
        source: String,
        sourceRecordID: String,
        importedAt: Date = Date.now,
        project: String? = nil,
        conversationID: String? = nil,
        tool: String? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.provider = provider
        self.model = model
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
        self.cachedTokens = cachedTokens
        self.estimatedCost = estimatedCost
        self.task = task
        self.source = source
        self.sourceRecordID = sourceRecordID
        self.importedAt = importedAt
        self.project = project
        self.conversationID = conversationID
        self.tool = tool
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: UsageEvent, rhs: UsageEvent) -> Bool {
        lhs.id == rhs.id
    }
}

/// Date range filter for usage aggregation.
enum TimeRange: Sendable, Hashable {
    case today
    case yesterday
    case last7Days
    case weekToDate
    case monthToDate
    case last30Days
    case allTime
    case custom(Date, Date)

    /// Returns (startDate, endDate) for this range relative to today.
    func dateRange() -> (start: Date, end: Date) {
        let calendar = Calendar.current
        let now = Date.now
        let endOfToday = calendar.endOfDay(for: now)

        switch self {
        case .today:
            let startOfToday = calendar.startOfDay(for: now)
            return (startOfToday, endOfToday)

        case .yesterday:
            let yesterday = calendar.date(byAdding: .day, value: -1, to: now)!
            let startOfYesterday = calendar.startOfDay(for: yesterday)
            let endOfYesterday = calendar.endOfDay(for: yesterday)
            return (startOfYesterday, endOfYesterday)

        case .last7Days:
            let sevenDaysAgo = calendar.date(byAdding: .day, value: -7, to: now)!
            let startOfSevenDaysAgo = calendar.startOfDay(for: sevenDaysAgo)
            return (startOfSevenDaysAgo, endOfToday)

        case .weekToDate:
            let startOfWeek = calendar.dateComponents([.weekOfYear, .yearForWeekOfYear], from: now)
            let start = calendar.date(from: startOfWeek)!
            return (start, endOfToday)

        case .monthToDate:
            let startOfMonth = calendar.dateComponents([.year, .month], from: now)
            let start = calendar.date(from: startOfMonth)!
            return (start, endOfToday)

        case .last30Days:
            let thirtyDaysAgo = calendar.date(byAdding: .day, value: -30, to: now)!
            let startOfThirtyDaysAgo = calendar.startOfDay(for: thirtyDaysAgo)
            return (startOfThirtyDaysAgo, endOfToday)

        case .allTime:
            // Return a date range that includes all historical data
            let farPast = Date(timeIntervalSince1970: 0) // Epoch
            return (farPast, endOfToday)

        case .custom(let start, let end):
            return (start, end)
        }
    }
}

extension Calendar {
    func endOfDay(for date: Date) -> Date {
        var components = DateComponents()
        components.day = 1
        components.second = -1
        return self.date(byAdding: components, to: self.startOfDay(for: date)) ?? date
    }
}
