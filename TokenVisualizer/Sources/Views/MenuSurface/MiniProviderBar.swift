import SwiftUI

/// Horizontal bar chart showing token distribution across providers.
/// Each provider is represented as a proportional colored segment.
struct MiniProviderBar: View {
    /// Array of provider aggregates to display
    let providers: [ProviderAggregate]

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
            // Bar visualization
            HStack(spacing: 0) {
                ForEach(providers) { provider in
                    GeometryReader { geometry in
                        RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.sm)
                            .fill(DesignSystem.Colors.providerColor(provider.provider))
                            .frame(width: geometry.size.width * CGFloat(provider.percentage) / 100.0)
                    }
                }
            }
            .frame(height: 12)
            .background(DesignSystem.Colors.secondaryBackground)
            .cornerRadius(DesignSystem.CornerRadius.sm)

            // Legend with provider names and percentages
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                ForEach(providers) { provider in
                    HStack(spacing: DesignSystem.Spacing.sm) {
                        Circle()
                            .fill(DesignSystem.Colors.providerColor(provider.provider))
                            .frame(width: 6, height: 6)

                        Text(provider.provider)
                            .font(DesignSystem.Typography.caption)
                            .foregroundColor(DesignSystem.Colors.text)

                        Spacer()

                        HStack(spacing: DesignSystem.Spacing.xs) {
                            Text(provider.totalTokens.formattedTokens)
                                .font(DesignSystem.Typography.caption)
                                .foregroundColor(DesignSystem.Colors.secondaryText)

                            Text(provider.percentage.formattedPercent)
                                .font(DesignSystem.Typography.caption)
                                .foregroundColor(DesignSystem.Colors.secondaryText)
                        }
                    }
                }
            }
        }
    }
}

#Preview {
    MiniProviderBar(
        providers: [
            ProviderAggregate(
                provider: "OpenAI",
                totalTokens: 50000,
                inputTokens: 20000,
                outputTokens: 30000,
                cachedTokens: 0,
                estimatedCost: 1.50,
                eventCount: 10,
                percentage: 60.0
            ),
            ProviderAggregate(
                provider: "Anthropic",
                totalTokens: 25000,
                inputTokens: 10000,
                outputTokens: 15000,
                cachedTokens: 0,
                estimatedCost: 0.75,
                eventCount: 5,
                percentage: 30.0
            ),
            ProviderAggregate(
                provider: "Google",
                totalTokens: 8333,
                inputTokens: 3333,
                outputTokens: 5000,
                cachedTokens: 0,
                estimatedCost: 0.25,
                eventCount: 2,
                percentage: 10.0
            ),
        ]
    )
    .padding(DesignSystem.Spacing.md)
    .background(DesignSystem.Colors.background)
}
