import SwiftUI

/// A donut: faint track + one stroked arc per slice (from donutSlices), with a center
/// view. Arcs draw one-at-a-time at constant speed, replaying on appear / slice change.
struct DonutChart<Center: View>: View {
    let slices: [DonutSlice]
    /// Changing this replays the draw even if `slices` are identical (e.g. period toggle).
    var animationKey: AnyHashable = 0
    @ViewBuilder var center: () -> Center

    @State private var animate = false

    private let size: CGFloat = 216
    private let lineWidth: CGFloat = 30
    private let fade = 0.36     // track fade-in
    private let sweep = 1.1     // total ring draw time
    /// Widest the center may be: the ring's inner diameter less a gap, so long amounts
    /// shrink (lineLimit + minimumScaleFactor on the text) instead of touching the ring.
    private var centerWidth: CGFloat { size - 2 * lineWidth - 24 }

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(Palette.ink.opacity(0.06), lineWidth: lineWidth)
                .opacity(animate ? 1 : 0)
                .animation(.easeIn(duration: fade), value: animate)

            ForEach(slices) { slice in
                ZStack {
                    arc(slice, color: Palette.ink, width: lineWidth + 2.5)
                    arc(slice, color: Color(hex: slice.colorHex), width: lineWidth)
                }
            }

            center()
                .frame(maxWidth: centerWidth)
        }
        .frame(width: size, height: size)
        .onAppear { replay() }
        .onChange(of: animationKey) { _, _ in replay() }
    }

    private func arc(_ slice: DonutSlice, color: Color, width: CGFloat) -> some View {
        Circle()
            .inset(by: lineWidth / 2)
            .trim(from: slice.start, to: animate ? slice.end : slice.start)
            .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
            .rotationEffect(.degrees(-90))
            .opacity(animate ? 1 : 0)
            .animation(
                .linear(duration: max(0.0001, (slice.end - slice.start) * sweep))
                    .delay(fade + slice.start * sweep),
                value: animate
            )
    }

    /// Reset to hidden WITHOUT animating the reverse, then draw forward.
    private func replay() {
        var reset = SwiftUI.Transaction()   // not our @Model Transaction
        reset.disablesAnimations = true
        withTransaction(reset) { animate = false }
        DispatchQueue.main.async { animate = true }
    }
}

#if DEBUG
#Preview {
    let spend = spendByCategory(SampleData.transactions(),
                                in: PeriodFilter.month.range(containing: .now, calendar: .current))
    return DonutChart(slices: donutSlices(from: spend)) {
        Text("SPENT").font(.caption)
    }
    .padding()
}
#endif
