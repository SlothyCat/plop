import SwiftUI
import UIKit

/// One currency choice: flag tile, code, display name, and a check when selected.
/// Shared by the daily Currency popup and the Start-a-holiday sheet.
struct CurrencyRow: View {
    let code: String
    let selected: Bool

    var body: some View {
        HStack(spacing: 13) {
            flag
                .frame(width: 38, height: 38)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.ink12, lineWidth: 1))
            VStack(alignment: .leading, spacing: 1) {
                Text(code)
                    .font(.system(size: 17, weight: .semibold)).foregroundStyle(Palette.ink)
                Text(currencyDisplayName(code))
                    .font(.system(size: 13.5)).foregroundStyle(Palette.ink40).lineLimit(1)
            }
            Spacer()
            if selected {
                Image(systemName: "checkmark")
                    .font(.system(size: 16, weight: .semibold)).foregroundStyle(Palette.ink)
            }
        }
        .padding(12)
        .background(selected ? Palette.accent : Palette.card,
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16)
            .stroke(selected ? Color.clear : Palette.ink12, lineWidth: 1))
        .contentShape(Rectangle())
    }

    @ViewBuilder private var flag: some View {
        if UIImage(named: currencyFlagAsset(code)) != nil {
            Image(currencyFlagAsset(code)).resizable().scaledToFill()
        } else {
            Text(currencySymbol(code))
                .font(.system(size: 15, weight: .bold)).foregroundStyle(Palette.tileInk)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Palette.card)
        }
    }
}

#if DEBUG
#Preview {
    VStack {
        CurrencyRow(code: "USD", selected: true)
        CurrencyRow(code: "JPY", selected: false)
    }
    .padding()
    .background(Palette.bg)
}
#endif
