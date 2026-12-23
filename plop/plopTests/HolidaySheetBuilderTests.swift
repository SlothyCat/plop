import XCTest
@testable import plop

final class HolidaySheetBuilderTests: XCTestCase {

    private var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }
    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        utc.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }
    private func cat(_ name: String, budget: Decimal = 0) -> ExpenseCategory {
        ExpenseCategory(name: name, symbolName: "tag", colorHex: "#FFEBCC", budget: budget)
    }
    private func tx(_ amount: Decimal, _ type: TransactionType, _ date: Date,
                    note: String = "", category: ExpenseCategory? = nil) -> Transaction {
        Transaction(amount: amount, type: type, date: date, note: note, category: category)
    }

    private lazy var defaultEnd = day(2026, 3, 14)

    private func build(_ txs: [Transaction], budget: Decimal, end: Date?? = .none) -> HolidaySheet? {
        let endDate: Date? = end ?? defaultEnd
        return buildHolidaySheet(trip: TripContext(name: "Japan", currencyCode: "JPY", budget: budget),
                                 startDate: day(2026, 3, 1), endDate: endDate,
                                 transactions: txs, calendar: utc)
    }

    func test_spreadsheetName_includesStartDate() {
        XCTAssertEqual(holidaySpreadsheetName(name: "Japan", startDate: day(2026, 3, 1), calendar: utc),
                       "plop holiday – Japan (2026-03-01)")
        XCTAssertNotEqual(holidaySpreadsheetName(name: "Japan", startDate: day(2026, 3, 1), calendar: utc),
                          holidaySpreadsheetName(name: "Japan", startDate: day(2027, 3, 1), calendar: utc))
    }

    func test_spreadsheetName_sameWhateverDeviceTimeZone() {
        var tokyo = Calendar(identifier: .gregorian)
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let lateEvening = utc.date(from: DateComponents(year: 2026, month: 3, day: 1, hour: 20))!
        XCTAssertEqual(holidaySpreadsheetName(name: "Japan", startDate: lateEvening, calendar: tokyo),
                       holidaySpreadsheetName(name: "Japan", startDate: lateEvening, calendar: utc))
    }

    func test_noTransactions_returnsNil() {
        XCTAssertNil(build([], budget: 0))
    }

    func test_summary_withBudget() {
        let food = cat("Food")
        let s = build([tx(84200, .expense, day(2026, 3, 2), category: food)], budget: 150000,
                      end: day(2026, 3, 14))!
        XCTAssertEqual(s.tabTitle, "Trip")
        XCTAssertEqual(s.spreadsheetName, "plop holiday – Japan (2026-03-01)")
        XCTAssertEqual(Array(s.values.prefix(9)), [
            ["Japan"], ["Start", "2026-03-01"], ["End", "2026-03-14"],
            ["Total expense", "84200"], ["Total income", "0"], ["Net", "-84200"],
            ["Trip budget", "150000"], ["Budget left", "65800"], []
        ])
    }

    func test_summary_noBudget_omitsBudgetRows_activeHasBlankEnd() {
        let s = build([tx(10, .expense, day(2026, 3, 2))], budget: 0, end: .some(nil))!
        XCTAssertEqual(s.values[2], ["End", ""])
        XCTAssertFalse(s.values.contains { $0.first == "Trip budget" })
        XCTAssertEqual(s.values[6], [])
    }

    func test_categoryBlock_spentOnly_sortedDesc() {
        let food = cat("Food", budget: 400), rail = cat("Rail")
        let v = build([tx(50, .expense, day(2026, 3, 2), category: food),
                       tx(120, .expense, day(2026, 3, 3), category: rail)], budget: 0)!.values
        let h = v.firstIndex(of: ["Category", "Spent"])!
        XCTAssertEqual(v[h - 1], ["Spending by category"])
        XCTAssertEqual(v[h + 1], ["Rail", "120"])
        XCTAssertEqual(v[h + 2], ["Food", "50"])
    }

    func test_income_inTotalsAndRows_notInCategories() {
        let v = build([tx(100, .expense, day(2026, 3, 2)),
                       tx(30, .income, day(2026, 3, 3), note: "Refund")], budget: 0)!.values
        XCTAssertEqual(v[4], ["Total income", "30"])
        XCTAssertEqual(v[5], ["Net", "-70"])
        let h = v.firstIndex(of: ["Category", "Spent"])!
        XCTAssertEqual(v[h + 1], ["Uncategorized", "100"])
        XCTAssertEqual(v[h + 2], [])
        let t = v.firstIndex(of: ["Date", "Category", "Note", "Type", "Amount (JPY)"])!
        XCTAssertEqual(v[t - 1], ["Transactions"])
        XCTAssertEqual(v[t + 1], ["2026-03-03", "Uncategorized", "Refund", "Income", "30"])
        XCTAssertEqual(v[t + 2], ["2026-03-02", "Uncategorized", "", "Expense", "100"])
    }

    func test_transactionBeforeStartDate_stillIncluded() {
        let v = build([tx(90000, .expense, day(2026, 1, 15), note: "Flight")], budget: 0)!.values
        XCTAssertTrue(v.contains(["2026-01-15", "Uncategorized", "Flight", "Expense", "90000"]))
    }
}
