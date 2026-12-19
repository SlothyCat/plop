import XCTest
import SwiftData
@testable import plop

@MainActor
final class HolidayModelTests: XCTestCase {
    func test_init_defaults() {
        let holiday = Holiday(name: "Japan", currencyCode: "JPY")
        XCTAssertEqual(holiday.budget, 0)
        XCTAssertNil(holiday.endDate)
        XCTAssertTrue(holiday.isActive)
        XCTAssertTrue(holiday.transactions.isEmpty)
    }

    func test_transactionHoliday_defaultsNil() {
        let tx = Transaction(amount: 5, type: .expense, date: .now)
        XCTAssertNil(tx.holiday)
    }

    func test_linkingTransaction_appearsInHolidayTransactions() throws {
        let container = try makeInMemoryContainer()
        let ctx = container.mainContext
        let holiday = Holiday(name: "Japan", currencyCode: "JPY")
        let tx = Transaction(amount: 5, type: .expense, date: .now)
        ctx.insert(holiday)
        ctx.insert(tx)
        tx.holiday = holiday
        try ctx.save()

        XCTAssertEqual(holiday.transactions.count, 1)
    }

    func test_deleteHoliday_cascadesItsTransactions_keepsDaily() throws {
        let container = try makeInMemoryContainer()
        let ctx = container.mainContext
        let holiday = Holiday(name: "Japan", currencyCode: "JPY")
        let tripTx = Transaction(amount: 5, type: .expense, date: .now, note: "trip")
        let dailyTx = Transaction(amount: 7, type: .expense, date: .now, note: "daily")
        ctx.insert(holiday)
        ctx.insert(tripTx)
        ctx.insert(dailyTx)
        tripTx.holiday = holiday
        try ctx.save()

        ctx.delete(holiday)
        try ctx.save()

        let remaining = try ctx.fetch(FetchDescriptor<Transaction>())
        XCTAssertEqual(remaining.map(\.note), ["daily"])
    }
}
