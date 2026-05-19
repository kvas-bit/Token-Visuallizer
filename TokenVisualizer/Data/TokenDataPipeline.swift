import Foundation

struct ProviderSummary: Identifiable {
    let provider: Provider
    let tokens: Int
    let cost: Double
    let cachedTokens: Int
    let models: Int

    var id: Provider { provider }
}

struct RangeSummary: Identifiable {
    let range: TimeRange
    let tokens: Int
    let cost: Double

    var id: TimeRange { range }
}

struct TimelineProviderUsage: Identifiable {
    let provider: Provider
    let tokens: Int
    let cost: Double
    let cachedTokens: Int

    var id: Provider { provider }
}

struct TimelinePoint: Identifiable {
    let bucketStart: Date
    let bucketLabel: String
    let totalTokens: Int
    let totalCost: Double
    let cachedTokens: Int
    let providerUsages: [TimelineProviderUsage]

    var id: Date { bucketStart }

    func filtered(to provider: Provider) -> TimelinePoint {
        let filtered = providerUsages.filter { $0.provider == provider }
        return TimelinePoint(
            bucketStart: bucketStart,
            bucketLabel: bucketLabel,
            totalTokens: filtered.reduce(0) { $0 + $1.tokens },
            totalCost: filtered.reduce(0.0) { $0 + $1.cost },
            cachedTokens: filtered.reduce(0) { $0 + $1.cachedTokens },
            providerUsages: filtered
        )
    }
}

enum TimeRange: String, CaseIterable, Identifiable {
    case today = "Today"
    case week = "Week"
    case month = "Month"

    var id: String { rawValue }
}

struct TokenSnapshot {
    struct ModelUsage: Identifiable {
        let id = UUID()
        let name: String
        let provider: Provider
        let shape: TokenShape
        let totalTokens: Int
        let inputTokens: Int
        let outputTokens: Int
        let cachedTokens: Int
        let cost: Double
        let dominantTask: TaskKind
    }

    struct TaskUsage: Identifiable {
        let id = UUID()
        let kind: TaskKind
        let share: Double
    }

    let date: Date
    let totalTokens: Int
    let cachedTokens: Int
    let totalCost: Double
    let models: [ModelUsage]
    let tasks: [TaskUsage]
    let timeline: [TimelinePoint]

    var intensity: Double {
        min(max(totalCost / 25.0, 0.0), 1.0)
    }

    var dominantTask: TaskKind {
        tasks.max { lhs, rhs in
            lhs.share < rhs.share
        }?.kind ?? .coding
    }

    var providerSummaries: [ProviderSummary] {
        let grouped = Dictionary(grouping: models, by: \.provider)
        return Provider.allCases.compactMap { provider in
            guard let models = grouped[provider] else { return nil }
            return ProviderSummary(
                provider: provider,
                tokens: models.reduce(0) { $0 + $1.totalTokens },
                cost: models.reduce(0.0) { $0 + $1.cost },
                cachedTokens: models.reduce(0) { $0 + $1.cachedTokens },
                models: models.count
            )
        }
        .sorted { $0.tokens > $1.tokens }
    }

    func filtered(to provider: Provider) -> TokenSnapshot {
        let filteredModels = models.filter { $0.provider == provider }
        let totalTokens = filteredModels.reduce(0) { $0 + $1.totalTokens }
        let cachedTokens = filteredModels.reduce(0) { $0 + $1.cachedTokens }
        let totalCost = filteredModels.reduce(0.0) { $0 + $1.cost }
        return TokenSnapshot(
            date: date,
            totalTokens: totalTokens,
            cachedTokens: cachedTokens,
            totalCost: totalCost,
            models: filteredModels,
            tasks: tasks,
            timeline: timeline.map { $0.filtered(to: provider) }
        )
    }

