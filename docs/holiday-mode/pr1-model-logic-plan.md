# Holiday Mode PR1 (Model + Logic) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the `Holiday` model and its logic, and scope every daily surface (Home, Insights, Settings export) to non-holiday transactions. No new UI.

**Architecture:** `Holiday` is a new SwiftData `@Model`, and `Transaction.holiday: Holiday?` marks membership (`nil` means daily). The active holiday is the one whose `endDate == nil`. Mutations live in a new `HolidayActions` enum (mirrors `TransactionActions`). Pure helpers in `Logic/HolidayScope.swift` do the filtering, trip aggregation and trip budget math. Daily views filter in memory with `dailyScope(_:)`.

**Tech Stack:** Swift, SwiftData, XCTest. iOS 18+.

**Spec:** `docs/holiday-mode/design.md`. Read it first. This PR covers "Data", "Logic" and "Daily mode", plus the daily half of "Export".

## Global Constraints

- SwiftData local only; no CloudKit; no new dependencies.
- No optional `Decimal` (`budget: Decimal = 0`, where 0 means no budget). No explicit `inverse:` keypath. Declare the relationship on the `Holiday` side only, mirroring `ExpenseCategory.transactions` (`ExpenseCategory.swift:18`).
- At most one active holiday (`endDate == nil`).
- Membership is by relationship, never by date range.
- Recurring generation always produces daily transactions (`holiday == nil`).
- SwiftLint clean (`swiftlint lint` from repo root).
- New files are picked up automatically (the project uses file-system synchronized groups). Don't edit `project.pbxproj`.
- Test command (from repo root):
  `xcodebuild test -project plop/plop.xcodeproj -scheme plop -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:plopTests/<Class>`

## Review Focus

1. **Starting while a holiday is already active** must throw, not create a second active holiday (Task 2 test `test_start_whenActive_throwsAlreadyActive`).
2. **Whitespace-only name** must be rejected (Task 2 test `test_start_blankName_throwsEmptyName`).
3. **A recurring occurrence generated while a holiday is active** must land in daily (Task 4 test `test_generate_whileHolidayActive_staysDaily`).
4. **Editing a holiday transaction** through `TransactionActions.update` must not detach it from its holiday (Task 3 test `test_update_keepsHoliday`).
5. **Existing on-device data** from before this PR must open without a crash and read as daily. Unit tests can't cover this. Task 5 has a manual simulator check: install `main`, add data, then install this branch over it.

---

### Task 1: `Holiday` model + `Transaction.holiday` + schema

**Files:**
- Create: `plop/plop/Models/Holiday.swift`
- Modify: `plop/plop/Models/Transaction.swift` (add property)
- Modify: `plop/plop/plopApp.swift` (schema), `plop/plopTests/TestSupport.swift` (`makeInMemoryContainer`), `plop/plop/Previews/SampleData.swift` (both containers)
- Test: `plop/plopTests/HolidayModelTests.swift`

**Interfaces:**
- Produces:
  ```swift
  @Model final class Holiday {
      var name: String
      var currencyCode: String
      var budget: Decimal = 0          // 0 = no budget
      var startDate: Date
      var endDate: Date?               // nil = active
      var createdAt: Date
      @Relationship(deleteRule: .cascade) var transactions: [Transaction] = []
      init(name: String, currencyCode: String, budget: Decimal = 0, startDate: Date = .now)
      var isActive: Bool { endDate == nil }
  }
  // Transaction:
  var holiday: Holiday?               // nil = daily
  ```

- [ ] **Step 1: Write failing tests** in `HolidayModelTests` (`@MainActor`, use `makeInMemoryContainer()`):
  - `test_init_defaults`: `Holiday(name: "Japan", currencyCode: "JPY")` gives `budget == 0`, `endDate == nil`, `isActive == true`, `transactions.isEmpty`.
  - `test_transactionHoliday_defaultsNil`: a new `Transaction` has `holiday == nil`.
  - `test_linkingTransaction_appearsInHolidayTransactions`: insert holiday and tx, set `tx.holiday = h`, save, then `h.transactions.count == 1`.
  - `test_deleteHoliday_cascadesItsTransactions_keepsDaily`: one holiday tx and one daily tx; delete the holiday and save; fetching `Transaction` returns only the daily one.
