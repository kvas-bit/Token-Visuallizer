import Foundation

/// Pure struct that generates human-readable insights from token usage data.
/// Analyzes usage patterns and produces 3-5 actionable insight strings.
struct InsightGenerator {
    /// Generate insights from a usage summary.
    /// - Parameter summary: The aggregated usage data
    /// - Returns: Array of insight strings, empty if summary is empty
    static func insights(from summary: UsageSummary) -> [String] {
        guard !summary.isEmpty else { return [] }

        var insights: [String] = []

        // Insight 1: Provider dominance
        if let topProvider = summary.dominantProvider,
           let topProviderAgg = summary.providers.first(where: { $0.provider == topProvider }) {
            let percentage = Int(topProviderAgg.percentage)
            insights.append("\(topProvider) accounted for \(percentage)% of tokens used today.")
        }

        // Insight 2: Cost efficiency
        if summary.eventCount > 0 {
            let costPerEvent = summary.totalCost / Double(summary.eventCount)
            insights.append("Average cost per request: \(String(format: "$%.2f", costPerEvent)).")
        }

        // Insight 3: Input vs output ratio
        let totalUsefulTokens = summary.totalInputTokens + summary.totalOutputTokens
        if totalUsefulTokens > 0 {
            let outputRatio = Double(summary.totalOutputTokens) / Double(totalUsefulTokens) * 100
            insights.append("Output tokens represent \(Int(outputRatio))% of non-cached token usage.")
        }

        // Insight 4: Most expensive model
        if let mostExpensiveModel = summary.models.max(by: { $0.estimatedCost < $1.estimatedCost }) {
            insights.append("\(mostExpensiveModel.model) generated the highest cost: \(mostExpensiveModel.estimatedCost.formattedCost).")
        }

        // Insight 5: Task composition
        if let topTask = summary.dominantTask,
           let topTaskAgg = summary.tasks.first(where: { $0.task == topTask }) {
            let percentage = Int(topTaskAgg.percentage)
            insights.append("Your primary activity was \(topTask) at \(percentage)% of total tokens.")
        }

        // Insight 6: Cached token savings
        if summary.totalCachedTokens > 0 {
            let cachedPercentage = Double(summary.totalCachedTokens) / Double(summary.totalTokens) * 100
            let savingsEstimate = summary.totalCachedTokens * 9 / 10 // Rough estimate of cost savings
            insights.append("Cached tokens saved approximately \(savingsEstimate.formattedTokens) equivalent tokens (~\(Int(cachedPercentage))% reduction).")
        }

        // Insight 7: Peak activity
        if let largestSpike = summary.largestSpike {
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            let dateStr = formatter.string(from: largestSpike.date)
            insights.append("Peak usage was on \(dateStr) with \(largestSpike.totalTokens.formattedTokens) tokens.")
        }

        // Insight 8: Model diversity
        let uniqueModels = Set(summary.models.map { $0.model }).count
        if uniqueModels > 1 {
            insights.append("You used \(uniqueModels) different models across \(summary.providers.count) providers.")
        }

        // Return top 5 insights
        return Array(insights.prefix(5))
    }
}
