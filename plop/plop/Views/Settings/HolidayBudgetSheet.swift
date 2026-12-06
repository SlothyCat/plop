import SwiftUI
import SwiftData

/// Edits the active trip's budget. The trip currency is fixed once started.
struct HolidayBudgetSheet: View {
    let holiday: Holiday

    @Environment(\.modelContext) private var modelContext
    @Environment(\.blurPopupClose) private var close
    @State private var field = ""

    var body: some View {
        VStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text(holiday.name)
                    .font(.system(size: 24, weight: .bold)).foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Text("Currency: \(holiday.currencyCode) · fixed for this trip")
                    .font(.system(size: 15)).foregroundStyle(Palette.ink60)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                Text(currencySymbol(holiday.currencyCode))
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Palette.ink40)
                TextField("No budget", text: $field)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Palette.ink)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .background(Palette.field, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Palette.ink12, lineWidth: 1))

            Button { save() } label: { Text("Save") }
                .buttonStyle(PopupPrimaryButton())
        }
        .padding(20)
        .padding(.top, 2)
        .dismissKeyboardOnTap()
        .onAppear { field = formatBudgetAmount(holiday.budget) }
    }

    private func save() {
        HolidayActions.updateBudget(holiday, to: parseBudgetAmount(field))
        try? modelContext.save()
        Haptics.success()
        close()
    }
}

#if DEBUG
#Preview {
    HolidayBudgetSheet(holiday: Holiday(name: "Japan", currencyCode: "JPY", budget: 150_000))
        .modelContainer(for: [Holiday.self, Transaction.self], inMemory: true)
}
#endif
