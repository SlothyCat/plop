# Holiday Mode — Design

Status: Approved · Date: 2026-12-05

## Intent and the why

The user wants to track a holiday's spending **separately from daily life**. While
they're away, the app should *be* a holiday tracker: every expense they log goes to
the trip, and Home and Insights show only the trip. A big holiday shouldn't distort
their normal monthly numbers or budget, and the trip should get its own "where did
the money go" donut. Holidays don't follow month boundaries: the user starts one
and ends it whenever they choose.

Success means the user flips one switch at the start of the trip, then logs
expenses exactly as they always do, without tagging or choosing anything. When they
get home they flip it back and their daily app is untouched. The trip stays around
to look back on and export.

## Goals

- A **Holiday mode** toggle in Settings that **persists** across app launches and
  restarts until the user turns it off.
- Starting a holiday asks for **name**, **currency** and an **optional total budget**
  in one sheet.
- While on: **Home, Insights and Entry are holiday-only.** Entry saves to the
  holiday automatically. Home and Insights show only that holiday's transactions,
  over the whole trip.
- The holiday uses **its own currency**, chosen at start. The daily currency is
  unchanged and comes back when the holiday ends.
- Holiday spending is **excluded** from daily Home, Insights, budget and export.
- Ending the holiday (toggle off, then confirm) files it as a **past holiday** that
  can be opened later to **view** its insights (view-only; an ended holiday cannot be
  resumed). Its data is kept.
- A holiday can be **exported to Google Sheets on its own**.
- Supports many holidays over time, each with a name.

## Non-goals

- Currency conversion between holiday and daily currency (no conversion anywhere in
  the app; existing constraint).
- Per-category budgets for a holiday (the trip budget is a single total).
- Separate category sets per holiday. Holidays use the existing categories.
- Scheduled or automatic start and end dates. The user ends the trip manually.
- Recurring transactions inside a holiday.
- Moving existing transactions between daily and a holiday.

## Anti-goals (would be a failure even if it "works")

- Accidentally logging a daily coffee into the trip, or a trip dinner into daily,
  because the mode isn't obvious. The current mode must always be visible on
  Home and Insights.
- Holiday amounts leaking into daily monthly totals, daily budget progress, or
  daily export.
- Ending a holiday loses its data.
- Holiday mode state lost on relaunch.

## Constraints

- Follows CLAUDE.md: SwiftData local only, no new dependencies, TDD for logic,
  stateless OAuth export, light palette, no emoji or decorative art.
- **There is no handoff screenshot for this feature.** `design_handoff_plop/` has
  no holiday screens. The UI must be built from the existing visual language: the
  `SettingsRow` tile rows, `BlurPopup` sheets as used by Export, Currency and Budget,
  the palette, and the existing Home and Insights components. This is flagged per
  CLAUDE.md's "match the handoff" rule; no screenshot exists to diverge from.
- SwiftData gotchas (see memory): no optional `Decimal`, no explicit `inverse:`,
  avoid ObjC/SwiftUI-colliding model names.

## What the user decided

| Topic | Decision |
|---|---|
| How expenses get assigned | Automatically, by the persistent mode. No per-expense choice. |
| End date | None up front; the user ends it when they choose. |
| Past holidays | Kept, can be opened to view their insights (view-only, not resumable). |
| Naming | Each holiday has a name; many holidays over time. |
| Daily numbers | Holiday spending is excluded from daily insights and budget. |
| App while on holiday | Home and Insights show only the holiday until mode is turned off. Settings works as normal. |
| Currency | Chosen when the holiday starts. |
| Budget | Optional single total, entered at start in the same sheet as name and currency. |
| Where the switch lives | A toggle in Settings. |
| Export | A holiday exports on its own, separate from daily. |

## How it works

### Data

- New `@Model` **`Holiday`**: `name: String`, `currencyCode: String`,
  `budget: Decimal = 0` (0 means no budget), `startDate: Date`, `endDate: Date?`
  (nil means active), `createdAt: Date`.
- `Transaction` gains **`holiday: Holiday?`**. `nil` means daily. Declare the
  relationship on one side only (the `Holiday.transactions` side with
  `deleteRule: .cascade`, or the transaction side; builder's choice, but no explicit
  `inverse:`). Adding an optional relationship should be a lightweight migration.
  Builder verifies that existing data survives.
- **The active holiday is the one `Holiday` with `endDate == nil`.** This is the
  persisted source of truth for "holiday mode is on". It lives in SwiftData, not
  `@AppStorage`, so the mode and its data can't disagree. At most one can be active;
  the start action enforces this.
- **Membership is by relationship, not by date.** A flight booked before the trip
  and logged with an earlier date still belongs to the trip if it was logged in
  holiday mode.
- Add `Holiday.self` to the schema in `plopApp.swift`.

### Logic (unit-tested, `Data/HolidayActions.swift` + `Logic/`)

- `startHoliday(name:currencyCode:budget:)` refuses if one is already active and
  trims or validates the name (non-empty).
- `endHoliday(_:)` sets `endDate = .now`.
- `activeHoliday(in:)` lookup.
- A daily-scope filter (`holiday == nil`) and a holiday-scope filter, used by Home,
  Insights, budget progress and export so daily never sees holiday rows.
