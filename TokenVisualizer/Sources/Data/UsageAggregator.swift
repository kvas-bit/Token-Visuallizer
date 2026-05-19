import Foundation

/// Aggregated usage statistics for a single provider.
struct ProviderAggregate: Identifiable, Sendable {
    let id: UUID = UUID()
    let provider: String
    let totalTokens: Int
    let inputTokens: Int
    let outputTokens: Int
    let cachedTokens: Int
    let estimatedCost: Double
    let eventCount: Int
    let percentage: Double
}

/// Aggregated usage statistics for a single model.
struct ModelAggregate: Identifiable, Sendable {
    let id: UUID = UUID()
    let model: String
    let provider: String
    let totalTokens: Int
    let estimatedCost: Double
    let eventCount: Int
}

/// Aggregated usage statistics for a single task type.
struct TaskAggregate: Identifiable, Sendable {
    let id: UUID = UUID()
    let task: String
    let totalTokens: Int
    let estimatedCost: Double
    let eventCount: Int
    let percentage: Double
}

/// Daily bucket of aggregated usage data.
struct TimelineBucket: Identifiable, Sendable {
    let id: UUID = UUID()
    let date: Date
    let totalTokens: Int
    let estimatedCost: Double
    let providers: [String: Int]
}

/// Complete usage summary across all dimensions.
struct UsageSummary: Sendable {
    let totalTokens: Int
    let totalInputTokens: Int
    let totalOutputTokens: Int
    let totalCachedTokens: Int
    let totalCost: Double
    let eventCount: Int
    let dominantProvider: String?
    let dominantTask: String?
    let providers: [ProviderAggregate]
    let models: [ModelAggregate]
    let tasks: [TaskAggregate]
    let timeline: [TimelineBucket]
    let previousPeriodTokens: Int
    let changePercent: Double
    let largestSpike: TimelineBucket?
    let isEmpty: Bool
}

/// Pure-value aggregator for usage events without side effects.
struct UsageAggregator {
    /// Summarize events for a given time range.
    static func summarize(events: [UsageEvent], range: TimeRange) -> UsageSummary {
        let filtered = filterEvents(events, for: range)

        if filtered.isEmpty {
            return emptySummary(for: range)
        }

        let totalInputTokens = filtered.reduce(0) { $0 + $1.inputTokens }
        let totalOutputTokens = filtered.reduce(0) { $0 + $1.outputTokens }
        let totalCachedTokens = filtered.reduce(0) { $0 + $1.cachedTokens }
        let totalTokens = totalInputTokens + totalOutputTokens + totalCachedTokens
        let totalCost = filtered.reduce(0) { $0 + $1.estimatedCost }

        let providers = buildProviderAggregates(from: filtered, totalTokens: totalTokens)
        let dominantProvider = providers.max(by: { $0.totalTokens < $1.totalTokens })?.provider

        let tasks = buildTaskAggregates(from: filtered, totalTokens: totalTokens)
        let dominantTask = tasks.max(by: { $0.totalTokens < $1.totalTokens })?.task

        let models = buildModelAggregates(from: filtered)
        let timeline = buildTimeline(from: filtered)

        let largestSpike = timeline.max(by: { $0.totalTokens < $1.totalTokens })

        let (previousTokens, changePercent) = calculatePreviousPeriodComparison(
            events: events,
            range: range,
            currentTotal: totalTokens
        )

        return UsageSummary(
            totalTokens: totalTokens,
            totalInputTokens: totalInputTokens,
            totalOutputTokens: totalOutputTokens,
            totalCachedTokens: totalCachedTokens,
            totalCost: totalCost,
            eventCount: filtered.count,
            dominantProvider: dominantProvider,
            dominantTask: dominantTask,
            providers: providers.sorted { $0.totalTokens > $1.totalTokens },
            models: models.sorted { $0.totalTokens > $1.totalTokens },
            tasks: tasks.sorted { $0.totalTokens > $1.totalTokens },
            timeline: timeline,
            previousPeriodTokens: previousTokens,
            changePercent: changePercent,
            largestSpike: largestSpike,
            isEmpty: false
        )
    }

    /// Filter events to a specific time range.
    static func filterEvents(_ events: [UsageEvent], for range: TimeRange) -> [UsageEvent] {
        let (start, end) = range.dateRange()
        return events.filter { event in
            event.timestamp >= start && event.timestamp <= end
        }
    }

    /// Build daily timeline buckets.
    static func buildTimeline(from events: [UsageEvent]) -> [TimelineBucket] {
        guard !events.isEmpty else { return [] }

        let calendar = Calendar.current
        var buckets: [Date: TimelineBucket] = [:]

        for event in events {
            let dateKey = calendar.startOfDay(for: event.timestamp)

            if var bucket = buckets[dateKey] {
                bucket = TimelineBucket(
                    date: dateKey,
                    totalTokens: bucket.totalTokens + event.totalTokens,
                    estimatedCost: bucket.estimatedCost + event.estimatedCost,
                    providers: mergeProviderCounts(bucket.providers, event.provider, event.totalTokens)
                )
                buckets[dateKey] = bucket
            } else {
                buckets[dateKey] = TimelineBucket(
                    date: dateKey,
                    totalTokens: event.totalTokens,
                    estimatedCost: event.estimatedCost,
                    providers: [event.provider: event.totalTokens]
                )
            }
        }

        return buckets.values.sorted { $0.date < $1.date }
    }

