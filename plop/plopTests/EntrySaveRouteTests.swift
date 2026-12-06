import XCTest
import SwiftData
@testable import plop

@MainActor
final class EntrySaveRouteTests: XCTestCase {
    private let date = Date(timeIntervalSince1970: 1_800_000_000)

    func test_route_editing_isUpdate() {
        let draft = TransactionDraft(amount: 5, type: .expense, date: date, recurrence: .monthly)
        XCTAssertEqual(entrySaveRoute(for: draft, isEditing: true), .update)
    }

    func test_route_dailyWithRecurrence_isCreateRecurring() {
        let draft = TransactionDraft(amount: 5, type: .expense, date: date, recurrence: .monthly)
        XCTAssertEqual(entrySaveRoute(for: draft, isEditing: false), .createRecurring)
    }

    func test_route_dailyNoRecurrence_isAdd() {
        let draft = TransactionDraft(amount: 5, type: .expense, date: date)
        XCTAssertEqual(entrySaveRoute(for: draft, isEditing: false), .add)
    }

    func test_route_holidayDraftWithRecurrence_isPlainAdd() throws {
        let container = try makeInMemoryContainer()
        let holiday = try HolidayActions.start(name: "Japan", currencyCode: "JPY", budget: 0,
                                               in: container.mainContext)
        let draft = TransactionDraft(amount: 5, type: .expense, date: date,
                                     recurrence: .weekly, holiday: holiday)
        XCTAssertEqual(entrySaveRoute(for: draft, isEditing: false), .add)
    }
}
