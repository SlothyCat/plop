import SwiftUI

/// The Home screen. Presentational: it renders whatever transactions it's handed
/// (previews inject sample data; the app passes [] until PR3 wires @Query).
struct HomeView: View {
    let transactions: [Transaction]
    var onSelect: (Transaction) -> Void = { _ in }
    /// Set in holiday mode: the period is the whole trip and a banner replaces the filter.
    var trip: TripContext?
    @State private var period: PeriodFilter = .month

    var body: some View {
        let range = trip == nil ? period.range(containing: .now, calendar: .current) : allTimeRange
        let inRange = transactions.filter { range.contains($0.date) }
        let groups = groupByDay(inRange, calendar: .current)
        let net = netTotal(of: inRange)

        VStack(spacing: 0) {
            if let trip {
                HolidayBanner(trip: trip, spent: totalSpent(spendByCategory(inRange, in: allTimeRange)))
                    .padding(.top, 8)
            } else {
                HStack {
                    Spacer()
                    FilterMenu(period: $period)
                }
                .padding(.horizontal, 22)
                .padding(.top, 8)
            }

            NetTotalHeader(net: net, pill: periodPill)
                .padding(.top, 14)
                .padding(.bottom, 28)

            if groups.isEmpty {
                Spacer()
                Text(trip == nil ? "No transactions \(periodPill)." : "No expenses on this trip yet.")
                    .font(.system(size: 15))
                    .foregroundStyle(Palette.ink40)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 14) {
                        ForEach(groups, id: \.date) { group in
                            DayCard(group: group, onSelect: onSelect)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 150)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.bg)
    }

    private var periodPill: String {
        if trip != nil { return "this trip" }
        switch period {
        case .week: return "this week"
        case .month: return "this month"
        case .year: return "this year"
        }
    }
}

#if DEBUG
#Preview("Populated") {
    HomeView(transactions: SampleData.transactions())
}

#Preview("Empty") {
    HomeView(transactions: [])
}

#Preview("Trip") {
    HomeView(transactions: SampleData.transactions(),
             trip: TripContext(name: "Japan", currencyCode: "JPY", budget: 150_000))
        .environment(\.holidayCurrencyCode, "JPY")
}
#endif
