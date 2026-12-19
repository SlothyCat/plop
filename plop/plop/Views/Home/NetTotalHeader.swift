import SwiftUI

/// The centered "Net total" block: label + pill ("this month", "this trip") + large signed amount.
struct NetTotalHeader: View {
    let net: Decimal
    let pill: String
    @AppStorage(currencyCodeKey) private var dailyCurrency = deviceCurrencyCode()
    @Environment(\.holidayCurrencyCode) private var holidayCurrency
    private var currencyCode: String { displayCurrency(holiday: holidayCurrency, daily: dailyCurrency) }

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 8) {
                Text("Net total")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.ink60)
                Text(pill)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 3)
                    .background(Palette.card, in: Capsule())
                    .overlay(Capsule().stroke(Palette.ink12, lineWidth: 1))
            }
            (Text((net < 0 ? "-" : "") + currencySymbol(currencyCode))
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Palette.ink40)
             + Text(formattedAmountDigits(net, currencyCode: currencyCode))
                .font(.system(size: 56, weight: .semibold))
                .foregroundStyle(Palette.ink))
                .monospacedDigit()
        }
    }
}

#if DEBUG
#Preview {
    NetTotalHeader(net: Decimal(string: "513.73")!, pill: "this month")
        .padding()
        .background(Palette.bg)
}
#endif
