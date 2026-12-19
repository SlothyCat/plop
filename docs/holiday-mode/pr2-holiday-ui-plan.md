# Holiday Mode PR2 (Holiday Mode UI) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make holiday mode usable. A Settings toggle starts a holiday (name, currency, optional budget) and ends it with a confirm. While it's on, Home, Insights and Entry are holiday-only, in the holiday's currency, under a visible holiday banner.

**Architecture:** `RootView` and `SettingsView` find the active holiday with `@Query` (`endDate == nil`). The Home and Insights containers filter a live `@Query` of all transactions through a new `scope(_:to:)`. Filtering doesn't use `holiday.transactions`, because a relationship array may not refresh the view before a save. The views get a plain `TripContext` value, so they stay presentational. Currency reaches leaf views through a new `\.holidayCurrencyCode` environment value: nil means the daily `@AppStorage` currency. Settings never gets that value, so it always shows daily settings.

**Tech Stack:** SwiftUI, SwiftData, XCTest. iOS 18+.

**Spec:** `docs/holiday-mode/design.md`. Read it first. This PR covers "Settings" (toggle, start sheet, end confirm, budget edit), "Home (holiday mode)", "Insights (holiday mode)" and "Entry (holiday mode)". Past holidays and holiday export are **PR3**. Until then, Export in Settings stays daily-only, even during a holiday.

**Builds on:** PR1 (`feature/holiday-mode`): `Holiday`, `Transaction.holiday`, `HolidayActions`, `HolidayError`, `dailyScope`, `tripSpend`, `tripBudgetSummary`, `TransactionDraft.holiday`. Branch: `feature/holiday-mode-ui`, stacked on PR1. Open the PR against `feature/holiday-mode`, or against `main` if PR1 has merged by then.

## Global Constraints

- **No handoff screenshot exists for holiday mode.** Build from the existing language: `SettingsRow` tiles, `.blurPopup` cards with `PopupPrimaryButton`, `Palette` colors, and the `CurrencyView` row style with flags. No emoji, no decorative art. Use SF Symbol `airplane` for the holiday tile and banner icon. Name this gap in the PR description.
- Holiday currency is fixed at start. No conversion anywhere.
- Settings screens (Budget, Currency, Manage categories, Recurring, Export) always edit and show **daily** settings.
- `HolidayActions` is the only place holiday mutations happen. Call `try? modelContext.save()` after each one from a view, as Entry already does for transactions.
- SwiftLint clean. No new dependencies. New files are picked up automatically (synchronized groups).
- Test command (from repo root; local sim per memory):
  `xcodebuild test -project plop/plop.xcodeproj -scheme plop -destination 'platform=iOS Simulator,name=iPhone 16,OS=18.4' -parallel-testing-enabled NO -only-testing:plopTests/<Class>`
- Views are verified with `#Preview` and simulator screenshots, not unit tests (CLAUDE.md).

## Review Focus

1. **Cancelling the start sheet** (dismiss by tapping the backdrop, or the close action) must leave holiday mode off with no `Holiday` created. The toggle reads from data (`active != nil`), so it goes back to off by itself. Task 6 verification checks this in the simulator.
2. **A recurring entry in holiday mode** must never create a rule or a daily row. Recurring is hidden, and the save route also refuses (Task 1 `test_route_holidayDraftWithRecurrence_isPlainAdd`). This is PR1 deferred minor 1.
3. **Ending twice** (double tap on End) must not rewrite the end date (Task 1 `test_end_alreadyEnded_keepsOriginalEndDate`). This is PR1 deferred minor 2.
4. **A trip with no budget** must show "no budget" copy, never "OVER". Check `totalBudget == 0` before `isOver` (Task 2 `test_bannerCaption_noBudget_isNil`, and Task 4 checks for `totalBudget == 0` before rendering). This is PR1 deferred minor 4.
5. **Zero-decimal holiday currency** (JPY or KRW over a USD daily currency): the Entry keypad must not accept cents, and amounts must show without decimals (Task 5 verification).

---

### Task 1: Close PR1's deferred logic gaps

