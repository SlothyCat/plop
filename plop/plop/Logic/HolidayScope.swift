import Foundation
import SwiftData

/// Every date: trip views aren't period-filtered.
let allTimeRange: ClosedRange<Date> = Date.distantPast...Date.distantFuture

/// Value handed to presentational views; built from the active Holiday.
struct TripContext: Equatable {
    let name: String
    let currencyCode: String
    let budget: Decimal

    init(_ holiday: Holiday) {
        self.init(name: holiday.name, currencyCode: holiday.currencyCode, budget: holiday.budget)
    }

    init(name: String, currencyCode: String, budget: Decimal) {
        self.name = name
        self.currencyCode = currencyCode
        self.budget = budget
    }
}

/// Daily transactions only (holiday == nil). Every daily surface (Home, Insights,
/// budget, export) goes through this so holiday spending never leaks into it.
func dailyScope(_ txs: [Transaction]) -> [Transaction] {
    txs.filter { $0.holiday == nil }
}

/// nil → the daily scope; otherwise only that holiday's transactions, matched by
/// persistentModelID so a live @Query result filters correctly before a save.
func scope(_ txs: [Transaction], to holiday: Holiday?) -> [Transaction] {
    guard let holiday else { return dailyScope(txs) }
    let id = holiday.persistentModelID
    return txs.filter { $0.holiday?.persistentModelID == id }
}

/// A holiday's expenses per category over the whole trip. Membership is by
/// relationship, so transactions dated before `startDate` still count.
func tripSpend(_ holiday: Holiday) -> [CategorySpend] {
    spendByCategory(holiday.transactions, in: allTimeRange)
}

/// Trip budget view-model: the general-flavour shape against `holiday.budget`,
/// with no period scaling. `totalBudget == 0` means the trip has no budget.
func tripBudgetSummary(_ holiday: Holiday) -> BudgetSummary {
    tripBudgetSummary(spend: tripSpend(holiday), budget: holiday.budget)
}

/// General-flavour summary of `spend` against a trip budget (no period scaling).
func tripBudgetSummary(spend: [CategorySpend], budget: Decimal) -> BudgetSummary {
    let rows = spend.map {
        CategoryBudgetProgress(id: $0.id, name: $0.name, colorHex: $0.colorHex,
                               spent: $0.amount, budget: 0)
    }
    return BudgetSummary(rows: rows, donutRows: rows,
                         totalBudget: budget,
                         spentBudgeted: totalSpent(spend))
}

/// Banner caption, e.g. "¥84,200 of ¥150,000"; nil when the trip has no budget.
func holidayBannerCaption(spent: Decimal, budget: Decimal, currencyCode: String) -> String? {
    guard budget != 0 else { return nil }
    return formattedMoney(spent, currencyCode: currencyCode) + " of "
        + formattedMoney(budget, currencyCode: currencyCode)
}
