import SwiftUI

/// Picks the app-wide display currency (no conversion). Matches the handoff Currency popup.
struct CurrencyView: View {
    @AppStorage(currencyCodeKey) private var currencyCode = deviceCurrencyCode()
    @Environment(\.blurPopupClose) private var close
    @Environment(\.blurPopupMaxHeight) private var maxHeight
    @State private var listHeight: CGFloat = 0

    private var scrollCap: CGFloat {
        let ceiling = maxHeight.isFinite ? maxHeight * 0.7 : 100_000
        return listHeight == 0 ? ceiling : min(listHeight, ceiling)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(currencyChoices, id: \.self) { code in
                        Button {
                            if code != currencyCode { Haptics.success() }
                            currencyCode = code
                        } label: { CurrencyRow(code: code, selected: code == currencyCode) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 4)
                .readHeight(into: $listHeight)
            }
            .frame(maxHeight: scrollCap)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Currency")
                .font(.system(size: 24, weight: .bold)).foregroundStyle(Palette.ink)
            Text("Pick the currency symbol used across the app. Amounts aren't converted.")
                .font(.system(size: 15)).foregroundStyle(Palette.ink60)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 12)
    }
}

#if DEBUG
#Preview { CurrencyView() }
#endif
