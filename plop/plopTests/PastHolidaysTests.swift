import XCTest
@testable import plop

final class PastHolidaysTests: XCTestCase {

    private var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }
    private let en = Locale(identifier: "en_US")
    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        utc.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    func test_pastHolidays_endedOnly_newestEndFirst() {
        let a = Holiday(name: "A", currencyCode: "JPY"); a.endDate = day(2026, 1, 10)
        let b = Holiday(name: "B", currencyCode: "JPY"); b.endDate = day(2026, 5, 10)
        let active = Holiday(name: "C", currencyCode: "JPY")
        XCTAssertEqual(pastHolidays([a, active, b]).map(\.name), ["B", "A"])
    }

    func test_dateSpan_range() {
        XCTAssertEqual(holidayDateSpan(start: day(2026, 3, 1), end: day(2026, 3, 14),
                                       calendar: utc, locale: en),
                       "Mar 1, 2026 – Mar 14, 2026")
    }

    func test_dateSpan_sameDay_singleDate() {
        XCTAssertEqual(holidayDateSpan(start: day(2026, 3, 1), end: day(2026, 3, 1),
                                       calendar: utc, locale: en),
                       "Mar 1, 2026")
    }
}
