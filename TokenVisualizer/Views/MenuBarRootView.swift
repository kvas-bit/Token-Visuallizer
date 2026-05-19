import SwiftUI
import UniformTypeIdentifiers

struct MenuBarRootView: View {
    @Environment(AppModel.self) private var appModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        @Bindable var appModel = appModel

        VStack(alignment: .leading, spacing: 18) {
            header
            rangeStrip
            hero
            providerList
            footer
        }
        .padding(18)
        .frame(width: 280)
        .background(Color(red: 0.04, green: 0.04, blue: 0.05))
        .preferredColorScheme(.dark)
        .fileImporter(isPresented: $appModel.isImporting, allowedContentTypes: [.json, .commaSeparatedText, .plainText]) { result in
            if case let .success(url) = result {
                appModel.importUsage(from: url)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("TOKEN VISUALIZER")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(1.0)
                .foregroundStyle(.secondary)

            Spacer()

            Button("Sample") {
                appModel.loadBundledFixture(.json)
            }
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .foregroundStyle(.secondary)

            Button("Import") {
                appModel.isImporting = true
            }
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .foregroundStyle(.secondary)
        }
    }

    private var rangeStrip: some View {
        HStack(spacing: 14) {
            ForEach(TimeRange.allCases) { range in
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        appModel.selectedRange = range
                    }
                } label: {
                    Text(range.rawValue.uppercased())
                        .font(.system(size: 11, weight: appModel.selectedRange == range ? .semibold : .regular, design: .monospaced))
                        .foregroundStyle(appModel.selectedRange == range ? .primary : .secondary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(appModel.totalCostText)
                .font(.system(size: 50, weight: .medium, design: .monospaced))
                .contentTransition(.numericText())

            Text("\(appModel.totalTokensText) tokens  ·  \(appModel.cachedTokensText) cached")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 8) {
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(.white.opacity(0.07))
                        Capsule()
                            .fill(Color.white.opacity(0.92))
                            .frame(width: max(20, geometry.size.width * appModel.costContextFraction))
                    }
                }
                .frame(height: 7)

                HStack {
                    Text(appModel.usageDeltaText)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(appModel.dataSourceLabel)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }

    private var providerList: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(appModel.providerSummaries) { summary in
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        appModel.selectedProvider = appModel.selectedProvider.rawValue == summary.provider.rawValue ? .all : ProviderFilter(rawValue: summary.provider.rawValue) ?? .all
                    }
                } label: {
                    ProviderBarRow(
                        provider: summary.provider,
                        cost: summary.cost,
                        tokens: summary.tokens,
                        share: share(for: summary),
                        isSelected: appModel.selectedProvider == .all || appModel.selectedProvider.rawValue == summary.provider.rawValue
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let importMessage = appModel.importMessage {
                Text(importMessage.uppercased())
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Text(appModel.peakUsageText)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(2)

            HStack {
                Spacer()
                Button("Open Studio") {
                    openWindow(id: "studio")
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(.primary)
            }
        }
    }

    private func share(for summary: ProviderSummary) -> Double {
        guard appModel.snapshot.totalCost > 0 else { return 0 }
        return summary.cost / appModel.snapshot.totalCost
    }
}

private struct ProviderBarRow: View {
    let provider: Provider
    let cost: Double
    let tokens: Int
    let share: Double
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(provider.accentColor)
                    .frame(width: 7, height: 7)

                Text(provider.displayName.uppercased())
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))

                Spacer()

                Text(cost.formatted(.currency(code: "USD")))
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
            }

            HStack(spacing: 10) {
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(.white.opacity(0.06))
                        Capsule()
                            .fill(provider.accentColor)
                            .frame(width: max(14, geometry.size.width * share))
                    }
                }
                .frame(height: 6)

                Text(tokens.formatted(.number.notation(.compactName)))
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(width: 48, alignment: .trailing)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(isSelected ? provider.accentColor.opacity(0.13) : .white.opacity(0.035))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.white.opacity(isSelected ? 0.06 : 0.03), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
