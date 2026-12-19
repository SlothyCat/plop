import Foundation
import SwiftData

enum HolidayError: Error, Equatable {
    case alreadyActive
    case emptyName
}

/// The single locus for holiday mutations and lookups. At most one holiday is
/// active (`endDate == nil`) at a time; that holiday is what "holiday mode on" means.
enum HolidayActions {
    @discardableResult
    static func start(name: String, currencyCode: String, budget: Decimal,
                      now: Date = .now, in context: ModelContext) throws -> Holiday {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw HolidayError.emptyName }
        guard active(in: context) == nil else { throw HolidayError.alreadyActive }

        let holiday = Holiday(name: trimmed, currencyCode: currencyCode,
                              budget: max(budget, 0), startDate: now)
        context.insert(holiday)
        return holiday
    }

    /// Ends the holiday. A no-op if it has already ended, so a double tap keeps the first end date.
    static func end(_ holiday: Holiday, now: Date = .now) {
        guard holiday.endDate == nil else { return }
        holiday.endDate = now
    }

    static func active(in context: ModelContext) -> Holiday? {
        all(in: context).first { $0.endDate == nil }
    }

    /// Ended holidays, most recently ended first.
    static func past(in context: ModelContext) -> [Holiday] {
        all(in: context)
            .filter { $0.endDate != nil }
            .sorted { ($0.endDate ?? .distantPast) > ($1.endDate ?? .distantPast) }
    }

    static func updateBudget(_ holiday: Holiday, to budget: Decimal) {
        holiday.budget = max(budget, 0)
    }

    /// Deletes the holiday and (via cascade) its transactions.
    static func delete(_ holiday: Holiday, in context: ModelContext) {
        context.delete(holiday)
    }

    // In-memory filtering: holiday counts are tiny, and it sidesteps #Predicate
    // quirks with optional Date comparisons.
    private static func all(in context: ModelContext) -> [Holiday] {
        (try? context.fetch(FetchDescriptor<Holiday>())) ?? []
    }
}
