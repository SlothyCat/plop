import SwiftUI
import SwiftData

/// App routing skeleton: owns tab selection, shows the active screen, and overlays
/// the custom tab bar. Insights/Settings are stubs for now; Home reads via @Query.
struct RootView: View {
    enum Tab { case home, insights, settings }
    @State private var selection: Tab = .home
    @State private var showingEntry = false
    @Query private var holidays: [Holiday]

    /// The one holiday with no end date; drives holiday mode on Home, Insights and Entry.
    private var active: Holiday? { holidays.first { $0.isActive } }

    var body: some View {
        ZStack(alignment: .bottom) {
            Palette.bg.ignoresSafeArea()

            Group {
                switch selection {
                case .home:
                    HomeContainer(holiday: active)
                        .environment(\.holidayCurrencyCode, active?.currencyCode)
                case .insights:
                    InsightsContainer(holiday: active)
                        .environment(\.holidayCurrencyCode, active?.currencyCode)
                case .settings:
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            TabBarView(selection: $selection, onCenterTap: handleCenterTap)
        }
        .fullScreenCover(isPresented: $showingEntry) {
            EntryView(holiday: active)
                .environment(\.holidayCurrencyCode, active?.currencyCode)
        }
    }

    private func handleCenterTap() {
        if selection == .home {
            showingEntry = true
        } else {
            selection = .home
        }
    }
}

#if DEBUG
#Preview {
    RootView().modelContainer(SampleData.previewContainer())
}
#endif
