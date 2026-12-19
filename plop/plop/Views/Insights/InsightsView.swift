import SwiftUI

enum InsightsMode: String, CaseIterable { case breakdown, budget }

/// Presentational Insights screen with two modes: Breakdown (spend split) and
/// Budget (spend vs budget). Budget data comes from the container.
struct InsightsView: View {
    let transactions: [Transaction]
    var categories: [ExpenseCategory] = []
    var budgetFlavour: BudgetMode = .category
    var generalBudget: String = ""
    /// Set in holiday mode: whole-trip period, banner instead of the period toggle,
    /// and the budget is the trip budget (general flavour, no per-category edits).
    var trip: TripContext?

    @State private var period: PeriodFilter = .month
    @State private var mode: InsightsMode = .breakdown
    @State private var editing: ExpenseCategory?
    @AppStorage(currencyCodeKey) private var dailyCurrency = deviceCurrencyCode()
    @Environment(\.holidayCurrencyCode) private var holidayCurrency
    private var currencyCode: String { displayCurrency(holiday: holidayCurrency, daily: dailyCurrency) }
    private let sectionGap: CGFloat = 36

    var body: some View {
        let range = trip == nil ? period.range(containing: .now, calendar: .current) : allTimeRange
        let spend = spendByCategory(transactions, in: range)

        VStack(spacing: 0) {
            header
            if let trip {
                HolidayBanner(trip: trip, spent: totalSpent(spend))
                    .padding(.top, 12)
            }
            modeToggle
            ScrollView {
                VStack(spacing: 0) {
                    if mode == .breakdown {
                        breakdown(spend)
                    } else {
                        budget(spend)
                    }
                }
            }
            .padding(.bottom, 120)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.bg)
        .blurPopup(item: $editing) { cat in
            CategoryBudgetSheet(category: cat)
        }
    }

    // MARK: chrome

    private var header: some View {
        HStack {
            Text("Insights")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Palette.ink)
            Spacer()
            if trip == nil {
                InsightsPeriodToggle(period: $period)
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 8)
    }

    private var modeToggle: some View {
        Picker("", selection: $mode) {
            Text("Breakdown").tag(InsightsMode.breakdown)
            Text("Budget").tag(InsightsMode.budget)
        }
        .pickerStyle(.segmented)
        .frame(maxWidth: 280)
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
    }

    // MARK: breakdown

    @ViewBuilder private func breakdown(_ spend: [CategorySpend]) -> some View {
        let total = totalSpent(spend)
        DonutChart(slices: donutSlices(from: spend), animationKey: "\(keyPrefix)breakdown\(period)") {
            spentCenter(total)
        }
        .padding(.top, sectionGap)

        if spend.isEmpty {
            Text(trip == nil ? "No spending \(period == .year ? "this year" : "this month")."
                             : "No spending on this trip yet.")
                .font(.system(size: 15))
                .foregroundStyle(Palette.ink40)
                .padding(.top, sectionGap)
        } else {
            SpendLegend(spend: spend, total: total, categories: categories)
                .padding(.horizontal, 18)
                .padding(.top, sectionGap)
        }
    }

    // MARK: budget

    @ViewBuilder private func budget(_ spend: [CategorySpend]) -> some View {
        if let trip {
            tripBudget(spend, budget: trip.budget)
        } else {
            dailyBudget(spend)
        }
    }

    /// Trip budget: general flavour against the trip budget. The legend is
    /// non-tappable, so CategoryBudgetSheet can't open in holiday mode.
    @ViewBuilder private func tripBudget(_ spend: [CategorySpend], budget: Decimal) -> some View {
        let summary = tripBudgetSummary(spend: spend, budget: budget)
        let key = "tripbudget\(summary.totalBudget)\(summary.spentBudgeted)"

        // No budget: check totalBudget before isOver, so the trip never reads "OVER".
        if summary.totalBudget == 0 {
            DonutChart(slices: [], animationKey: key) { spentCenter(totalSpent(spend)) }
                .padding(.top, sectionGap)
            Text("No trip budget set.")
                .font(.system(size: 15))
                .foregroundStyle(Palette.ink40)
                .padding(.top, sectionGap)
        } else {
            DonutChart(slices: budgetDonutSlices(summary), animationKey: key) {
                budgetCenter(summary)
            }
            .padding(.top, sectionGap)
            Text(spentOfBudget(summary))
                .font(.system(size: 13.5))
                .foregroundStyle(Palette.ink40)
                .padding(.top, sectionGap)
                .padding(.bottom, 6)
            BudgetLegend(summary: summary, flavour: .general, categories: categories)
                .padding(.horizontal, 18)
        }
    }

