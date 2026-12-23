import Foundation
import SwiftData

/// A holiday's export: its own spreadsheet with a single tab (see docs/holiday-mode/design.md).
struct HolidaySheet: Equatable {
    static let tabTitle = "Trip"

    let spreadsheetName: String
    let tabTitle: String
    let values: [[String]]
}

/// `plop holiday – <name> (<start yyyy-MM-dd>)`; the start date keeps same-named trips apart.
/// The date is always UTC, not `calendar`'s zone: the name is the spreadsheet's identity in
/// Drive, and a traveller's device zone changes mid-trip (a local date would rename the file).
func holidaySpreadsheetName(name: String, startDate: Date, calendar: Calendar) -> String {
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC") ?? calendar.timeZone
    return "plop holiday – \(name) (\(sheetDate(startDate, calendar: utc)))"
}

/// The whole trip as one matrix, or nil when it has no transactions. Membership is by
/// relationship, so every passed transaction is included whatever its date. Only the
/// trip budget total appears (omitted when 0), never per-category budgets. Pure.
func buildHolidaySheet(trip: TripContext, startDate: Date, endDate: Date?,
                       transactions: [Transaction], calendar: Calendar) -> HolidaySheet? {
    guard !transactions.isEmpty else { return nil }

    let totalExpense = transactions.filter { $0.type == .expense }.reduce(Decimal(0)) { $0 + $1.amount }
    let totalIncome = transactions.filter { $0.type == .income }.reduce(Decimal(0)) { $0 + $1.amount }

    var rows: [[String]] = [
        [trip.name],
        ["Start", sheetDate(startDate, calendar: calendar)],
        ["End", endDate.map { sheetDate($0, calendar: calendar) } ?? ""],
        ["Total expense", sheetNumber(totalExpense)],
        ["Total income", sheetNumber(totalIncome)],
        ["Net", sheetNumber(totalIncome - totalExpense)]
    ]
    if trip.budget > 0 {
        rows.append(["Trip budget", sheetNumber(trip.budget)])
        rows.append(["Budget left", sheetNumber(trip.budget - totalExpense)])
    }

    rows.append([])
    rows.append(["Spending by category"])
    rows.append(["Category", "Spent"])
    rows.append(contentsOf: categorySpentRows(transactions).map { [$0.name, sheetNumber($0.spent)] })

    rows.append([])
    rows.append(["Transactions"])
    rows.append(["Date", "Category", "Note", "Type", "Amount (\(trip.currencyCode))"])
    rows.append(contentsOf: transactionRows(transactions, calendar: calendar))

    return HolidaySheet(spreadsheetName: holidaySpreadsheetName(name: trip.name, startDate: startDate,
                                                                calendar: calendar),
                        tabTitle: HolidaySheet.tabTitle,
                        values: rows)
}

func buildHolidaySheet(_ holiday: Holiday, calendar: Calendar = .current) -> HolidaySheet? {
    buildHolidaySheet(trip: TripContext(holiday), startDate: holiday.startDate, endDate: holiday.endDate,
                      transactions: holiday.transactions, calendar: calendar)
}