    // MARK: - Private Helpers

    private static func emptySummary(for range: TimeRange) -> UsageSummary {
        UsageSummary(
            totalTokens: 0,
            totalInputTokens: 0,
            totalOutputTokens: 0,
            totalCachedTokens: 0,
            totalCost: 0.0,
            eventCount: 0,
            dominantProvider: nil,
            dominantTask: nil,
            providers: [],
            models: [],
            tasks: [],
            timeline: [],
            previousPeriodTokens: 0,
            changePercent: 0.0,
            largestSpike: nil,
            isEmpty: true
        )
    }

    private static func buildProviderAggregates(
        from events: [UsageEvent],
        totalTokens: Int
    ) -> [ProviderAggregate] {
        var byProvider: [String: (input: Int, output: Int, cached: Int, cost: Double, count: Int)] = [:]

        for event in events {
            let key = event.provider
            if var agg = byProvider[key] {
                agg.input += event.inputTokens
                agg.output += event.outputTokens
                agg.cached += event.cachedTokens
                agg.cost += event.estimatedCost
                agg.count += 1
                byProvider[key] = agg
            } else {
                byProvider[key] = (
                    input: event.inputTokens,
                    output: event.outputTokens,
                    cached: event.cachedTokens,
                    cost: event.estimatedCost,
                    count: 1
                )
            }
        }

        return byProvider.map { provider, agg in
            let total = agg.input + agg.output + agg.cached
            let percentage = totalTokens > 0 ? (Double(total) / Double(totalTokens)) * 100.0 : 0.0

            return ProviderAggregate(
                provider: provider,
                totalTokens: total,
                inputTokens: agg.input,
                outputTokens: agg.output,
                cachedTokens: agg.cached,
                estimatedCost: agg.cost,
                eventCount: agg.count,
                percentage: percentage
            )
        }
    }

    private static func buildTaskAggregates(
        from events: [UsageEvent],
        totalTokens: Int
    ) -> [TaskAggregate] {
        var byTask: [String: (tokens: Int, cost: Double, count: Int)] = [:]

        for event in events {
            let key = event.task
            if var agg = byTask[key] {
                agg.tokens += event.totalTokens
                agg.cost += event.estimatedCost
                agg.count += 1
                byTask[key] = agg
            } else {
                byTask[key] = (tokens: event.totalTokens, cost: event.estimatedCost, count: 1)
            }
        }

        return byTask.map { task, agg in
            let percentage = totalTokens > 0 ? (Double(agg.tokens) / Double(totalTokens)) * 100.0 : 0.0

            return TaskAggregate(
                task: task,
                totalTokens: agg.tokens,
                estimatedCost: agg.cost,
                eventCount: agg.count,
                percentage: percentage
            )
        }
    }

    private static func buildModelAggregates(from events: [UsageEvent]) -> [ModelAggregate] {
        var byModel: [String: (provider: String, tokens: Int, cost: Double, count: Int)] = [:]

        for event in events {
            let key = event.model
            if var agg = byModel[key] {
                agg.tokens += event.totalTokens
                agg.cost += event.estimatedCost
                agg.count += 1
                byModel[key] = agg
            } else {
                byModel[key] = (
                    provider: event.provider,
                    tokens: event.totalTokens,
                    cost: event.estimatedCost,
                    count: 1
                )
            }
        }

        return byModel.map { model, agg in
            ModelAggregate(
                model: model,
                provider: agg.provider,
                totalTokens: agg.tokens,
                estimatedCost: agg.cost,
                eventCount: agg.count
            )
        }
    }

    private static func mergeProviderCounts(_ dict: [String: Int], _ provider: String, _ count: Int) -> [String: Int] {
        var result = dict
        result[provider, default: 0] += count
        return result
    }

    private static func calculatePreviousPeriodComparison(
        events: [UsageEvent],
        range: TimeRange,
        currentTotal: Int
    ) -> (previousTokens: Int, changePercent: Double) {
        // Determine the previous period based on current range
        let (currentStart, currentEnd) = range.dateRange()
        let calendar = Calendar.current
        let duration = calendar.dateComponents([.day], from: currentStart, to: currentEnd).day ?? 1
        let previousStart = calendar.date(byAdding: .day, value: -(duration + 1), to: currentStart) ?? currentStart
        let previousEnd = calendar.date(byAdding: .day, value: -1, to: currentStart) ?? currentStart

        // Filter events in previous period
        let previousEvents = events.filter { event in
            event.timestamp >= previousStart && event.timestamp <= previousEnd
        }

        let previousTotal = previousEvents.reduce(0) { $0 + $1.totalTokens }
        let changePercent: Double

        if previousTotal == 0 {
            changePercent = currentTotal > 0 ? 100.0 : 0.0
        } else {
            changePercent = ((Double(currentTotal) - Double(previousTotal)) / Double(previousTotal)) * 100.0
        }

        return (previousTotal, changePercent)
    }
}
