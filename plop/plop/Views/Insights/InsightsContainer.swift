import SwiftUI
import SwiftData

/// Reads transactions, categories, and the budget settings from SwiftData /
/// @AppStorage and feeds the presentational InsightsView.
struct InsightsContainer: View {
    var holiday: Holiday?
    @Query private var transactions: [Transaction]
    @Query(sort: \ExpenseCategory.name) private var categories: [ExpenseCategory]
    @AppStorage(budgetModeKey) private var budgetModeRaw = BudgetMode.category.rawValue
    @AppStorage(generalBudgetKey) private var generalBudget = ""

    var body: some View {
        InsightsView(transactions: scope(transactions, to: holiday),
                     categories: categories,
                     budgetFlavour: BudgetMode(rawValue: budgetModeRaw) ?? .category,
                     generalBudget: generalBudget,
                     trip: holiday.map(TripContext.init))
    }
}

#if DEBUG
#Preview {
    InsightsContainer().modelContainer(SampleData.previewContainer())
}
#endif
