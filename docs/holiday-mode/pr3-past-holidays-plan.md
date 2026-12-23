# Holiday Mode PR3: Past Holidays + Export Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let the user export a holiday to its own Google spreadsheet (the active one from the Export row, any ended one from its page), browse ended holidays read-only, and delete them.

**Architecture:** A pure `buildHolidaySheet` turns a holiday into one value matrix, sharing the row helpers the monthly builder already uses. `SheetsClient` gains a second upload path (one named spreadsheet, one tab), and `ExportService` carries either payload through an `ExportPayload` enum, so the OAuth and phase handling stay single-path. In the UI, `ExportSheet` gains a holiday mode, and Settings gains a "Past holidays" row that pushes a list and then a read-only detail page built from existing Home and Insights components.

**Tech Stack:** SwiftUI, SwiftData, XCTest, URLSession (no new dependencies).

**Spec:** `docs/holiday-mode/design.md` (sections "Settings", "Export", "Suggested PR split" item 3). PR1 already shipped `HolidayActions.past(in:)`, `HolidayActions.delete(_:in:)` (cascade, tested in `HolidayModelTests.test_deleteHoliday_cascadesItsTransactions_keepsDaily`), `tripSpend(_:)` and `TripContext`; reuse them.

## Global Constraints

- iOS 18+, SwiftUI, SwiftData local only, no CloudKit, no new dependencies.
- Stateless OAuth: the token is acquired, used once and discarded; no storage.
- Light palette via `Palette`; no emoji, no decorative art; no handoff screenshot exists for holiday screens, so build from `SettingsRow`, `BlurPopup`, `DonutChart`, `SpendLegend`, `DayCard`, `NetTotalHeader`.
- Each holiday gets its own spreadsheet named `plop holiday – <name> (<start yyyy-MM-dd>)` (en dash, U+2013), in the existing Drive folder `SheetsEndpoints.folderName`.
- A holiday sheet's budget section shows only the trip budget total (omitted when the budget is 0), never per-category budgets.
- Re-exporting overwrites the holiday's tab, the same way monthly re-export does.
- Past holidays are read-only: no edit, no add, no resume.
- Name and currency stay locked after a holiday starts (spec: renaming would orphan its spreadsheet). No rename UI.
- Every file that uses a SwiftData type needs an explicit `import SwiftData` (Xcode 27 member import visibility).
- TDD for logic; views are checked in `#Preview` and the simulator. SwiftLint clean.
- Test command: `xcodebuild test -project plop/plop.xcodeproj -scheme plop -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:plopTests/<Class>` (if the name doesn't resolve, use `id=<udid>` from `xcrun simctl list devices available`).

## Review Focus

1. A trip name containing an apostrophe ("Mum's 60th") must still export: the Drive search query escapes `'` and `\`. Pinned in Task 2 (`test_searchRequest_escapesQuotesInName`).
2. Re-exporting the same trip must reuse its spreadsheet and tab, not create duplicates. Pinned in Task 2 (`test_uploadHoliday_existingSpreadsheet_reusesIt`).
3. Exporting a trip with no transactions shows a notice and makes no network call. Pinned in Task 1 (`test_noTransactions_returnsNil`) and handled in Task 3.
4. Two trips with the same name and different start dates get different spreadsheets. Pinned in Task 1 (`test_spreadsheetName_includesStartDate`).
5. Trip income appears in totals and transaction rows but not in "Spending by category". Pinned in Task 1 (`test_income_inTotalsAndRows_notInCategories`).

---

### Task 1: Holiday sheet builder

**Files:**
- Create: `plop/plop/Logic/Export/HolidaySheetBuilder.swift`
- Modify: `plop/plop/Logic/Export/SheetBuilder.swift` (expose shared helpers)
- Test: `plop/plopTests/HolidaySheetBuilderTests.swift`

**Interfaces:**
- Consumes: `Transaction`, `Holiday`, existing `sheetNumber`, `sheetDate` (currently `private` in SheetBuilder.swift).
- Produces:
  - `struct HolidaySheet: Equatable { let spreadsheetName: String; let tabTitle: String; let values: [[String]] }`, with `static let tabTitle = "Trip"` used for every holiday sheet.
  - `func holidaySpreadsheetName(name: String, startDate: Date, calendar: Calendar) -> String`
  - `func buildHolidaySheet(name: String, currencyCode: String, budget: Decimal, startDate: Date, endDate: Date?, transactions: [Transaction], calendar: Calendar) -> HolidaySheet?` returns nil when `transactions` is empty.
  - `func buildHolidaySheet(_ holiday: Holiday, calendar: Calendar = .current) -> HolidaySheet?` forwards `holiday.transactions`.
  - In SheetBuilder.swift, internal (no longer private): `sheetNumber(_:)`, `sheetDate(_:calendar:)`, plus extracted `func categorySpentRows(_ txs: [Transaction]) -> [(name: String, spent: Decimal)]` (expenses only, "Uncategorized" for nil, sorted by spent desc then name asc) and `func transactionRows(_ txs: [Transaction], calendar: Calendar) -> [[String]]` (newest first, ties by `createdAt` desc, same 5 columns). `monthMatrix` uses both; existing `SheetBuilderTests` must stay green.

- [ ] **Step 1: Write the failing tests** in `HolidaySheetBuilderTests` (same UTC calendar and `tx`/`cat` helpers as `SheetBuilderTests`; build transactions unattached, no container):

```swift
func test_spreadsheetName_includesStartDate() {
    XCTAssertEqual(holidaySpreadsheetName(name: "Japan", startDate: day(2026, 3, 1), calendar: utc),
                   "plop holiday – Japan (2026-03-01)")
    XCTAssertNotEqual(holidaySpreadsheetName(name: "Japan", startDate: day(2026, 3, 1), calendar: utc),
                      holidaySpreadsheetName(name: "Japan", startDate: day(2027, 3, 1), calendar: utc))
}

func test_noTransactions_returnsNil() {
    XCTAssertNil(build([], budget: 0))
}

func test_summary_withBudget() {
    let food = cat("Food")
    let s = build([tx(84200, .expense, day(2026, 3, 2), category: food)], budget: 150000,
                  end: day(2026, 3, 14))!
    XCTAssertEqual(s.tabTitle, "Trip")
    XCTAssertEqual(Array(s.values.prefix(9)), [
        ["Japan"], ["Start", "2026-03-01"], ["End", "2026-03-14"],
        ["Total expense", "84200"], ["Total income", "0"], ["Net", "-84200"],
        ["Trip budget", "150000"], ["Budget left", "65800"], []
    ])
}

func test_summary_noBudget_omitsBudgetRows_activeHasBlankEnd() {
    let s = build([tx(10, .expense, day(2026, 3, 2))], budget: 0, end: nil)!
    XCTAssertEqual(s.values[2], ["End", ""])
    XCTAssertFalse(s.values.contains { $0.first == "Trip budget" })
    XCTAssertEqual(s.values[6], [])
}

func test_categoryBlock_spentOnly_sortedDesc() {
    let food = cat("Food", budget: 400), rail = cat("Rail")
    let v = build([tx(50, .expense, day(2026, 3, 2), category: food),
                   tx(120, .expense, day(2026, 3, 3), category: rail)], budget: 0)!.values
    let h = v.firstIndex(of: ["Category", "Spent"])!
    XCTAssertEqual(v[h - 1], ["Spending by category"])
    XCTAssertEqual(v[h + 1], ["Rail", "120"])
    XCTAssertEqual(v[h + 2], ["Food", "50"])
}

func test_income_inTotalsAndRows_notInCategories() {
    let v = build([tx(100, .expense, day(2026, 3, 2)),
                   tx(30, .income, day(2026, 3, 3), note: "Refund")], budget: 0)!.values
    XCTAssertEqual(v[4], ["Total income", "30"])
    XCTAssertEqual(v[5], ["Net", "-70"])
    let h = v.firstIndex(of: ["Category", "Spent"])!
    XCTAssertEqual(v[h + 1], ["Uncategorized", "100"])
    XCTAssertEqual(v[h + 2], [])
    let t = v.firstIndex(of: ["Date", "Category", "Note", "Type", "Amount (JPY)"])!
    XCTAssertEqual(v[t - 1], ["Transactions"])
    XCTAssertEqual(v[t + 1], ["2026-03-03", "Uncategorized", "Refund", "Income", "30"])
    XCTAssertEqual(v[t + 2], ["2026-03-02", "Uncategorized", "", "Expense", "100"])
}

func test_transactionBeforeStartDate_stillIncluded() {
    let v = build([tx(90000, .expense, day(2026, 1, 15), note: "Flight")], budget: 0)!.values
    XCTAssertTrue(v.contains(["2026-01-15", "Uncategorized", "Flight", "Expense", "90000"]))
}
```

Here `build(_:budget:end:)` is a test helper calling the explicit overload with `name: "Japan"`, `currencyCode: "JPY"`, `startDate: day(2026, 3, 1)`, `endDate: end` (default `day(2026, 3, 14)`), `calendar: utc`.

- [ ] **Step 2: Run the tests to verify they fail**

Run: the test command with `-only-testing:plopTests/HolidaySheetBuilderTests`
Expected: build failure, "cannot find 'buildHolidaySheet' in scope".

- [ ] **Step 3: Extract the shared helpers in SheetBuilder.swift** (`sheetNumber`, `sheetDate` internal; `categorySpentRows`, `transactionRows` extracted from `monthMatrix`) and run `-only-testing:plopTests/SheetBuilderTests`.
Expected: all SheetBuilderTests pass, unchanged.

- [ ] **Step 4: Implement HolidaySheetBuilder.swift** with the layout the tests pin: title row, Start, End (blank when nil), totals, the two budget rows only when `budget > 0`, a blank row, category block, a blank row, transaction block. The currency header is `"Amount (\(currencyCode))"`. Use `sheetDate` for both dates and the name's date.

- [ ] **Step 5: Run HolidaySheetBuilderTests and SheetBuilderTests**
Expected: all pass.

- [ ] **Step 6: Commit**

```bash
git add plop/plop/Logic/Export plop/plopTests/HolidaySheetBuilderTests.swift
git commit -m "Build a single-tab export sheet for a holiday"
```

---

### Task 2: Export transport for a holiday

**Files:**
- Modify: `plop/plop/Networking/SheetsEndpoints.swift` (query escaping)
- Modify: `plop/plop/Networking/SheetsClient.swift` (holiday upload path)
- Modify: `plop/plop/Services/ExportService.swift` (`ExportPayload`)
- Test: `plop/plopTests/SheetsEndpointsTests.swift`, `plop/plopTests/SheetsClientTests.swift`, `plop/plopTests/ExportServiceTests.swift`

**Interfaces:**
- Consumes: `HolidaySheet` (Task 1).
- Produces:
  - `SheetsClient.upload(holidaySheet: HolidaySheet) async throws -> URL`: find or create the folder, find or create the spreadsheet named `holidaySheet.spreadsheetName` in it, add the tab if missing, clear it, write it, and return the spreadsheet URL. Refactor the private steps so both paths share them: `findOrCreateSpreadsheet(name:folderID:)` (the year path passes `"plop \(year)"`) and `writeTabs(spreadsheet:tabs: [(title: String, values: [[String]])])` (replacing `writeYear`).
  - `enum ExportPayload: Equatable { case months([MonthSheet]); case holiday(HolidaySheet) }`
  - `ExportService.init(authorize: @escaping () async throws -> String, upload: @escaping (String, ExportPayload) async throws -> URL)`, `func run(_ payload: ExportPayload) async`, and `func run(monthSheets:)` kept as `run(.months(monthSheets))`. `live()` switches on the payload to the matching `SheetsClient.upload`.

- [ ] **Step 1: Write the failing tests**

In `SheetsEndpointsTests`:
```swift
func test_searchRequest_escapesQuotesInName() {
    let req = SheetsEndpoints.search(token: "T", name: #"Mum's \ trip"#, mimeType: nil, parentID: nil)
    let q = URLComponents(url: req.url!, resolvingAgainstBaseURL: false)!
        .queryItems!.first { $0.name == "q" }!.value!
    XCTAssertTrue(q.hasPrefix(#"name = 'Mum\'s \\ trip'"#))
}
```

In `SheetsClientTests` (record each request's `"\(method) \(url)"` in an array from inside the handler):
```swift
func test_uploadHoliday_newSpreadsheet_createsNamedFileAndTab() async throws
// route as today; assert the returned URL == "https://docs.google.com/SS", that the
// POST /v4/spreadsheets body's properties.title == "plop holiday – Japan (2026-03-01)",
// and that a batchUpdate adding "Trip" was sent before the clear and the PUT.

func test_uploadHoliday_existingSpreadsheet_reusesIt() async throws
// the spreadsheet search returns {"files":[{"id":"SS"}]} and getTabs returns a "Trip" tab;
// assert no POST to /v4/spreadsheets, no PATCH, no batchUpdate; exactly one clear and one PUT
// whose URL contains "Trip".
```

In `ExportServiceTests`: change the fakes to the `(String, ExportPayload)` signature and add
```swift
func test_run_holidayPayload_passedThrough() async {
    let sheet = HolidaySheet(spreadsheetName: "n", tabTitle: "Trip", values: [["x"]])
    var seen: ExportPayload?
    let service = ExportService(authorize: { "T" }, upload: { _, p in seen = p; return self.url })
    await service.run(.holiday(sheet))
    XCTAssertEqual(seen, .holiday(sheet))
    XCTAssertEqual(service.phase, .success(url))
}
```

- [ ] **Step 2: Run the three test classes to verify they fail**
Expected: build failure, "cannot find type 'ExportPayload'" / "no member 'upload(holidaySheet:)'".

- [ ] **Step 3: Implement.** In `search`, escape the name before it goes into `q`: replace `\` with `\\` first, then `'` with `\'` (Drive query syntax). Refactor `SheetsClient` as the Interfaces block says. Add `ExportPayload` and switch `ExportService` to it.

- [ ] **Step 4: Run SheetsEndpointsTests, SheetsClientTests, ExportServiceTests**
Expected: all pass, including the existing monthly tests.

- [ ] **Step 5: Commit**

```bash
git add plop/plop/Networking plop/plop/Services plop/plopTests/SheetsEndpointsTests.swift plop/plopTests/SheetsClientTests.swift plop/plopTests/ExportServiceTests.swift
git commit -m "Upload a holiday to its own spreadsheet and escape Drive name queries"
```

---

### Task 3: Export sheet holiday mode (active holiday)

**Files:**
- Modify: `plop/plop/Views/Settings/ExportSheet.swift`
- Modify: `plop/plop/Views/Settings/SettingsView.swift` (pass the active holiday)

**Interfaces:**
- Consumes: `buildHolidaySheet(_:calendar:)` (Task 1), `ExportService.run(_:)` / `ExportPayload.holiday` (Task 2).
- Produces: `ExportSheet(transactions: [Transaction], categories: [ExpenseCategory], holiday: Holiday? = nil)`. Task 5 reuses it for past holidays.

- [ ] **Step 1: Add `var holiday: Holiday?` to ExportSheet.** When set:
  - The header stays "Export to Google Sheets".
  - The body copy is `"All of \(holiday.name) is sent to its own sheet in your Google account."`.
  - The range picker, month stepper and date pickers are hidden.
  - Export runs `buildHolidaySheet(holiday)`. When that returns nil, it shows `"No transactions on this trip."` in `Palette.danger`, plays `Haptics.error()` and makes no network call. Otherwise it calls `service.run(.holiday(sheet))`.

  The daily path is unchanged apart from calling `run(.months(sheets))`. Add an `#Preview("Holiday")` using a `Holiday(name: "Japan", currencyCode: "JPY")`.
- [ ] **Step 2: In SettingsView**, pass `holiday: active` to the Export popup (its `transactions:` stays `dailyScope(transactions)`).
- [ ] **Step 3: Build and run the full unit suite**
Expected: `** TEST SUCCEEDED **`.
- [ ] **Step 4: Simulator check.** Start a holiday, open Settings > Export: the sheet names the trip and shows no month stepper. With no trip transactions, Export shows the notice. End the holiday, reopen Export: the month stepper is back. (Signing in to Google is not part of the check.)
- [ ] **Step 5: Commit**

```bash
git add plop/plop/Views/Settings/ExportSheet.swift plop/plop/Views/Settings/SettingsView.swift
git commit -m "Export the active holiday as a whole from Settings"
```

---

### Task 4: Past holidays list with delete

**Files:**
- Create: `plop/plop/Logic/PastHolidays.swift`
- Create: `plop/plop/Views/Settings/PastHolidaysView.swift`
- Modify: `plop/plop/Data/HolidayActions.swift` (`past(in:)` delegates to `pastHolidays`)
- Modify: `plop/plop/Views/Settings/SettingsView.swift` (row)
- Test: `plop/plopTests/PastHolidaysTests.swift`

**Interfaces:**
- Consumes: `HolidayActions.delete(_:in:)`, `tripSpend(_:)`, `totalSpent(_:)`, `formattedMoney(_:currencyCode:)`.
- Produces:
  - `func pastHolidays(_ holidays: [Holiday]) -> [Holiday]`: ended only, most recently ended first.
  - `func holidayDateSpan(start: Date, end: Date, calendar: Calendar, locale: Locale = .current) -> String`: `"<start> – <end>"`, each formatted as `Date.FormatStyle(date: .abbreviated, time: .omitted)` with the given locale, calendar and time zone. A single date when both fall on the same calendar day.
  - `PastHolidaysView()`: a pushed screen that reads `@Query private var holidays: [Holiday]`. Task 5's detail view is its link destination.

- [ ] **Step 1: Write the failing tests** (unattached `Holiday` instances, UTC calendar, `Locale(identifier: "en_US")`):

```swift
func test_pastHolidays_endedOnly_newestEndFirst() {
    let a = Holiday(name: "A", currencyCode: "JPY"); a.endDate = day(2026, 1, 10)
    let b = Holiday(name: "B", currencyCode: "JPY"); b.endDate = day(2026, 5, 10)
    let active = Holiday(name: "C", currencyCode: "JPY")
    XCTAssertEqual(pastHolidays([a, active, b]).map(\.name), ["B", "A"])
}

func test_dateSpan_range() {
    XCTAssertEqual(holidayDateSpan(start: day(2026, 3, 1), end: day(2026, 3, 14),
                                   calendar: utc, locale: en),
                   "Mar 1, 2026 – Mar 14, 2026")
}

func test_dateSpan_sameDay_singleDate() {
    XCTAssertEqual(holidayDateSpan(start: day(2026, 3, 1), end: day(2026, 3, 1),
                                   calendar: utc, locale: en),
                   "Mar 1, 2026")
}
```

- [ ] **Step 2: Run PastHolidaysTests to verify they fail**
Expected: build failure, "cannot find 'pastHolidays' in scope".
- [ ] **Step 3: Implement `PastHolidays.swift`**, and make `HolidayActions.past(in:)` return `pastHolidays(all(in:))`.
- [ ] **Step 4: Run PastHolidaysTests and HolidayActionsTests**
Expected: all pass (`test_past_returnsEndedNewestFirst_excludesActive` still green).
- [ ] **Step 5: Build `PastHolidaysView`.**
  - A `List` over `pastHolidays(holidays)` on `Palette.bg` with the title "Past holidays".
  - Each row is a `NavigationLink` to `PastHolidayView(holiday:)` (Task 5; until it lands, point it at a `Text(holiday.name)` placeholder and replace it in Task 5). The row shows:
    - the name: 16.5 semibold, `Palette.ink`, one line;
    - the date span: 13.5, `Palette.ink40`;
    - on the trailing edge, `formattedMoney(totalSpent(tripSpend(holiday)), currencyCode: holiday.currencyCode)`: monospaced digits, 15.5, `Palette.ink60`.
  - Swipe action: a "Delete" button tinted `Palette.danger`, not `role: .destructive`, so the row doesn't vanish before the user confirms. It sets `pendingDelete`.
  - The `confirmationDialog` has the title `"Delete \(name)?"`, a destructive button "Delete holiday" that calls `HolidayActions.delete` then `try? modelContext.save()` and `Haptics.success()`, a Cancel button, and the message `"Its transactions are deleted too. This can't be undone."`.
  - When the list is empty, show `"No past holidays."` in `Palette.ink40`.
- [ ] **Step 6: In SettingsView's HOLIDAY section**, below `HolidayModeRow`, add the row only when `!pastHolidays(holidays).isEmpty`: a `NavigationLink { PastHolidaysView() } label: { SettingsRow(tile: Palette.accentSoft, systemImage: "clock.arrow.circlepath", title: "Past holidays", value: "\(count)", showsChevron: false) }`.
- [ ] **Step 7: Run the full unit suite, then check in the simulator.** Start and end two trips: the row shows "2", the list is newest-ended first, and a swipe then Cancel keeps the row. Deleting one leaves "1", and that trip's expenses don't reappear in daily Home. Deleting the last one hides the Settings row.
Expected: `** TEST SUCCEEDED **` and the checks hold.
- [ ] **Step 8: Commit**

```bash
git add plop/plop/Logic/PastHolidays.swift plop/plop/Views/Settings/PastHolidaysView.swift plop/plop/Data/HolidayActions.swift plop/plop/Views/Settings/SettingsView.swift plop/plopTests/PastHolidaysTests.swift
git commit -m "List past holidays in Settings with delete"
```

---

### Task 5: Read-only past holiday page with export

**Files:**
- Create: `plop/plop/Views/Settings/PastHolidayView.swift`
- Modify: `plop/plop/Views/Settings/PastHolidaysView.swift` (link destination)
- Modify: `docs/holiday-mode/design.md` (PR split item 2: "edit name and budget" becomes "edit budget", to match the spec's lock rule)

**Interfaces:**
- Consumes: `ExportSheet(transactions:categories:holiday:)` (Task 3), `holidayDateSpan` (Task 4), `tripSpend`, `totalSpent`, `netTotal(of:)`, `groupByDay(_:calendar:)`, `donutSlices(from:)`, `holidayBannerCaption(spent:budget:currencyCode:)`.
- Produces: `PastHolidayView(holiday: Holiday)`.

- [ ] **Step 1: Build `PastHolidayView`.** It sets `.environment(\.holidayCurrencyCode, holiday.currencyCode)` on its content, so every child formats in the trip currency. It uses the holiday name as the inline navigation title and a toolbar text button "Export" that opens `ExportSheet(transactions: [], categories: categories, holiday: holiday)` in a `blurPopup`. Inside one `ScrollView`, top to bottom:
  1. `NetTotalHeader(net: netTotal(of: holiday.transactions), pill: <date span>)`;
  2. if a budget is set, the `holidayBannerCaption` line, 14pt `Palette.ink60`, centered;
  3. `DonutChart(slices: donutSlices(from: spend))` with a SPENT center styled like InsightsView's `spentCenter`, including the one-line shrink fix;
  4. `SpendLegend(spend:total:categories:)`;
  5. a `DayCard(group:)` per `groupByDay`, with the default no-op `onSelect`, so rows don't open the editor.

  `categories` comes from `@Query(sort: \ExpenseCategory.name)`. There is no Entry, no add button and no edit path.
- [ ] **Step 2: Point PastHolidaysView's link at `PastHolidayView(holiday:)`.** Add a `#Preview` using `SampleData.previewContainer()` with one ended holiday.
- [ ] **Step 3: Update the design.md PR split line.**
- [ ] **Step 4: Run the full unit suite and SwiftLint**
Run: the test command without `-only-testing`, then `swiftlint lint`.
Expected: `** TEST SUCCEEDED **`; no SwiftLint violations in touched files.
- [ ] **Step 5: Simulator check.** Open a past trip: amounts are in the trip currency, the donut and legend match that trip only, tapping a row does nothing, and Export opens the holiday-mode sheet naming the trip.
- [ ] **Step 6: Commit**

```bash
git add plop/plop/Views/Settings/PastHolidayView.swift plop/plop/Views/Settings/PastHolidaysView.swift docs/holiday-mode/design.md
git commit -m "Show a read-only past holiday page with export"
```
