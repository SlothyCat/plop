import SwiftUI
import SwiftData

/// An ended holiday, read-only: net total over the trip's dates, the spend donut and legend,
/// and its transactions by day. Rows don't open the editor; nothing can be added. Export
/// sends the trip to its own sheet. Everything formats in the trip currency.
struct PastHolidayView: View {
    let holiday: Holiday
    @Query(sort: \ExpenseCategory.name) private var categories: [ExpenseCategory]
    @State private var showingExport = false

    var body: some View {
        let txs = holiday.transactions
        let spend = spendByCategory(txs, in: allTimeRange)
        let total = totalSpent(spend)

        ScrollView {
            VStack(spacing: 0) {
                NetTotalHeader(net: netTotal(of: txs), pill: dateSpan)
                    .padding(.top, 14)

                if let caption = holidayBannerCaption(spent: total, budget: holiday.budget,
                                                      currencyCode: holiday.currencyCode) {
                    Text(caption)
                        .font(.system(size: 14))
                        .monospacedDigit()
                        .foregroundStyle(Palette.ink60)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                }

                DonutChart(slices: donutSlices(from: spend), animationKey: holiday.persistentModelID) {
                    spentCenter(total)
                }
                .padding(.top, 28)

                if spend.isEmpty {
                    Text("No spending on this trip.")
                        .font(.system(size: 15))
                        .foregroundStyle(Palette.ink40)
                        .padding(.top, 28)
                } else {
                    SpendLegend(spend: spend, total: total, categories: categories)
                        .padding(.horizontal, 18)
                        .padding(.top, 28)
                }

                LazyVStack(spacing: 14) {
                    ForEach(groupByDay(txs, calendar: .current), id: \.date) { group in
                        DayCard(group: group)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 28)
                .padding(.bottom, 150)
            }
        }
        .environment(\.holidayCurrencyCode, holiday.currencyCode)
        .background(Palette.bg)
        .navigationTitle(holiday.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Export") { showingExport = true }
            }
        }
        .blurPopup(isPresented: $showingExport) {
            ExportSheet(transactions: [], categories: categories, holiday: holiday)
        }
    }

    private var dateSpan: String {
        holidayDateSpan(start: holiday.startDate, end: holiday.endDate ?? holiday.startDate,
                        calendar: .current)
    }

    private func spentCenter(_ total: Decimal) -> some View {
        VStack(spacing: 3) {
            Text("SPENT")
                .font(.system(size: 12, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(Palette.ink40)
            Text(formattedMoney(total, currencyCode: holiday.currencyCode))
                .font(.system(size: 30, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
    }
}

#if DEBUG
#Preview {
    let container = SampleData.previewContainer()
    let holiday = Holiday(name: "Japan", currencyCode: "JPY", budget: 150_000,
                          startDate: .now.addingTimeInterval(-14 * 86_400))
    holiday.endDate = .now
    container.mainContext.insert(holiday)
    let txs = (try? container.mainContext.fetch(FetchDescriptor<Transaction>())) ?? []
    for tx in txs.prefix(5) { tx.holiday = holiday }
    return NavigationStack { PastHolidayView(holiday: holiday) }
        .modelContainer(container)
}
#endif
