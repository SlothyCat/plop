import SwiftUI

extension EnvironmentValues {
    /// The active holiday's currency for Home, Insights and Entry; nil = daily currency.
    /// Settings never receives it, so it always shows daily settings.
    @Entry var holidayCurrencyCode: String?
}

/// The currency to display: the holiday's when one is active, else the daily one.
func displayCurrency(holiday: String?, daily: String) -> String {
    holiday ?? daily
}