    static let sample = TokenSnapshot(
        date: .now,
        totalTokens: 842_300,
        cachedTokens: 226_000,
        totalCost: 18.42,
        models: [
            .init(name: "GPT-5.4", provider: .openAI, shape: .pillar, totalTokens: 312_000, inputTokens: 112_000, outputTokens: 164_000, cachedTokens: 36_000, cost: 7.86, dominantTask: .coding),
            .init(name: "Sonnet 4.6", provider: .anthropic, shape: .crystalStack, totalTokens: 248_000, inputTokens: 104_000, outputTokens: 96_000, cachedTokens: 48_000, cost: 5.41, dominantTask: .design),
            .init(name: "Composer 2.5", provider: .cursor, shape: .ringedPolyhedron, totalTokens: 166_000, inputTokens: 84_000, outputTokens: 56_000, cachedTokens: 26_000, cost: 2.97, dominantTask: .orchestration),
            .init(name: "Gemini 3.1", provider: .google, shape: .shardCluster, totalTokens: 116_300, inputTokens: 52_000, outputTokens: 38_300, cachedTokens: 26_000, cost: 2.18, dominantTask: .research)
        ],
        tasks: [
            .init(kind: .coding, share: 0.36),
            .init(kind: .design, share: 0.24),
            .init(kind: .research, share: 0.18),
            .init(kind: .writing, share: 0.11),
            .init(kind: .planning, share: 0.07),
            .init(kind: .orchestration, share: 0.04)
        ],
        timeline: makeTodayTimeline()
    )

    static let week = TokenSnapshot(
        date: .now,
        totalTokens: 4_931_200,
        cachedTokens: 1_482_000,
        totalCost: 97.83,
        models: [
            .init(name: "GPT-5.4", provider: .openAI, shape: .pillar, totalTokens: 1_902_000, inputTokens: 718_000, outputTokens: 862_000, cachedTokens: 322_000, cost: 39.84, dominantTask: .coding),
            .init(name: "Sonnet 4.6", provider: .anthropic, shape: .crystalStack, totalTokens: 1_438_000, inputTokens: 612_000, outputTokens: 518_000, cachedTokens: 308_000, cost: 28.62, dominantTask: .design),
            .init(name: "Composer 2.5", provider: .cursor, shape: .ringedPolyhedron, totalTokens: 934_000, inputTokens: 418_000, outputTokens: 326_000, cachedTokens: 190_000, cost: 16.24, dominantTask: .orchestration),
            .init(name: "Gemini 3.1", provider: .google, shape: .shardCluster, totalTokens: 657_200, inputTokens: 286_000, outputTokens: 221_200, cachedTokens: 150_000, cost: 13.13, dominantTask: .research)
        ],
        tasks: [
            .init(kind: .coding, share: 0.39),
            .init(kind: .design, share: 0.22),
            .init(kind: .research, share: 0.16),
            .init(kind: .writing, share: 0.08),
            .init(kind: .planning, share: 0.06),
            .init(kind: .orchestration, share: 0.09)
        ],
        timeline: makeWeekTimeline()
    )

    static let month = TokenSnapshot(
        date: .now,
        totalTokens: 18_244_800,
        cachedTokens: 5_936_000,
        totalCost: 362.17,
        models: [
            .init(name: "GPT-5.4", provider: .openAI, shape: .pillar, totalTokens: 7_118_000, inputTokens: 2_582_000, outputTokens: 3_298_000, cachedTokens: 1_238_000, cost: 149.42, dominantTask: .coding),
            .init(name: "Sonnet 4.6", provider: .anthropic, shape: .crystalStack, totalTokens: 5_126_000, inputTokens: 2_046_000, outputTokens: 1_816_000, cachedTokens: 1_264_000, cost: 98.51, dominantTask: .design),
            .init(name: "Composer 2.5", provider: .cursor, shape: .ringedPolyhedron, totalTokens: 3_401_000, inputTokens: 1_442_000, outputTokens: 1_101_000, cachedTokens: 858_000, cost: 58.08, dominantTask: .orchestration),
            .init(name: "Gemini 3.1", provider: .google, shape: .shardCluster, totalTokens: 2_599_800, inputTokens: 1_086_000, outputTokens: 903_800, cachedTokens: 610_000, cost: 56.16, dominantTask: .research)
        ],
        tasks: [
            .init(kind: .coding, share: 0.34),
            .init(kind: .design, share: 0.23),
            .init(kind: .research, share: 0.15),
            .init(kind: .writing, share: 0.11),
            .init(kind: .planning, share: 0.07),
            .init(kind: .orchestration, share: 0.10)
        ],
        timeline: makeMonthTimeline()
    )

