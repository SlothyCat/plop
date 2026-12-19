import Foundation
import SwiftData

/// A trip tracked separately from daily spending (see docs/holiday-mode/design.md).
/// Transactions join a holiday via `Transaction.holiday`; the one holiday with
/// `endDate == nil` is active and drives holiday mode.
@Model
final class Holiday {
    var name: String
    var currencyCode: String
    var budget: Decimal = 0       // 0 = no budget (no optional Decimal in SwiftData)
    var startDate: Date
    var endDate: Date?            // nil = active
    var createdAt: Date

    // Declared on this side only; SwiftData infers `Transaction.holiday` as the inverse.
    @Relationship(deleteRule: .cascade)
    var transactions: [Transaction] = []

    init(name: String, currencyCode: String, budget: Decimal = 0, startDate: Date = .now) {
        self.name = name
        self.currencyCode = currencyCode
        self.budget = budget
        self.startDate = startDate
        self.endDate = nil
        self.createdAt = .now
    }

    var isActive: Bool { endDate == nil }
}
