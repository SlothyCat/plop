import Foundation
import SwiftData

/// Ended holidays, most recently ended first.
func pastHolidays(_ holidays: [Holiday]) -> [Holiday] {
    holidays
        .filter { $0.endDate != nil }
        .sorted { ($0.endDate ?? .distantPast) > ($1.endDate ?? .distantPast) }
}

/// "Mar 1, 2026 – Mar 14, 2026", or a single date when the trip started and ended the same day.
func holidayDateSpan(start: Date, end: Date, calendar: Calendar, locale: Locale = .current) -> String {
    var style = Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale, calendar: calendar)
    style.timeZone = calendar.timeZone
    let first = start.formatted(style)
    if calendar.isDate(start, inSameDayAs: end) { return first }
    return "\(first) – \(end.formatted(style))"
}