**Files:**
- Modify: `plop/plop/Data/HolidayActions.swift` (`end`)
- Create: `plop/plop/Logic/EntrySaveRoute.swift`
- Test: `plop/plopTests/HolidayActionsTests.swift` (add), `plop/plopTests/EntrySaveRouteTests.swift`

**Interfaces:**
- Produces:
  ```swift
  enum EntrySaveRoute: Equatable { case update, createRecurring, add }
  /// editing → .update; holiday draft → .add (never recurring);
  /// recurrence != .none → .createRecurring; else .add.
  func entrySaveRoute(for draft: TransactionDraft, isEditing: Bool) -> EntrySaveRoute
  ```
  `HolidayActions.end` becomes a no-op when `endDate != nil`.

- [ ] **Step 1: Write failing tests:**
  - `test_end_alreadyEnded_keepsOriginalEndDate`: `end(h, now: d1)` then `end(h, now: d2)` leaves `endDate == d1`.
  - `EntrySaveRouteTests`:
    - `test_route_editing_isUpdate`: editing wins even with recurrence set.
    - `test_route_dailyWithRecurrence_isCreateRecurring`.
    - `test_route_dailyNoRecurrence_isAdd`.
    - `test_route_holidayDraftWithRecurrence_isPlainAdd`: draft with `holiday: h` and `recurrence: .weekly` routes to `.add`.
- [ ] **Step 2: Run** `HolidayActionsTests` and `EntrySaveRouteTests`. Expected: the new `end` test FAILs on its assertion, and the route tests fail to build (undefined).
- [ ] **Step 3: Implement** the guard and `entrySaveRoute`. Replace the `if/else if/else` in `EntryView.performSave` (around `EntryView.swift:230-236`) with a `switch entrySaveRoute(for: draft, isEditing: editing != nil)` that calls the same three actions.
- [ ] **Step 4: Run** both classes. Expected: PASS.
- [ ] **Step 5: Commit** `Guard holiday end and route holiday entries away from recurring`

---

### Task 2: Scope, trip and banner helpers

**Files:**
- Modify: `plop/plop/Logic/HolidayScope.swift`
- Test: `plop/plopTests/HolidayScopeTests.swift` (add)

**Interfaces:**
- Consumes: PR1 `dailyScope`, `tripBudgetSummary(_ holiday:)`, `spendByCategory`, `totalSpent`.
- Produces:
  ```swift
  /// Value handed to presentational views; built from the active Holiday.
  struct TripContext: Equatable {
      let name: String
      let currencyCode: String
      let budget: Decimal
      init(_ holiday: Holiday)
      init(name: String, currencyCode: String, budget: Decimal)   // previews/tests
  }
  let allTimeRange: ClosedRange<Date>          // Date.distantPast...Date.distantFuture
  /// nil → dailyScope(txs); else txs whose holiday has the same persistentModelID.
  func scope(_ txs: [Transaction], to holiday: Holiday?) -> [Transaction]
  /// General-flavour summary of `spend` against a trip budget (no period scaling).
  func tripBudgetSummary(spend: [CategorySpend], budget: Decimal) -> BudgetSummary
  /// "¥84,200 of ¥150,000", or nil when budget == 0.
  func holidayBannerCaption(spent: Decimal, budget: Decimal, currencyCode: String) -> String?
  ```
  Refactor PR1's `tripBudgetSummary(_ holiday:)` to call the new overload, and `tripSpend` to use `allTimeRange`. Its tests must stay green.

- [ ] **Step 1: Write failing tests:**
  - `test_scope_nil_returnsDaily`.
  - `test_scope_holiday_returnsOnlyThatHolidaysTxs`: two holidays A and B, plus a daily tx. `scope(all, to: A)` gives only A's.
  - `test_tripBudgetSummarySpend_matchesHolidayVariant`: same `totalBudget` and `spentBudgeted` as `tripBudgetSummary(h)`.
  - `test_bannerCaption_withBudget`: `holidayBannerCaption(spent: 84200, budget: 150000, currencyCode: "JPY") == formattedMoney(84200, currencyCode: "JPY") + " of " + formattedMoney(150000, currencyCode: "JPY")`.
  - `test_bannerCaption_noBudget_isNil`: budget 0 gives nil.