    static let samples: [TimeRange: TokenSnapshot] = [
        .today: .sample,
        .week: .week,
        .month: .month
    ]

    private static func makeTodayTimeline() -> [TimelinePoint] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: .now)
        let providerCurves: [Provider: [Int]] = [
            .openAI: [8_000, 12_000, 26_000, 48_000, 62_000, 44_000, 58_000, 54_000],
            .anthropic: [6_000, 14_000, 22_000, 36_000, 42_000, 38_000, 48_000, 42_000],
            .cursor: [4_000, 8_000, 14_000, 22_000, 26_000, 20_000, 30_000, 24_000],
            .google: [2_000, 4_000, 8_000, 12_000, 18_000, 16_000, 22_000, 18_300]
        ]

        return (0..<8).map { index in
            let bucketDate = calendar.date(byAdding: .hour, value: index * 3, to: start) ?? start
            let values = providerCurves.map { provider, curve in
                let tokens = curve[index]
                return TimelineProviderUsage(
                    provider: provider,
                    tokens: tokens,
                    cost: Double(tokens) * providerCostRate(for: provider),
                    cachedTokens: Int(Double(tokens) * 0.22)
                )
            }
            return timelinePoint(bucketDate: bucketDate, bucketLabel: bucketDate.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted))), values: values)
        }
    }

    private static func makeWeekTimeline() -> [TimelinePoint] {
        let calendar = Calendar.current
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        let providerCurves: [Provider: [Int]] = [
            .openAI: [224_000, 246_000, 272_000, 298_000, 276_000, 294_000, 292_000],
            .anthropic: [166_000, 178_000, 202_000, 214_000, 206_000, 228_000, 244_000],
            .cursor: [118_000, 126_000, 136_000, 148_000, 132_000, 136_000, 138_000],
            .google: [86_000, 88_000, 92_000, 94_000, 98_000, 102_000, 97_200]
        ]

        return (0..<7).map { index in
            let bucketDate = calendar.date(byAdding: .day, value: index, to: weekStart) ?? weekStart
            let values = providerCurves.map { provider, curve in
                let tokens = curve[index]
                return TimelineProviderUsage(
                    provider: provider,
                    tokens: tokens,
                    cost: Double(tokens) * providerCostRate(for: provider),
                    cachedTokens: Int(Double(tokens) * 0.30)
                )
            }
            return timelinePoint(bucketDate: bucketDate, bucketLabel: bucketDate.formatted(.dateTime.weekday(.abbreviated)), values: values)
        }
    }

    private static func makeMonthTimeline() -> [TimelinePoint] {
        let calendar = Calendar.current
        let monthStart = calendar.dateInterval(of: .month, for: .now)?.start ?? .now
        let dayCount = calendar.range(of: .day, in: .month, for: .now)?.count ?? 30

        return (0..<dayCount).map { index in
            let bucketDate = calendar.date(byAdding: .day, value: index, to: monthStart) ?? monthStart
            let openAI = 158_000 + ((index % 5) * 17_000) + (index > 20 ? 26_000 : 0)
            let anthropic = 112_000 + ((index % 4) * 14_000) + (index > 12 ? 20_000 : 0)
            let cursor = 74_000 + ((index % 3) * 9_000) + (index > 16 ? 12_000 : 0)
            let google = 56_000 + ((index % 6) * 7_000) + (index > 24 ? 14_000 : 0)
            let values = [
                TimelineProviderUsage(provider: .openAI, tokens: openAI, cost: Double(openAI) * providerCostRate(for: .openAI), cachedTokens: Int(Double(openAI) * 0.26)),
                TimelineProviderUsage(provider: .anthropic, tokens: anthropic, cost: Double(anthropic) * providerCostRate(for: .anthropic), cachedTokens: Int(Double(anthropic) * 0.28)),
                TimelineProviderUsage(provider: .cursor, tokens: cursor, cost: Double(cursor) * providerCostRate(for: .cursor), cachedTokens: Int(Double(cursor) * 0.25)),
                TimelineProviderUsage(provider: .google, tokens: google, cost: Double(google) * providerCostRate(for: .google), cachedTokens: Int(Double(google) * 0.24))
            ]
            return timelinePoint(bucketDate: bucketDate, bucketLabel: "\(index + 1)", values: values)
        }
    }

    private static func timelinePoint(bucketDate: Date, bucketLabel: String, values: [TimelineProviderUsage]) -> TimelinePoint {
        TimelinePoint(
            bucketStart: bucketDate,
            bucketLabel: bucketLabel,
            totalTokens: values.reduce(0) { $0 + $1.tokens },
            totalCost: values.reduce(0.0) { $0 + $1.cost },
            cachedTokens: values.reduce(0) { $0 + $1.cachedTokens },
            providerUsages: values.sorted { $0.tokens > $1.tokens }
        )
    }

    private static func providerCostRate(for provider: Provider) -> Double {
        switch provider {
        case .openAI:
            0.000021
        case .anthropic:
            0.0000217
        case .cursor:
            0.000017
        case .google:
            0.0000187
        }
    }
}

