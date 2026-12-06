import SwiftUI
import SwiftData

/// Starts a holiday: trip name, the trip's currency (defaults to the daily one) and an
/// optional budget. Dismissing without starting leaves holiday mode off.
struct StartHolidaySheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.blurPopupClose) private var close
    @Environment(\.blurPopupMaxHeight) private var maxHeight
    @AppStorage(currencyCodeKey) private var dailyCurrency = deviceCurrencyCode()

    @State private var name = ""
    @State private var currency: String?
    @State private var budget = ""
    @State private var listHeight: CGFloat = 0

    private var selectedCurrency: String { currency ?? dailyCurrency }
    private var canStart: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// The currency list scrolls inside a cap so the name, budget and button stay visible.
    private var scrollCap: CGFloat {
        let ceiling = maxHeight.isFinite ? maxHeight * 0.32 : 100_000
        return listHeight == 0 ? ceiling : min(listHeight, ceiling)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            VStack(alignment: .leading, spacing: 8) {
                fieldLabel("Trip name")
                TextField("Trip name", text: $name)
                    .font(.system(size: 16)).foregroundStyle(Palette.ink)
                    .padding(.horizontal, 14).padding(.vertical, 12)
                    .background(Palette.field, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(Palette.ink12, lineWidth: 1))
            }
            .padding(.horizontal, 20)

            fieldLabel("Currency")
                .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 8)
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(currencyChoices, id: \.self) { code in
                        Button { currency = code } label: {
                            CurrencyRow(code: code, selected: code == selectedCurrency)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 4)
                .readHeight(into: $listHeight)
            }
            .frame(maxHeight: scrollCap)

            VStack(alignment: .leading, spacing: 8) {
                fieldLabel("Budget (optional)")
                HStack(spacing: 6) {
                    Text(currencySymbol(selectedCurrency))
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Palette.ink40)
                    TextField("No budget", text: $budget)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                }
                .padding(.vertical, 12).padding(.horizontal, 14)
                .background(Palette.field, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 13).stroke(Palette.ink12, lineWidth: 1))

                Button { start() } label: { Text("Start holiday") }
                    .buttonStyle(PopupPrimaryButton(enabled: canStart))
                    .disabled(!canStart)
                    .padding(.top, 12)
            }
            .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 20)
        }
        .dismissKeyboardOnTap()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Start a holiday")
                .font(.system(size: 24, weight: .bold)).foregroundStyle(Palette.ink)
            Text("Expenses you add go to this trip until you turn holiday mode off.")
                .font(.system(size: 15)).foregroundStyle(Palette.ink60)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 16)
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13.5, weight: .semibold))
            .foregroundStyle(Palette.ink60)
    }

    private func start() {
        do {
            try HolidayActions.start(name: name, currencyCode: selectedCurrency,
                                     budget: parseBudgetAmount(budget), in: modelContext)
            try? modelContext.save()
            Haptics.success()
        } catch {
            // .alreadyActive: the toggle already reflects the active trip. .emptyName
            // can't happen (the button is disabled). Either way, just close.
        }
        close()
    }
}

#if DEBUG
#Preview {
    StartHolidaySheet()
        .modelContainer(for: [Holiday.self, Transaction.self], inMemory: true)
}
#endif
