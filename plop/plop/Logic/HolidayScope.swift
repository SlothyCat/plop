import Foundation

/// Daily transactions only (holiday == nil). Every daily surface (Home, Insights,
/// budget, export) goes through this so holiday spending never leaks into it.
func dailyScope(_ txs: [Transaction]) -> [Transaction] {
    txs.filter { $0.holiday == nil }
}

/// A holiday's expenses per category over the whole trip. Membership is by
/// relationship, so transactions dated before `startDate` still count.
func tripSpend(_ holiday: Holiday) -> [CategorySpend] {
    spendByCategory(holiday.transactions, in: Date.distantPast...Date.distantFuture)
}

/// Trip budget view-model: the general-flavour shape against `holiday.budget`,
/// with no period scaling. `totalBudget == 0` means the trip has no budget.
func tripBudgetSummary(_ holiday: Holiday) -> BudgetSummary {
    let spend = tripSpend(holiday)
    let rows = spend.map {
        CategoryBudgetProgress(id: $0.id, name: $0.name, colorHex: $0.colorHex,
                               spent: $0.amount, budget: 0)
    }
    return BudgetSummary(rows: rows, donutRows: rows,
                         totalBudget: holiday.budget,
                         spentBudgeted: totalSpent(spend))
}
