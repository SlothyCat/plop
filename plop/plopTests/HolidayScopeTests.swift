import XCTest
import SwiftData
@testable import plop

@MainActor
final class HolidayScopeTests: XCTestCase {
    private let cal = fixedCalendar()

    /// Inserts a transaction, optionally linked to `holiday`, and returns it.
    private func addTx(_ amount: Decimal, _ type: TransactionType = .expense,
                       date: Date = .now, category: ExpenseCategory? = nil,
                       holiday: Holiday? = nil, in ctx: ModelContext) -> Transaction {
        let tx = Transaction(amount: amount, type: type, date: date, category: category)
        ctx.insert(tx)
        tx.holiday = holiday
        return tx
    }

    func test_dailyScope_excludesHolidayTransactions() throws {
        let container = try makeInMemoryContainer()
        let ctx = container.mainContext
        let holiday = Holiday(name: "Japan", currencyCode: "JPY")
        ctx.insert(holiday)
        let a = addTx(1, in: ctx)
        let b = addTx(2, in: ctx)
        let trip = addTx(3, holiday: holiday, in: ctx)

        let daily = dailyScope([a, trip, b])

        XCTAssertEqual(daily.map(\.amount), [1, 2])
    }

    func test_tripSpend_includesTxDatedBeforeStart() throws {
        let container = try makeInMemoryContainer()
        let ctx = container.mainContext
        let holiday = Holiday(name: "Japan", currencyCode: "JPY",
                              startDate: makeDate(2026, 12, 20, calendar: cal))
        ctx.insert(holiday)
        _ = addTx(800, date: makeDate(2026, 11, 1, calendar: cal), holiday: holiday, in: ctx)
        try ctx.save()

        XCTAssertEqual(totalSpent(tripSpend(holiday)), 800)
    }

    func test_tripSpend_excludesIncome_andDailyTxs() throws {
        let container = try makeInMemoryContainer()
        let ctx = container.mainContext
        let food = ExpenseCategory(name: "Food", symbolName: "fork.knife", colorHex: "#FFEBCC")
        ctx.insert(food)
        let holiday = Holiday(name: "Japan", currencyCode: "JPY")
        ctx.insert(holiday)
        _ = addTx(100, category: food, holiday: holiday, in: ctx)
        _ = addTx(40, .income, holiday: holiday, in: ctx)
        _ = addTx(999, category: food, in: ctx)
        try ctx.save()

        let spend = tripSpend(holiday)

        XCTAssertEqual(spend.map(\.name), ["Food"])
        XCTAssertEqual(spend.first?.amount, 100)
    }

    func test_tripBudgetSummary_withBudget() throws {
        let container = try makeInMemoryContainer()
        let ctx = container.mainContext
        let holiday = Holiday(name: "Japan", currencyCode: "JPY", budget: 1000)
        ctx.insert(holiday)
        _ = addTx(300, holiday: holiday, in: ctx)
        _ = addTx(450, holiday: holiday, in: ctx)
        try ctx.save()

        let summary = tripBudgetSummary(holiday)

        XCTAssertEqual(summary.totalBudget, 1000)
        XCTAssertEqual(summary.spentBudgeted, 750)
        XCTAssertEqual(summary.remaining, 250)
        XCTAssertFalse(summary.isOver)
    }

    func test_tripBudgetSummary_noBudget() throws {
        let container = try makeInMemoryContainer()
        let ctx = container.mainContext
        let holiday = Holiday(name: "Japan", currencyCode: "JPY")
        ctx.insert(holiday)
        _ = addTx(300, holiday: holiday, in: ctx)
        try ctx.save()

        XCTAssertEqual(tripBudgetSummary(holiday).totalBudget, 0)
    }
}