- [ ] **Step 2: Run** `-only-testing:plopTests/HolidayModelTests`. Expected: build FAIL (`Holiday` undefined).
- [ ] **Step 3: Implement** the model and property. Add `Holiday.self` to the schema in `plopApp.swift`, `makeInMemoryContainer()`, and both `SampleData` containers.
- [ ] **Step 4: Run** `HolidayModelTests`. Expected: PASS. Then run the full suite. Expected: all PASS (the schema change breaks nothing).
- [ ] **Step 5: Commit** `Add Holiday model and Transaction.holiday relationship`

---

### Task 2: `HolidayActions` (start / end / active / budget / delete)

**Files:**
- Create: `plop/plop/Data/HolidayActions.swift`
- Test: `plop/plopTests/HolidayActionsTests.swift`

**Interfaces:**
- Consumes: `Holiday` (Task 1).
- Produces:
  ```swift
  enum HolidayError: Error, Equatable { case alreadyActive, emptyName }
  enum HolidayActions {
      @discardableResult
      static func start(name: String, currencyCode: String, budget: Decimal,
                        now: Date = .now, in context: ModelContext) throws -> Holiday
      static func end(_ holiday: Holiday, now: Date = .now)
      static func active(in context: ModelContext) -> Holiday?
      static func past(in context: ModelContext) -> [Holiday]   // ended, newest endDate first
      static func updateBudget(_ holiday: Holiday, to budget: Decimal)
      static func delete(_ holiday: Holiday, in context: ModelContext)
  }
  ```
  `start` stores the **trimmed** name, sets `startDate = now`, and clamps negative budgets to 0.

- [ ] **Step 1: Write failing tests:**
  - `test_start_createsActiveHoliday`: `start(name: "  Japan  ", currencyCode: "JPY", budget: 150000, …)` gives `name == "Japan"`, `budget == 150000`, and `active(in:)` returns it.
  - `test_start_whenActive_throwsAlreadyActive`: a second `start` throws `.alreadyActive`, and only one `Holiday` is fetched.
  - `test_start_blankName_throwsEmptyName`: `name: "   "` throws `.emptyName` and nothing is inserted.
  - `test_start_negativeBudget_clampsToZero`.
  - `test_end_setsEndDate_andClearsActive`: after `end(h, now: d)`, `h.endDate == d` and `active(in:) == nil`.
  - `test_startAfterEnd_succeeds`: end one, start another; `active` returns the new one.
  - `test_past_returnsEndedNewestFirst_excludesActive`.
  - `test_updateBudget_setsValue`.
- [ ] **Step 2: Run** `-only-testing:plopTests/HolidayActionsTests`. Expected: FAIL (undefined).
- [ ] **Step 3: Implement.** `active` fetches with `#Predicate<Holiday> { $0.endDate == nil }`. If the predicate on an optional `Date` misbehaves, fetch all and filter in memory.
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** `Add HolidayActions for starting and ending holidays`

---

### Task 3: Transactions join the active holiday

**Files:**
- Modify: `plop/plop/Data/TransactionDraft.swift`, `plop/plop/Data/TransactionActions.swift`
- Test: `plop/plopTests/TransactionActionsTests.swift` (add cases)

**Interfaces:**
- Produces: `TransactionDraft.holiday: Holiday?` (init param `holiday: Holiday? = nil`, placed last). `TransactionActions.add` sets `tx.holiday = draft.holiday`. `update` leaves `tx.holiday` **untouched**. PR2's Entry passes `HolidayActions.active(in:)` into the draft on add.

- [ ] **Step 1: Write failing tests:**
  - `test_add_withHoliday_linksTransaction`: `h.transactions.count == 1` and `tx.holiday === h`.
  - `test_add_withoutHoliday_isDaily`: `holiday == nil`.
  - `test_update_keepsHoliday`: add with holiday, then `update(tx, with: draftWithoutHoliday)` still gives `tx.holiday === h`.
- [ ] **Step 2: Run** `-only-testing:plopTests/TransactionActionsTests`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** `Let transactions be added to a holiday`

---