    @ViewBuilder private func dailyBudget(_ spend: [CategorySpend]) -> some View {
        let summary = budgetSummary(spend: spend, categories: categories,
                                    mode: budgetFlavour, generalBudget: generalBudget,
                                    period: period)
        let key = "budget\(period)\(budgetFlavour)\(summary.totalBudget)\(summary.spentBudgeted)"

        DonutChart(slices: budgetDonutSlices(summary), animationKey: key) {
            budgetCenter(summary)
        }
        .padding(.top, sectionGap)

        if summary.totalBudget == 0 {
            Text("Set a budget to track your progress.")
                .font(.system(size: 15))
                .foregroundStyle(Palette.ink40)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)
                .padding(.top, sectionGap)
            if budgetFlavour == .category && !summary.rows.isEmpty {
                BudgetLegend(summary: summary, flavour: budgetFlavour, onEdit: edit, categories: categories)
                    .padding(.horizontal, 18)
                    .padding(.top, 18)
            }
        } else {
            Text(spentOfBudget(summary))
                .font(.system(size: 13.5))
                .foregroundStyle(Palette.ink40)
                .padding(.top, sectionGap)
                .padding(.bottom, 6)
            BudgetLegend(summary: summary, flavour: budgetFlavour, onEdit: edit, categories: categories)
                .padding(.horizontal, 18)
        }
    }

    private var keyPrefix: String { trip == nil ? "" : "trip" }

    private func spentCenter(_ total: Decimal) -> some View {
        VStack(spacing: 3) {
            Text("SPENT")
                .font(.system(size: 12, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(Palette.ink40)
            Text(formattedMoney(total, currencyCode: currencyCode))
                .font(.system(size: 30, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
    }

    private func budgetCenter(_ s: BudgetSummary) -> some View {
        let remaining = s.remaining < 0 ? -s.remaining : s.remaining
        return VStack(spacing: 3) {
            Text(s.isOver ? "OVER" : "LEFT")
                .font(.system(size: 12, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(Palette.ink40)
            Text(formattedMoney(remaining, currencyCode: currencyCode))
                .font(.system(size: 30, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text("of \(formattedMoney(s.totalBudget, currencyCode: currencyCode))")
                .font(.system(size: 12.5))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(Palette.ink40)
        }
    }

    private func spentOfBudget(_ s: BudgetSummary) -> String {
        let spent = formattedMoney(s.spentBudgeted, currencyCode: currencyCode)
        let total = formattedMoney(s.totalBudget, currencyCode: currencyCode)
        return "\(spent) spent of \(total) budget"
    }

    private func edit(_ row: CategoryBudgetProgress) {
        editing = categories.first { $0.name == row.name }
    }
}

#if DEBUG
#Preview("Breakdown") { InsightsView(transactions: SampleData.transactions()) }
#Preview("Empty") { InsightsView(transactions: []) }
#Preview("Trip, budget") {
    InsightsView(transactions: SampleData.transactions(),
                 trip: TripContext(name: "Japan", currencyCode: "JPY", budget: 150_000))
        .environment(\.holidayCurrencyCode, "JPY")
}
#Preview("Trip, no budget") {
    InsightsView(transactions: SampleData.transactions(),
                 trip: TripContext(name: "Japan", currencyCode: "JPY", budget: 0))
        .environment(\.holidayCurrencyCode, "JPY")
}
#endif
