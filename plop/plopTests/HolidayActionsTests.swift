import XCTest
import SwiftData
@testable import plop

@MainActor
final class HolidayActionsTests: XCTestCase {
    func test_start_createsActiveHoliday() throws {
        let container = try makeInMemoryContainer()
        let ctx = container.mainContext
        let holiday = try HolidayActions.start(name: "  Japan  ", currencyCode: "JPY",
                                               budget: 150000, in: ctx)
        XCTAssertEqual(holiday.name, "Japan")
        XCTAssertEqual(holiday.currencyCode, "JPY")
        XCTAssertEqual(holiday.budget, 150000)
        XCTAssertIdentical(HolidayActions.active(in: ctx), holiday)
    }

    func test_start_whenActive_throwsAlreadyActive() throws {
        let container = try makeInMemoryContainer()
        let ctx = container.mainContext
        try HolidayActions.start(name: "Japan", currencyCode: "JPY", budget: 0, in: ctx)

        XCTAssertThrowsError(
            try HolidayActions.start(name: "Korea", currencyCode: "KRW", budget: 0, in: ctx)
        ) { XCTAssertEqual($0 as? HolidayError, .alreadyActive) }
        XCTAssertEqual(try ctx.fetch(FetchDescriptor<Holiday>()).count, 1)
    }

    func test_start_blankName_throwsEmptyName() throws {
        let container = try makeInMemoryContainer()
        let ctx = container.mainContext

        XCTAssertThrowsError(
            try HolidayActions.start(name: "   ", currencyCode: "JPY", budget: 0, in: ctx)
        ) { XCTAssertEqual($0 as? HolidayError, .emptyName) }
        XCTAssertEqual(try ctx.fetch(FetchDescriptor<Holiday>()).count, 0)
    }

    func test_start_negativeBudget_clampsToZero() throws {
        let container = try makeInMemoryContainer()
        let holiday = try HolidayActions.start(name: "Japan", currencyCode: "JPY",
                                               budget: -5, in: container.mainContext)
        XCTAssertEqual(holiday.budget, 0)
    }

    func test_end_setsEndDate_andClearsActive() throws {
        let container = try makeInMemoryContainer()
        let ctx = container.mainContext
        let holiday = try HolidayActions.start(name: "Japan", currencyCode: "JPY", budget: 0, in: ctx)
        let endDate = Date(timeIntervalSince1970: 1_800_000_000)

        HolidayActions.end(holiday, now: endDate)

        XCTAssertEqual(holiday.endDate, endDate)
        XCTAssertNil(HolidayActions.active(in: ctx))
    }

    func test_end_alreadyEnded_keepsOriginalEndDate() throws {
        let container = try makeInMemoryContainer()
        let holiday = try HolidayActions.start(name: "Japan", currencyCode: "JPY", budget: 0,
                                               in: container.mainContext)
        let first = Date(timeIntervalSince1970: 1_800_000_000)
        let second = Date(timeIntervalSince1970: 1_800_086_400)

        HolidayActions.end(holiday, now: first)
        HolidayActions.end(holiday, now: second)

        XCTAssertEqual(holiday.endDate, first)
    }

    func test_startAfterEnd_succeeds() throws {
        let container = try makeInMemoryContainer()
        let ctx = container.mainContext
        let first = try HolidayActions.start(name: "Japan", currencyCode: "JPY", budget: 0, in: ctx)
        HolidayActions.end(first)

        let second = try HolidayActions.start(name: "Korea", currencyCode: "KRW", budget: 0, in: ctx)

        XCTAssertIdentical(HolidayActions.active(in: ctx), second)
    }

    func test_past_returnsEndedNewestFirst_excludesActive() throws {
        let container = try makeInMemoryContainer()
        let ctx = container.mainContext
        let older = try HolidayActions.start(name: "Older", currencyCode: "JPY", budget: 0, in: ctx)
        HolidayActions.end(older, now: Date(timeIntervalSince1970: 1_000))
        let newer = try HolidayActions.start(name: "Newer", currencyCode: "JPY", budget: 0, in: ctx)
        HolidayActions.end(newer, now: Date(timeIntervalSince1970: 2_000))
        try HolidayActions.start(name: "Current", currencyCode: "JPY", budget: 0, in: ctx)

        XCTAssertEqual(HolidayActions.past(in: ctx).map(\.name), ["Newer", "Older"])
    }

    func test_updateBudget_setsValue() throws {
        let container = try makeInMemoryContainer()
        let holiday = try HolidayActions.start(name: "Japan", currencyCode: "JPY",
                                               budget: 100, in: container.mainContext)
        HolidayActions.updateBudget(holiday, to: 250)
        XCTAssertEqual(holiday.budget, 250)
    }
}