enum TokenShape {
    case pillar
    case crystalStack
    case ringedPolyhedron
    case shardCluster
}

enum Provider: String, CaseIterable, Identifiable {
    case openAI = "OpenAI"
    case anthropic = "Anthropic"
    case cursor = "Cursor"
    case google = "Google"

    var id: String { rawValue }
    var displayName: String { rawValue }

    var monogram: String {
        switch self {
        case .openAI: "OA"
        case .anthropic: "AN"
        case .cursor: "CU"
        case .google: "GO"
        }
    }

    init?(sourceValue: String) {
        let normalized = sourceValue.lowercased().replacingOccurrences(of: " ", with: "")
        switch normalized {
        case "openai", "oa":
            self = .openAI
        case "anthropic", "claude", "an":
            self = .anthropic
        case "cursor", "cu":
            self = .cursor
        case "google", "gemini", "go":
            self = .google
        default:
            return nil
        }
    }
}

enum ProviderFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case openAI = "OpenAI"
    case anthropic = "Anthropic"
    case cursor = "Cursor"
    case google = "Google"

    var id: String { rawValue }

    func apply(to snapshot: TokenSnapshot) -> TokenSnapshot {
        switch self {
        case .all:
            snapshot
        case .openAI:
            snapshot.filtered(to: .openAI)
        case .anthropic:
            snapshot.filtered(to: .anthropic)
        case .cursor:
            snapshot.filtered(to: .cursor)
        case .google:
            snapshot.filtered(to: .google)
        }
    }
}

enum TaskKind: String, CaseIterable, Identifiable {
    case coding = "Coding"
    case design = "Design"
    case research = "Research"
    case writing = "Writing"
    case planning = "Planning"
    case orchestration = "Orchestration"

    var id: String { rawValue }

    init?(sourceValue: String) {
        let normalized = sourceValue.lowercased()
        switch normalized {
        case "coding", "code", "debugging":
            self = .coding
        case "design", "ui", "ux":
            self = .design
        case "research", "analysis":
            self = .research
        case "writing":
            self = .writing
        case "planning":
            self = .planning
        case "orchestration", "agents":
            self = .orchestration
        default:
            return nil
        }
    }
}

struct ImportedUsageRecord: Decodable {
    let timestamp: Date
    let provider: Provider
    let model: String
    let inputTokens: Int
    let outputTokens: Int
    let cachedTokens: Int
    let cost: Double
    let task: TaskKind

    private enum CodingKeys: String, CodingKey {
        case timestamp
        case date
        case provider
        case model
        case inputTokens
        case input_tokens
        case outputTokens
        case output_tokens
        case cachedTokens
        case cached_tokens
        case totalTokens
        case total_tokens
        case cost
        case task
    }