- Trip totals and category aggregation over a holiday's transactions (reuse
  `SpendAggregation` where possible), and spent vs. trip budget.
- Holiday sheet building for export (below).

### Settings

- New section near the top with a **"Holiday mode" row containing a `Toggle`**.
  - **Off to on:** opens the **Start holiday** sheet (`BlurPopup`) with Name
    (text), Currency (same `currencyChoices` list and flag rows as the Currency
    picker; defaults to the daily currency), and Budget (optional amount, uses
    `parseBudgetAmount`). Start is disabled until the name is non-empty. Cancel or
    dismiss flips the toggle back off and creates nothing.
  - **On to off:** confirmation "End *<name>*?" Confirming ends the holiday; cancel
    leaves it on.
  - While on, the row's subtitle shows the holiday name.
- **"Past holidays" row** (hidden when there are none) pushes a list of ended
  holidays, newest first, showing name, date span and total. Tapping one opens a
  **read-only** view with the trip's transaction list and donut, plus an Export
  action. Delete from the list (swipe, with confirm) removes the holiday and its
  transactions. *(Delete is my call; without it the list only grows.)*
- *My call:* while a holiday is active, tapping the row's label (not the toggle)
  lets the user edit the **budget** only. **Name and currency are locked** once the
  holiday starts: currency so logged amounts keep their meaning, name because it
  identifies the holiday's spreadsheet in Drive (renaming would orphan it).
- *My call:* past holidays are fully **read-only**, including their transactions
  (no edit, no add). Ended holidays cannot be resumed.
- Daily **Currency** and **Set budget** rows keep editing daily settings even while
  on holiday.
- Category reassign/delete counts include trip expenses (they are affected too).

### Home (holiday mode)

- A **holiday banner** at the top shows the holiday name and, if a budget is set,
  spent of budget (e.g. "¥84,200 of ¥150,000"). It uses palette colors only, with
  no art. This is the always-visible mode marker.
- The list shows **only that holiday's transactions**, grouped by day as today.
  There's no week/month/year filter: the period is the whole trip. The header total
  is the trip total.
- Amounts are formatted in the **holiday currency**.
- Tapping a row edits it as today; it stays in the holiday.

### Insights (holiday mode)

- The same banner.
- The donut and legend cover **all of the holiday's expenses**. The
  week/month/year toggle is hidden.
- If a trip budget is set, budget view behaves like the existing **general (total)
  budget** flavour against the trip budget. Per-category budgets are ignored.
  Otherwise it's spend-only.
- Holiday currency formatting.

### Entry (holiday mode)

- Saves with `holiday = activeHoliday`.
- Amount display and keypad decimals use the **holiday currency**
  (`currencyFractionDigits`).
- *My call:* the **recurring option is hidden** in holiday mode (recurring is
  daily-life, and a generated rent payment must never land in the trip).
- *My call:* the **expense/income toggle stays**, because refunds and cash
  reimbursements happen on trips. Holiday income shows in Home's list and net
  total but not in the donut, the same as daily.
- Editing an existing transaction keeps whatever holiday it already has. Mode
  doesn't reassign it.

### Daily mode

- Home, Insights, budget progress and daily export all use the daily-scope
  filter (`holiday == nil`). Nothing else changes.
- **Recurring generation** always creates daily transactions (`holiday = nil`),
  whatever the mode.

### Export

- The **Export** sheet in Settings depends on mode:
  - Daily mode: unchanged (month stepper), daily transactions only.
  - Holiday mode: exports the **active holiday** as a whole. No month stepper;
    the sheet names the holiday.
- The past holiday view has its own Export action for that holiday.
- *My call on destination:* each holiday gets its **own spreadsheet** in the
  existing `plop` Drive folder, named `plop holiday – <name> (<start yyyy-MM-dd>)`.
  The start date avoids name collisions. It has a single tab with the same
  transaction columns as the monthly tabs; the budget section shows **only the trip
  budget total** (omitted if none), never daily per-category budgets. Re-exporting overwrites that tab, matching how
  monthly re-export behaves today.
- Same stateless OAuth flow. `SheetsClient` needs a path for a named spreadsheet
  plus a single tab alongside the existing year/month path.

## Suggested PR split

1. **Model + logic:** `Holiday`, `Transaction.holiday`, schema, actions, daily and
   holiday filters, aggregation and budget math, daily views and export switched
   to daily scope, recurring generator pinned to daily. Tests for all of it.
2. **Holiday mode UI:** Settings toggle, start sheet, end confirm, edit budget
   (name and currency stay locked), banner, holiday-scoped Home, Insights and
   Entry, currency plumbing.
3. **Past holidays + export:** past list and detail, delete, holiday export (sheet
   builder plus client path).

## Left to the builder

- Exact SwiftData predicate versus in-memory filtering for the relationship scope.
- How the active holiday and its currency are threaded into views (environment
  value versus container queries).
- Banner layout details and copy, within the palette and existing components.
- Where the shared currency-formatting parameter is introduced so daily and
  holiday formatting share code.