- [ ] **Step 2: Run** `HolidayScopeTests`. Expected: build FAIL (undefined).
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run.** Expected: PASS, including the existing PR1 cases.
- [ ] **Step 5: Commit** `Add trip scope, context and banner caption helpers`

---

### Task 3: Holiday currency environment

**Files:**
- Create: `plop/plop/Theme/HolidayCurrency.swift` (EnvironmentKey + resolver)
- Modify (swap the `@AppStorage(currencyCodeKey) private var currencyCode` line for the pattern below): `Views/Home/TxRow.swift`, `Views/Home/DayCard.swift`, `Views/Home/NetTotalHeader.swift`, `Views/Insights/InsightsView.swift`, `Views/Insights/SpendLegend.swift`, `Views/Insights/BudgetLegend.swift`, `Views/Entry/EntryView.swift`
- Test: `plop/plopTests/HolidayScopeTests.swift` (add)

**Interfaces:**
- Produces:
  ```swift
  extension EnvironmentValues { @Entry var holidayCurrencyCode: String? = nil }
  func displayCurrency(holiday: String?, daily: String) -> String   // holiday ?? daily
  ```
  Leaf-view pattern (keeps every existing `currencyCode` use site unchanged):
  ```swift
  @AppStorage(currencyCodeKey) private var dailyCurrency = deviceCurrencyCode()
  @Environment(\.holidayCurrencyCode) private var holidayCurrency
  private var currencyCode: String { displayCurrency(holiday: holidayCurrency, daily: dailyCurrency) }
  ```
  Leave every `Views/Settings/*` file and `CategoryBudgetSheet` alone. They stay daily.

- [ ] **Step 1: Write failing tests:** `test_displayCurrency_prefersHoliday` ("JPY" over "USD") and `test_displayCurrency_fallsBackToDaily` (nil gives "USD").
- [ ] **Step 2: Run.** Expected: build FAIL.
- [ ] **Step 3: Implement** the key and the resolver, then apply the pattern to the seven views. Nothing sets the environment value yet, so the app behaves exactly as before.
- [ ] **Step 4: Run** the full `plopTests` suite. Expected: all PASS. Build the app and screenshot Home on the simulator; it should be identical to `main`.
- [ ] **Step 5: Commit** `Let holiday currency override the display currency via environment`

---

### Task 4: Holiday-scoped Home and Insights with banner

**Files:**
- Create: `plop/plop/Views/Common/HolidayBanner.swift`
- Modify: `Views/Shell/RootView.swift`, `Views/Home/HomeContainer.swift`, `Views/Home/HomeView.swift`, `Views/Home/NetTotalHeader.swift`, `Views/Insights/InsightsContainer.swift`, `Views/Insights/InsightsView.swift`