    init(
        csvTimestamp timestamp: Date,
        provider: Provider,
        model: String,
        inputTokens: Int,
        outputTokens: Int,
        cachedTokens: Int,
        cost: Double,
        task: TaskKind
    ) {
        self.timestamp = timestamp
        self.provider = provider
        self.model = model
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
        self.cachedTokens = cachedTokens
        self.cost = cost
        self.task = task
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        timestamp = try ImportedUsageRecord.decodeDate(from: container)
        provider = try ImportedUsageRecord.decodeProvider(from: container)
        model = try container.decode(String.self, forKey: .model)

        let input = try container.decodeIfPresent(Int.self, forKey: .inputTokens)
            ?? container.decodeIfPresent(Int.self, forKey: .input_tokens)
            ?? 0
        let output = try container.decodeIfPresent(Int.self, forKey: .outputTokens)
            ?? container.decodeIfPresent(Int.self, forKey: .output_tokens)
            ?? 0
        let cached = try container.decodeIfPresent(Int.self, forKey: .cachedTokens)
            ?? container.decodeIfPresent(Int.self, forKey: .cached_tokens)
            ?? 0
        let total = try container.decodeIfPresent(Int.self, forKey: .totalTokens)
            ?? container.decodeIfPresent(Int.self, forKey: .total_tokens)
        inputTokens = input
        outputTokens = output == 0 && total != nil ? max(total! - input - cached, 0) : output
        cachedTokens = cached
        cost = try container.decodeIfPresent(Double.self, forKey: .cost) ?? 0

        let taskString = try container.decodeIfPresent(String.self, forKey: .task) ?? "coding"
        task = TaskKind(sourceValue: taskString) ?? .coding
    }

    var totalTokens: Int {
        inputTokens + outputTokens + cachedTokens
    }

    private static func decodeDate(from container: KeyedDecodingContainer<CodingKeys>) throws -> Date {
        if let raw = try container.decodeIfPresent(String.self, forKey: .timestamp)
            ?? container.decodeIfPresent(String.self, forKey: .date) {
            let iso = ISO8601DateFormatter()
            if let date = iso.date(from: raw) {
                return date
            }
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
            formatter.timeZone = TimeZone.current
            if let date = formatter.date(from: raw) {
                return date
            }
        }
        if let seconds = try container.decodeIfPresent(Double.self, forKey: .timestamp) {
            return Date(timeIntervalSince1970: seconds)
        }
        throw NSError(domain: "TokenDataPipeline", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not decode timestamp"])
    }

    private static func decodeProvider(from container: KeyedDecodingContainer<CodingKeys>) throws -> Provider {
        let raw = try container.decode(String.self, forKey: .provider)
        guard let provider = Provider(sourceValue: raw) else {
            throw NSError(domain: "TokenDataPipeline", code: 2, userInfo: [NSLocalizedDescriptionKey: "Unknown provider '\(raw)'"])
        }
        return provider
    }
}

enum TokenDataPipeline {
    static func loadSnapshots(from url: URL, now: Date = .now, calendar: Calendar = .current) throws -> [TimeRange: TokenSnapshot] {
        let records = try loadRecords(from: url)
        guard !records.isEmpty else {
            throw NSError(domain: "TokenDataPipeline", code: 3, userInfo: [NSLocalizedDescriptionKey: "Import file is empty"])
        }

        return Dictionary(uniqueKeysWithValues: TimeRange.allCases.map { range in
            (range, buildSnapshot(for: range, from: records, now: now, calendar: calendar))
        })
    }

