import SwiftUI

/// The always-visible holiday mode marker on Home and Insights: trip name plus
/// spent-of-budget (or "Holiday mode" when the trip has no budget).
struct HolidayBanner: View {
    let trip: TripContext
    let spent: Decimal

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "airplane")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Palette.tileInk)
                .frame(width: 38, height: 38)
                .background(Palette.accent, in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(trip.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Text(caption)
                    .font(.system(size: 14))
                    .monospacedDigit()
                    .foregroundStyle(Palette.ink60)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Palette.ink12, lineWidth: 1))
        .padding(.horizontal, 18)
    }

    private var caption: String {
        holidayBannerCaption(spent: spent, budget: trip.budget, currencyCode: trip.currencyCode)
            ?? "Holiday mode"
    }
}

#if DEBUG
#Preview("With budget") {
    HolidayBanner(trip: TripContext(name: "Japan", currencyCode: "JPY", budget: 150_000), spent: 84_200)
        .padding(.vertical)
        .background(Palette.bg)
}

#Preview("No budget") {
    HolidayBanner(trip: TripContext(name: "Japan", currencyCode: "JPY", budget: 0), spent: 84_200)
        .padding(.vertical)
        .background(Palette.bg)
}
#endif
