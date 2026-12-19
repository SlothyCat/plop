import SwiftUI
import SwiftData

/// Ended holidays, most recently ended first, pushed from Settings. Each row opens the
/// trip read-only; a swipe offers delete behind a confirmation (the trip's transactions go too).
struct PastHolidaysView: View {
    @Query private var holidays: [Holiday]
    @Environment(\.modelContext) private var modelContext
    @State private var pendingDelete: Holiday?

    var body: some View {
        let past = pastHolidays(holidays)
        Group {
            if past.isEmpty {
                Text("No past holidays.")
                    .font(.system(size: 15))
                    .foregroundStyle(Palette.ink40)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(past) { holiday in
                    NavigationLink {
                        PastHolidayView(holiday: holiday)
                    } label: {
                        row(holiday)
                    }
                    .swipeActions {
                        Button("Delete") { pendingDelete = holiday }
                            .tint(Palette.danger)
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
        .background(Palette.bg)
        .navigationTitle("Past holidays")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Delete \(pendingDelete?.name ?? "holiday")?",
                            isPresented: Binding(get: { pendingDelete != nil },
                                                 set: { if !$0 { pendingDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Delete holiday", role: .destructive) { deletePending() }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("Its transactions are deleted too. This can't be undone.")
        }
    }

    private func row(_ holiday: Holiday) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(holiday.name)
                    .font(.system(size: 16.5, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Text(holidayDateSpan(start: holiday.startDate, end: holiday.endDate ?? holiday.startDate,
                                     calendar: .current))
                    .font(.system(size: 13.5))
                    .foregroundStyle(Palette.ink40)
            }
            Spacer(minLength: 8)
            Text(formattedMoney(totalSpent(tripSpend(holiday)), currencyCode: holiday.currencyCode))
                .font(.system(size: 15.5))
                .monospacedDigit()
                .foregroundStyle(Palette.ink60)
        }
    }

    private func deletePending() {
        guard let holiday = pendingDelete else { return }
        pendingDelete = nil
        HolidayActions.delete(holiday, in: modelContext)
        try? modelContext.save()
        Haptics.success()
    }
}

#if DEBUG
#Preview {
    NavigationStack { PastHolidaysView() }
        .modelContainer(for: [Holiday.self, Transaction.self, ExpenseCategory.self], inMemory: true)
}
#endif