    private static func buildSnapshot(for range: TimeRange, from records: [ImportedUsageRecord], now: Date, calendar: Calendar) -> TokenSnapshot {
        let filtered = records.filter { record in
            switch range {
            case .today:
                calendar.isDate(record.timestamp, inSameDayAs: now)
            case .week:
                calendar.isDate(record.timestamp, equalTo: now, toGranularity: .weekOfYear)
            case .month:
                calendar.isDate(record.timestamp, equalTo: now, toGranularity: .month)
            }
        }

        let totalTokens = filtered.reduce(0) { $0 + $1.totalTokens }
        let cachedTokens = filtered.reduce(0) { $0 + $1.cachedTokens }
        let totalCost = filtered.reduce(0.0) { $0 + $1.cost }

        let groupedModels = Dictionary(grouping: filtered) { "\($0.provider.rawValue)|\($0.model)" }
        let models = groupedModels.values
            .map { records -> TokenSnapshot.ModelUsage in
                let first = records[0]
                let taskTotals = Dictionary(grouping: records, by: \.task).mapValues { grouped in
                    grouped.reduce(0) { $0 + $1.totalTokens }
                }
                let dominantTask = taskTotals.max(by: { $0.value < $1.value })?.key ?? .coding
                return TokenSnapshot.ModelUsage(
                    name: first.model,
                    provider: first.provider,
                    shape: shape(for: first.provider),
                    totalTokens: records.reduce(0) { $0 + $1.totalTokens },
                    inputTokens: records.reduce(0) { $0 + $1.inputTokens },
                    outputTokens: records.reduce(0) { $0 + $1.outputTokens },
                    cachedTokens: records.reduce(0) { $0 + $1.cachedTokens },
                    cost: records.reduce(0.0) { $0 + $1.cost },
                    dominantTask: dominantTask
                )
            }
            .sorted { $0.totalTokens > $1.totalTokens }

        let taskTotals = Dictionary(grouping: filtered, by: \.task).mapValues { grouped in
            grouped.reduce(0) { $0 + $1.totalTokens }
        }
        let tasks = taskTotals
            .map { key, value in
                TokenSnapshot.TaskUsage(kind: key, share: totalTokens == 0 ? 0 : Double(value) / Double(totalTokens))
            }
            .sorted { $0.share > $1.share }

        return TokenSnapshot(
            date: now,
            totalTokens: totalTokens,
            cachedTokens: cachedTokens,
            totalCost: totalCost,
            models: models,
            tasks: tasks,
            timeline: buildTimeline(for: range, from: filtered, now: now, calendar: calendar)
        )
    }

    private static func buildTimeline(for range: TimeRange, from records: [ImportedUsageRecord], now: Date, calendar: Calendar) -> [TimelinePoint] {
        let bucketDates = timelineBucketDates(for: range, now: now, calendar: calendar)
        let grouped = Dictionary(grouping: records, by: { bucketStart(for: $0.timestamp, range: range, calendar: calendar) })

        return bucketDates.map { bucketDate in
            let bucketRecords = grouped[bucketDate] ?? []
            let providerUsages = Provider.allCases.compactMap { provider -> TimelineProviderUsage? in
                let providerRecords = bucketRecords.filter { $0.provider == provider }
                guard !providerRecords.isEmpty else { return nil }
                return TimelineProviderUsage(
                    provider: provider,
                    tokens: providerRecords.reduce(0) { $0 + $1.totalTokens },
                    cost: providerRecords.reduce(0.0) { $0 + $1.cost },
                    cachedTokens: providerRecords.reduce(0) { $0 + $1.cachedTokens }
                )
            }
            .sorted { $0.tokens > $1.tokens }

            return TimelinePoint(
                bucketStart: bucketDate,
                bucketLabel: bucketLabel(for: bucketDate, range: range),
                totalTokens: providerUsages.reduce(0) { $0 + $1.tokens },
                totalCost: providerUsages.reduce(0.0) { $0 + $1.cost },
                cachedTokens: providerUsages.reduce(0) { $0 + $1.cachedTokens },
                providerUsages: providerUsages
            )
        }
    }

    private static func timelineBucketDates(for range: TimeRange, now: Date, calendar: Calendar) -> [Date] {
        switch range {
        case .today:
            let start = calendar.startOfDay(for: now)
            return (0..<24).compactMap { calendar.date(byAdding: .hour, value: $0, to: start) }
        case .week:
            let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? calendar.startOfDay(for: now)
            return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        case .month:
            let start = calendar.dateInterval(of: .month, for: now)?.start ?? calendar.startOfDay(for: now)
            let dayCount = calendar.range(of: .day, in: .month, for: now)?.count ?? 30
            return (0..<dayCount).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        }
    }

    private static func bucketStart(for date: Date, range: TimeRange, calendar: Calendar) -> Date {
        switch range {
        case .today:
            calendar.dateInterval(of: .hour, for: date)?.start ?? calendar.startOfDay(for: date)
        case .week, .month:
            calendar.startOfDay(for: date)
        }
    }

