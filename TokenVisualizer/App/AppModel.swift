import Foundation

@Observable
final class AppModel {
    enum SampleFixture {
        case json
        case csv

        var resourceName: String {
            "sample-token-usage"
        }

        var pathExtension: String {
            switch self {
            case .json:
                "json"
            case .csv:
                "csv"
            }
        }

        var label: String {
            switch self {
            case .json:
                "Sample JSON"
            case .csv:
                "Sample CSV"
            }
        }
    }

    var selectedRange: TimeRange = .today
    var selectedProvider: ProviderFilter = .all
    var isImporting = false
    var dataSourceLabel = "Demo Data"
    var importMessage: String?
    private var snapshotsByRange: [TimeRange: TokenSnapshot] = TokenSnapshot.samples

    var snapshot: TokenSnapshot {
        let base = snapshotsByRange[selectedRange] ?? .sample
        return selectedProvider.apply(to: base)
    }

    var totalTokensText: String {
        snapshot.totalTokens.formatted(.number.notation(.compactName))
    }

    var totalCostText: String {
        snapshot.totalCost.formatted(.currency(code: "USD"))
    }

    var cachedTokensText: String {
        snapshot.cachedTokens.formatted(.number.notation(.compactName))
    }

    var providerSummaries: [ProviderSummary] {
        snapshot.providerSummaries
    }

    var rangeSummaries: [RangeSummary] {
        TimeRange.allCases.map { range in
            let filtered = selectedProvider.apply(to: snapshotsByRange[range] ?? .sample)
            return RangeSummary(range: range, tokens: filtered.totalTokens, cost: filtered.totalCost)
        }
    }

    var timeline: [TimelinePoint] {
        snapshot.timeline
    }

    var usageDeltaText: String {
        let significant = timeline.filter { $0.totalTokens > 0 }
        guard significant.count >= 2,
              let latest = significant.last,
              let previous = significant.dropLast().last else {
            return "No prior period"
        }

        guard previous.totalTokens > 0 else {
            return "New activity"
        }

        let delta = (Double(latest.totalTokens - previous.totalTokens) / Double(previous.totalTokens)) * 100
        let sign = delta >= 0 ? "+" : ""
        return "\(sign)\(Int(delta.rounded()))% vs prior"
    }

    var usageDeltaIsPositive: Bool {
        let significant = timeline.filter { $0.totalTokens > 0 }
        guard significant.count >= 2,
              let latest = significant.last,
              let previous = significant.dropLast().last,
              previous.totalTokens > 0 else { return false }
        return latest.totalTokens > previous.totalTokens
    }

    var providerShareText: String {
        providerSummaries.prefix(3).map { summary in
            let share = snapshot.totalTokens == 0 ? 0 : Int((Double(summary.tokens) / Double(snapshot.totalTokens) * 100).rounded())
            return "\(summary.provider.displayName) \(share)%"
        }
        .joined(separator: "  ·  ")
    }

    var taskBreakdownText: String {
        snapshot.tasks.prefix(3).map { task in
            let share = Int((task.share * 100).rounded())
            return "\(task.kind.rawValue) \(share)%"
        }
        .joined(separator: "  ·  ")
    }

    var costContextFraction: Double {
        let peak = rangeSummaries.map(\.cost).max() ?? snapshot.totalCost
        guard peak > 0 else { return 0 }
        return min(max(snapshot.totalCost / peak, 0), 1)
    }

    var peakUsageText: String {
        guard let peakPoint = timeline.max(by: { $0.totalTokens < $1.totalTokens }),
              let leadingProvider = peakPoint.providerUsages.max(by: { $0.tokens < $1.tokens }) else {
            return "No recent activity"
        }

        let label = peakPoint.bucketLabel.uppercased()
        return "Peak \(label) · \(leadingProvider.provider.displayName) · \(leadingProvider.tokens.formatted(.number.notation(.compactName))) tok"
    }

    var menuBarSymbolName: String {
        switch snapshot.intensity {
        case ..<0.33:
            "square.fill"
        case ..<0.66:
            "square.split.2x1.fill"
        default:
            "square.split.2x2.fill"
        }
    }

    func importUsage(from url: URL) {
        do {
            snapshotsByRange = try TokenDataPipeline.loadSnapshots(from: url)
            dataSourceLabel = url.lastPathComponent
            importMessage = "Imported \(url.lastPathComponent)"
        } catch {
            importMessage = error.localizedDescription
        }
    }

    func restoreDemoData() {
        snapshotsByRange = TokenSnapshot.samples
        dataSourceLabel = "Demo Data"
        importMessage = "Restored demo data"
    }

    func loadBundledFixture(_ fixture: SampleFixture) {
        guard let url = Bundle.main.url(forResource: fixture.resourceName, withExtension: fixture.pathExtension) else {
            importMessage = "Missing \(fixture.label) fixture"
            return
        }

        importUsage(from: url)
    }
}