**Interfaces:**
- Consumes: `scope(_:to:)`, `TripContext`, `allTimeRange`, `tripBudgetSummary(spend:budget:)`, `holidayBannerCaption`, `\.holidayCurrencyCode`.
- Produces:
  - `RootView`: `@Query private var holidays: [Holiday]`. `active = holidays.first { $0.isActive }`. Pass `holiday: active` to `HomeContainer` and `InsightsContainer`, and to `EntryView` (Task 5). Apply `.environment(\.holidayCurrencyCode, active?.currencyCode)` to the Home and Insights branches and to the Entry cover, **not** to `SettingsView`.
  - `HomeContainer(holiday: Holiday?)` and `InsightsContainer(holiday: Holiday?)` filter through `scope(transactions, to: holiday)` and pass `trip: holiday.map(TripContext.init)`. `HomeContainer`'s edit cover passes `holiday: tx.holiday` and sets the environment currency from `tx.holiday?.currencyCode`.
  - `HomeView(..., trip: TripContext? = nil)`. With a trip, show `HolidayBanner` in place of `FilterMenu`'s row, use `allTimeRange`, make the header pill `"this trip"`, and make the empty copy "No expenses on this trip yet."
  - `NetTotalHeader(net:pill:)`: replace `period:` with a `pill: String`. `HomeView` passes the existing period strings, or "this trip".
  - `InsightsView(..., trip: TripContext? = nil)`. With a trip, show `HolidayBanner` above the mode toggle in place of the `InsightsPeriodToggle`, compute spend over `allTimeRange`, and in budget mode use `tripBudgetSummary(spend:budget: trip.budget)` with `BudgetLegend` flavour `.general`. That makes it non-tappable, so `CategoryBudgetSheet` can't open. When `summary.totalBudget == 0`, show "No trip budget set." and skip the OVER/LEFT center; check this **before** reading `isOver`. Empty breakdown copy: "No spending on this trip yet." Prefix the donut `animationKey` with `"trip"`.
  - `HolidayBanner(trip: TripContext, spent: Decimal)`: a card row (`Palette.card`, 14pt radius, `Palette.ink12` stroke) with an `airplane` tile in `Palette.accent`, the trip name in semibold 16, and below it, ink60 14pt, `holidayBannerCaption(...)` or "Holiday mode" when that's nil. Horizontal padding 18. `spent` is `totalSpent` of the trip's expense spend.

- [ ] **Step 1: Implement** the changes above. Add `#Preview`s: `HomeView` with a trip, `InsightsView` with a trip with and without a budget, and `HolidayBanner` with and without a budget.
- [ ] **Step 2: Run** the full `plopTests` suite. Expected: all PASS (only the `NetTotalHeader` signature changed for callers).
- [ ] **Step 3: Simulator check.** Daily mode: Home and Insights look as before. Then use a DEBUG-only scratch (not committed), such as a temporary `.task` in `RootView`, to call `HolidayActions.start(name: "Japan", currencyCode: "JPY", budget: 150000, …)` and add two holiday expenses. Screenshot Home and Insights (Breakdown and Budget). Expected: banner shown, only trip rows, ¥ formatting with no decimals, and no period toggle. Repeat with `budget: 0`: expect "No trip budget set." and no OVER. Revert the scratch.
- [ ] **Step 4: Commit** `Show holiday-only Home and Insights under a holiday banner`

---

### Task 5: Entry in holiday mode

**Files:**
- Modify: `plop/plop/Views/Entry/EntryView.swift`

**Interfaces:**
- Consumes: `TransactionDraft.holiday`, `entrySaveRoute`, `\.holidayCurrencyCode`.
- `EntryView` gains `var holiday: Holiday? = nil`, which `RootView` passes for add mode. The draft passes `holiday: editing == nil ? holiday : nil`, because `update` ignores `holiday` anyway (PR1). Hide the recurring circle button and the "Repeats …" caption when `holiday != nil || editing?.holiday != nil`. Keypad decimals and the register symbol already follow `currencyCode`, which now resolves to the holiday currency through the environment.

- [ ] **Step 1: Implement.**
- [ ] **Step 2: Run** the full `plopTests` suite. Expected: all PASS.
- [ ] **Step 3: Simulator check (Review Focus 5).** Set the daily currency to USD and start a JPY holiday (scratch as in Task 4). Open Entry: the register shows ¥, the "." key is disabled or ignored, and the recurring button is absent. Save an expense; it appears on holiday Home. End the holiday (scratch): the expense is gone from daily Home, and Entry shows $ with cents and the recurring button again.
- [ ] **Step 4: Commit** `Save Entry to the active holiday in its currency, without recurring`

---

### Task 6: Settings toggle, start sheet, end confirm, budget edit

**Files:**
- Create: `plop/plop/Views/Common/CurrencyRow.swift` (extracted from `CurrencyView.row`/`flag`), `plop/plop/Views/Settings/HolidayModeRow.swift`, `plop/plop/Views/Settings/StartHolidaySheet.swift`, `plop/plop/Views/Settings/HolidayBudgetSheet.swift`
- Modify: `plop/plop/Views/Settings/CurrencyView.swift` (use `CurrencyRow`), `plop/plop/Views/Settings/SettingsView.swift`, `docs/holiday-mode/design.md` (category-count note)

