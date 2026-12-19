import SwiftUI
import SwiftData

/// Settings' holiday mode switch. The toggle reflects data (an active holiday exists)
/// and never writes state itself: turning it on asks to start a trip, turning it off
/// asks to end it. Tapping the label while on edits the trip budget; while off, it starts one.
struct HolidayModeRow: View {
    let active: Holiday?
    var onStart: () -> Void = {}
    var onEnd: () -> Void = {}
    var onEditBudget: () -> Void = {}

    var body: some View {
        HStack(spacing: 13) {
            // Not .disabled when off: that greys the row out. Off, the label starts a trip.
            Button { active != nil ? onEditBudget() : onStart() } label: { label }
                .buttonStyle(.plain)
            Spacer(minLength: 8)
            Toggle("Holiday mode", isOn: Binding(
                get: { active != nil },
                set: { $0 ? onStart() : onEnd() }
            ))
            .labelsHidden()
        }
    }

    private var label: some View {
        HStack(spacing: 13) {
            Image(systemName: "airplane")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Palette.tileInk)
                .frame(width: 30, height: 30)
                .background(Palette.accent, in: RoundedRectangle(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 1) {
                Text("Holiday mode")
                    .font(.system(size: 16.5, weight: .medium))
                    .foregroundStyle(Palette.ink)
                if let active {
                    Text(active.name)
                        .font(.system(size: 13.5))
                        .foregroundStyle(Palette.ink40)
                        .lineLimit(1)
                }
            }
        }
        .contentShape(Rectangle())
    }
}

#if DEBUG
#Preview("Off") {
    List { HolidayModeRow(active: nil) }
        .tint(Palette.accent)
}

#Preview("On") {
    List { HolidayModeRow(active: Holiday(name: "Japan", currencyCode: "JPY", budget: 150_000)) }
        .tint(Palette.accent)
        .modelContainer(for: Holiday.self, inMemory: true)
}
#endif