### Task 4: Scope + trip aggregation logic, recurring pinned to daily

**Files:**
- Create: `plop/plop/Logic/HolidayScope.swift`
- Test: `plop/plopTests/HolidayScopeTests.swift`, `plop/plopTests/RecurringGeneratorTests.swift` (add case)

**Interfaces:**
- Consumes: `Holiday`, `spendByCategory`, `totalSpent`, `netTotal`, `BudgetSummary`, `CategoryBudgetProgress`.
- Produces:
  ```swift
  /// Daily transactions only (holiday == nil).
  func dailyScope(_ txs: [Transaction]) -> [Transaction]
  /// A holiday's expenses per category over the whole trip, regardless of tx date.
  func tripSpend(_ holiday: Holiday) -> [CategorySpend]
  /// Trip budget view-model: general-flavour shape against holiday.budget, no period scaling.
  func tripBudgetSummary(_ holiday: Holiday) -> BudgetSummary
  ```
  `tripSpend` reuses `spendByCategory` with a `Date.distantPast...Date.distantFuture` range. `tripBudgetSummary` builds rows like the `.general` branch of `budgetSummary` with `totalBudget = holiday.budget` and `spentBudgeted = totalSpent(spend)`.

- [ ] **Step 1: Write failing tests** (`HolidayScopeTests`):
  - `test_dailyScope_excludesHolidayTransactions`: given 2 daily and 1 holiday tx, returns the 2 daily.
  - `test_tripSpend_includesTxDatedBeforeStart`: a holiday-linked tx dated a month before `startDate` is counted.
  - `test_tripSpend_excludesIncome_andDailyTxs`.
  - `test_tripBudgetSummary_withBudget`: budget 1000 and expenses 300 + 450 give `totalBudget == 1000`, `spentBudgeted == 750`, `remaining == 250`, `isOver == false`.
  - `test_tripBudgetSummary_noBudget`: `totalBudget == 0`.
  - In `RecurringGeneratorTests`, `test_generate_whileHolidayActive_staysDaily`: start a holiday via `HolidayActions`, generate a due rule occurrence; the generated tx has `holiday == nil` and the holiday's `transactions` is empty.
- [ ] **Step 2: Run** both test classes. Expected: FAIL (undefined). The recurring test may already pass, which is fine: it pins behavior.
- [ ] **Step 3: Implement** `HolidayScope.swift`. Leave `RecurringGenerator` unchanged unless its test fails.
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** `Add holiday scope and trip aggregation helpers`

---

### Task 5: Daily surfaces exclude holiday transactions

**Files:**
- Modify: `plop/plop/Views/Home/HomeContainer.swift`, `plop/plop/Views/Insights/InsightsContainer.swift`, `plop/plop/Views/Settings/SettingsView.swift:90` (the `ExportSheet(transactions:)` argument)

**Interfaces:**
- Consumes: `dailyScope(_:)` (Task 4).
- Pass `dailyScope(transactions)` where each container hands transactions to its view. Leave the `@Query`s as they are. PR2 switches these containers on the active holiday.

- [ ] **Step 1: Apply** `dailyScope` at the three call sites. Views stay array-driven; no view tests (per CLAUDE.md). Coverage comes from `dailyScope` tests in Task 4.
- [ ] **Step 2: Full suite + lint.** Run the full `xcodebuild test` command (no `-only-testing`) and `swiftlint lint`. Expected: all tests PASS, 0 violations.
- [ ] **Step 3: Manual migration check (Review Focus 5).** Erase the iPhone 16 simulator. Install and run `main`, add 2 transactions, and quit. Build and run this branch on the same simulator. Expected: no crash, and both transactions still show on Home and Insights. Then in a DEBUG-only scratch (not committed), start a holiday and add a tx to it. Expected: it's absent from Home and Insights. Revert the scratch.
- [ ] **Step 4: Commit** `Scope daily Home, Insights and export to non-holiday transactions`
- [ ] **Step 5: Open PR** `feature/holiday-mode` to `main` using CLAUDE.md's Summary/Testing format.

---

PR2 (holiday mode UI) and PR3 (past holidays + export) plans are written after this
PR merges, against the interfaces it produces.