    private static func bucketLabel(for date: Date, range: TimeRange) -> String {
        switch range {
        case .today:
            date.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)))
        case .week:
            date.formatted(.dateTime.weekday(.abbreviated))
        case .month:
            date.formatted(.dateTime.day())
        }
    }

    private static func shape(for provider: Provider) -> TokenShape {
        switch provider {
        case .openAI:
            .pillar
        case .anthropic:
            .crystalStack
        case .cursor:
            .ringedPolyhedron
        case .google:
            .shardCluster
        }
    }

    private static func loadRecords(from url: URL) throws -> [ImportedUsageRecord] {
        let ext = url.pathExtension.lowercased()
        if ext == "csv" {
            return try loadCSVRecords(from: url)
        }

        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        return try decoder.decode([ImportedUsageRecord].self, from: data)
    }

    private static func loadCSVRecords(from url: URL) throws -> [ImportedUsageRecord] {
        let raw = try String(contentsOf: url, encoding: .utf8)
        let rows = raw
            .split(whereSeparator: \.isNewline)
            .map(String.init)
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

        guard let headerRow = rows.first else {
            return []
        }

        let headers = parseCSVLine(headerRow).map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }

        return try rows.dropFirst().map { row in
            let values = parseCSVLine(row)
            let map = Dictionary(uniqueKeysWithValues: zip(headers, values))
            return try makeRecord(from: map)
        }
    }

    private static func makeRecord(from row: [String: String]) throws -> ImportedUsageRecord {
        func string(_ keys: [String]) -> String? {
            keys.compactMap { row[$0]?.trimmingCharacters(in: .whitespacesAndNewlines) }.first
        }

        func int(_ keys: [String]) -> Int? {
            guard let raw = string(keys), !raw.isEmpty else { return nil }
            return Int(raw)
        }

        func double(_ keys: [String]) -> Double? {
            guard let raw = string(keys), !raw.isEmpty else { return nil }
            return Double(raw)
        }

        guard let timestampRaw = string(["timestamp", "date"]),
              let providerRaw = string(["provider"]),
              let model = string(["model"]) else {
            throw NSError(domain: "TokenDataPipeline", code: 4, userInfo: [NSLocalizedDescriptionKey: "CSV row missing timestamp, provider, or model"])
        }

        let iso = ISO8601DateFormatter()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        formatter.timeZone = TimeZone.current
        guard let timestamp = iso.date(from: timestampRaw) ?? formatter.date(from: timestampRaw) else {
            throw NSError(domain: "TokenDataPipeline", code: 5, userInfo: [NSLocalizedDescriptionKey: "Could not parse CSV timestamp '\(timestampRaw)'"])
        }

        guard let provider = Provider(sourceValue: providerRaw) else {
            throw NSError(domain: "TokenDataPipeline", code: 6, userInfo: [NSLocalizedDescriptionKey: "Unknown provider '\(providerRaw)'"])
        }

        let input = int(["input_tokens", "inputtokens"]) ?? 0
        let cached = int(["cached_tokens", "cachedtokens"]) ?? 0
        let total = int(["total_tokens", "totaltokens"])
        let output = int(["output_tokens", "outputtokens"]) ?? {
            if let total { return max(total - input - cached, 0) }
            return 0
        }()

        let task = TaskKind(sourceValue: string(["task"]) ?? "coding") ?? .coding

        return ImportedUsageRecord(
            csvTimestamp: timestamp,
            provider: provider,
            model: model,
            inputTokens: input,
            outputTokens: output,
            cachedTokens: cached,
            cost: double(["cost"]) ?? 0,
            task: task
        )
    }

    private static func parseCSVLine(_ line: String) -> [String] {
        var fields: [String] = []
        var current = ""
        var inQuotes = false

        for character in line {
            switch character {
            case "\"":
                inQuotes.toggle()
            case "," where !inQuotes:
                fields.append(current)
                current = ""
            default:
                current.append(character)
            }
        }

        fields.append(current)
        return fields
    }
}