**Interfaces:**
- Consumes: `HolidayActions.start/end/updateBudget/active`, `HolidayError`, `parseBudgetAmount`, `formatBudgetAmount`, `currencyChoices`, `CurrencyRow`.
- Produces:
  - `CurrencyRow(code: String, selected: Bool)`: the exact current `CurrencyView` row look. `CurrencyView` must look identical after the extraction.
  - `SettingsView`: `@Query private var holidays: [Holiday]`; `active = holidays.first { $0.isActive }`. A new **first** section, header `"HOLIDAY"`, containing `HolidayModeRow`.
  - `HolidayModeRow(active: Holiday?, onStart: () -> Void, onEnd: () -> Void, onEditBudget: () -> Void)`: tile `Palette.accent` with `airplane`, title "Holiday mode", and a second line with the active name in ink40 when on. A trailing `Toggle` uses a binding whose getter is `active != nil` and whose setter calls `onStart` for true and `onEnd` for false; it never writes state directly. Tapping the label area while active calls `onEditBudget`.
  - Start: `.blurPopup(isPresented: $showingStartHoliday, tall: true) { StartHolidaySheet() }`. Header "Start a holiday", subtitle "Expenses you add go to this trip until you turn holiday mode off." Name `TextField("Trip name")`. A "Currency" label over a capped scroll list of `CurrencyRow`s, defaulting to the daily `currencyCode` (reuse the `CurrencyView` scroll-cap pattern with `blurPopupMaxHeight`). A "Budget (optional)" decimal-pad field, placeholder "No budget". Primary button "Start holiday" with `PopupPrimaryButton(enabled:)`, disabled while the trimmed name is empty. On tap: `try HolidayActions.start(...)`, then save and close via `blurPopupClose`. On `HolidayError.alreadyActive`, just close, because the toggle already reflects the data.
  - End: `.confirmationDialog("End \(active.name)?", …)` with the button "End holiday" and the message "It moves to past holidays and daily tracking comes back." Confirming calls `HolidayActions.end(active)` and saves.
  - `HolidayBudgetSheet(holiday: Holiday)`: header is the holiday name. Subtitle "Currency: \(code) · fixed for this trip". A budget field prefilled with `formatBudgetAmount(holiday.budget)`. "Save" calls `HolidayActions.updateBudget(holiday, to: parseBudgetAmount(field))`, saves and closes.
  - Design note: add one line to `design.md` under Settings: "Category reassign/delete counts include trip expenses (they are affected too)." This is PR1 deferred minor 3.

- [ ] **Step 1: Implement**, with `#Preview`s for `StartHolidaySheet`, `HolidayBudgetSheet`, and `HolidayModeRow` both on and off.
- [ ] **Step 2: Run** the full `plopTests` suite and `swiftlint lint`. Expected: all PASS, and no new violations in the files touched.
- [ ] **Step 3: Simulator walkthrough (Review Focus 1–4)**, using the real UI now with no scratch:
  1. Toggle on, then dismiss the sheet. Expected: toggle off, no holiday.
  2. Toggle on, type a blank name. Expected: Start disabled.
  3. Start "Japan", JPY, 150000. Expected: the toggle stays on with "Japan" under the title; Home and Insights show the banner.
  4. Tap the row label, change the budget to 200000, Save. Expected: the banner caption updates.
  5. Add an expense via + and check it on holiday Home.
  6. Toggle off, then Cancel. Expected: still on. Toggle off, then End holiday. Expected: daily Home is back and the trip expense is absent.
  7. Currency, Set budget and Export rows all still show daily values throughout.
  Screenshot steps 3, 4 and 6.
- [ ] **Step 4: Commit** `Add holiday mode toggle with start, end and budget sheets`
- [ ] **Step 5: Open PR** using the CLAUDE.md Summary/Testing format. Note that there is no handoff screenshot and that holiday export arrives in PR3.

---

PR3 (past holidays list and detail, delete, holiday export) is planned after this one.
