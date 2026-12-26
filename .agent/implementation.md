# implementation.md — Manager Assistant: current implementation inventory

> Living document. **Statuses** (never promote without evidence): Verified complete · Implemented, not yet verified ·
> Partially implemented · Not started · Blocked · Deferred by product decision.
> Last updated: 2026-12-16 (Session 22: only the "Install-over-update failure" row was refreshed; other rows are as of Session 4 and are NOT re-verified here — see IMPLEMENTATION_STATE.md for later phases).
> Evidence levels: *CI* = analyze + `flutter test` + APK build on GitHub Actions; *Device* = owner ran the APK.
> No Dart/Flutter SDK is available to the engineering sessions, so nothing is "run locally".

## Session 23b (2026-12-25)
| Item | Status | Notes |
|---|---|---|
| Mission Phase 2 (employee_details, shifts, chat, supplier_details) | Implemented, not yet verified | CI #175 green; device check pending |
| Arabic/English across the whole app | Partially implemented | switch + direction + nav/settings only |

## Session 23 (2026-12-25)
| Item | Status | Notes |
|---|---|---|
| Mission Phase 1 (one-way dependencies, no cycles) | Implemented, not yet verified | CI #173 green; device check pending |
| Mission Phase 2 (split large screens) | Not started | |
| Mission Phase 3 (repositories over StorageService) | Not started | |
| Decimal / thousands input in money fields | Not started | Pre-existing; needs owner approval |

## 0. Session 9 features (branch `feature/ui-statements-corrections`, code `2fc661e`, build-142)
Last updated: 2026-12-05 (Session 11). CI = green for d1d0517 (run #144, build-144); build-142 (2fc661e) is the last owner-reported good APK. Owner: manually downloaded the APK and reported success (no per-feature detail).

| Item | Status | Notes |
|---|---|---|
| Account statements (supplier/customer) with preview, share sheet, copy | Implemented, CI green; owner-reported APK success, not individually confirmed | `statement_service.dart` (pure) + `statement_screen.dart`; direct-to-number sending not implemented |
| Documented amount edit + void with reason (supplier purchases/payments, customer sales/payments) | Implemented, CI green; not individually confirmed on device | `AuditEntry.correctedTo`, `editAmountWithAudit`; old and new values kept |
| Employee amount edit | Not started | employee records have void only |
| AppNetCard (title+value+words+icon) on supplier balance, customer balance, statement closing | Implemented, CI green (build-142); not individually confirmed | |
| AppNetCard on Receivables total, Brief customer receivables, Today suppliers due | Implemented, CI green (build-144, `d1d0517`); not device-tested | Today: customers-owed became a mini metric |
| Dialog controller lifecycle (`_AmountDialog`, `_ReasonDialog`) | Implemented, CI green (build-144); fixed a defect found by a test | not device-tested |
| Contrast fixes (accentStrong, textHint, nav label 12pt) | Implemented, CI green; not individually confirmed | |
| Label renames (UI only) | Implemented, CI green; not individually confirmed | parser keywords untouched |
| Widget tests for StatementScreen and the amount-edit dialog | Implemented, CI green (build-144) | void (reason) dialog and edit via real detail screens: not tested |
| Install-over-update failure | Root cause: signing cert differed per CI build (builds 142 vs 144). **Fix implemented (Phase 0): every build is signed with one permanent key from GitHub Secrets; CI fails without it and verifies the APK certificate (`810e1576…81b5`) — CI-verified (build-170, run #170) and installed on the owner's device; in-place update over build-170 awaiting owner confirmation** | `signing/EXPECTED_CERT_SHA256.txt`; Session 22 in `.agent/IMPLEMENTATION_STATE.md` |

## 0b. Phase 1 (2026-12-08, code `f013195`, build-145)
| Item | Status | Notes |
|---|---|---|
| App-wide locale/direction (`buildManagerMaterialApp`) | Implemented, CI green; not device-tested | tests use an English device locale |
| `AppSemantic` tokens | Defined, tested for uniqueness; **not applied to screens** | Phase 2 |
| Instructions screen bullets as widgets | Implemented, CI green; not device-tested | |
| Time picker Arabic labels (ص/م) | Verified in a test only | used by Phase 4 (day-start picker) |

## 0c. Phase 2 (2026-12-09, code `95d3685`, build-148)
| Item | Status | Notes |
|---|---|---|
| Commitments screen: pending sections + history + action buttons | Implemented, CI green (build-148); not device-tested | shares `CommitmentGroups` with Today |
| Arabic status labels everywhere (reminders/commitments) | Implemented, CI green (build-148); not device-tested | `status_labels.dart` |
| Recurring-rule reminder removed from recent activity | Implemented, CI green (build-148); not device-tested | owner to confirm no other place wanted |
| Drawer signature (`AppBrand.signature`) | Implemented, CI green (build-148); not device-tested | |
| Quick-action card + 9 working actions | Implemented, CI green (build-148); not device-tested | route to existing forms |
| Quick actions رد سلفة / مدفوعات أخرى | Blocked — needs owner decision | explanation dialogs only |
| Shift status card on Today | Implemented, CI green (build-148); not device-tested | `ShiftCardState` pure + tests |
| Money-first equal cards with AppSemantic on Today | Implemented, CI green (build-148); not device-tested | other screens not yet |
| AppSemantic + smaller cards on Ledger / Receivables / supplier / customer | Not started | rest of Phase 2 item 6 |

## 0d. Phase 2 item 6 + Phase 3 (2026-12-09, code `da514d9`, build-150)
| Item | Status | Notes |
|---|---|---|
| Quick actions = 9 (رد سلفة / مدفوعات أخرى removed) | Implemented, CI green (build-150); not device-tested | owner decision |
| AppSemantic on all balance cards + ledger cards | Implemented, CI green (build-150); not device-tested | |
| Accounts screen, two tabs, nav 6->5, deep links | Implemented, CI green (build-150); not device-tested | `AppNav` |
| Shifts tab in the freed nav slot | Not started — owner question | default: empty |
| Bare-route pushes of Receivables/Suppliers/Staff from brief/ledger | Unchanged | later cleanup |

## 1. Chat command pipeline (Phase B)
Flow: text/voice → `AssistantController.handle` → pending-clarification resume → `LocalCommandParser.parse`
→ (optional) Gemini → `_runLocal` (ambiguity → missing-fields → dispatch) → existing business operations.

| Item | Status | Notes |
|---|---|---|
| Quantity is not money (`٢٠ كيلو سكر`) | Implemented, not yet verified (CI) | quantity token excluded from amount candidates; Gemini single-number fallback now uses `extractSlots` too; Gemini prompt updated |
| Asks for value/day/hour instead of guessing | Implemented, not yet verified | `_missingFor` returns `amount` / `due_date` / `time`; past dates are re-asked |
| Short replies to a question (`٣٠٠`, `بكرة الساعة ٥ العصر`, `مساء`) | Implemented, not yet verified | `LocalCommandParser.extractSlots(raw, expect:, hourHint:)` merged in `_tryResumePending` |
| Dates: بكرة / بعد بكرة / بعد N يوم / يوم ٢٠ أكتوبر / ٢٠/١٠ / weekday | Implemented, not yet verified | local timezone, DST-safe (`DateTime(y,m,d+k)`) |
| Time: الساعة N + صباحا/مساء/العصر/الظهر/بالليل, ونص/وربع | Implemented, not yet verified | 1–12 without period → asks "صباحًا ولا مساءً" |
| Expected delivery (`هيجيب/هيسلم/هيورد/متوقع…`) | Implemented, not yet verified | item/qty/unit/total captured; creates Delivery + Commitment(type supplier); **no** purchase/inventory/payable until receipt |
| Reminder (`فكرني/افتكر`) | Implemented, not yet verified | person=`عام`; requires day + time; no default "tomorrow 09:00" |
| Attached waw (`محمود وخالد`) | Implemented, not yet verified | `وليد/وائل…` kept via `_waNames` allowlist |
| Duplicate-send guard | Implemented, not yet verified | identical normalized text within 8 s after a ✅ reply is not re-executed (in-memory only) |
| Tappable clarification choices (Priority 3) | Implemented, not yet verified (CI #84) | `ChoiceBuilder` + `handleChoice` + chat `_ChoiceBar`; bound to `PendingOperation.id`; stale/double taps rejected |
| Money-vs-quantity chips ("الرقم 500 تقصد بيه إيه؟") | Not started | parser currently decides by units/markers; ambiguous bare numbers ask for the amount instead |
| Today cards actions + tappable metrics | Implemented, not yet verified (CI #86) | metrics/alert open lists; per-tile "اسأل المساعد"; supplier ✔ = confirm-receipt dialog |
| "اسأل المساعد" on Today and Brief | Implemented, not yet verified | shared `AskAssistantBar` + sheet; reuses controller, choices, chat history |
| Instructions page | Implemented, not yet verified | drawer item after Settings; 8 practical sections, no claim of full phrasing coverage |
| Persistent duplicate prevention | Implemented, not yet verified | `IdempotencyService`; chat message ids + `receive:<id>`; not on other direct forms |
| Persisted message state / idempotency keys across restarts | Partially implemented | see above; keys are not stored on the transaction records themselves | 
| Confirm-before-post when expected delivery notification fires | Not started | notification only; `mark_delivery_received` is a typed command |
| Gemini / external AI | **Removed** (CI #92, not device-verified) | no API key, no `http`; legacy key purged at startup; `INTERNET` permission kept pending a voice test |
| Receivables tab (customers, credit sales, payments) | Implemented, not yet verified (CI #92) | replaces main Brief tab; Brief still in drawer; manual UI only |
| Chat commands for customers (credit sale / payment) | Not started | next step |
| Backup / restore | Not started | |
| Unknown supplier name auto-creates a supplier (delivery/purchase) | Partially implemented (pre-existing) | archived-supplier names are refused, never duplicated |

## 2. Data & navigation (Phase C)
| Item | Status | Notes |
|---|---|---|
| Supplier archive | Implemented, not yet verified | root cause: default `active` filter returned *all*. Now `filterSuppliers()` (models/supplier.dart); `suppliersMatching` excludes archived; chat refuses archived names |
| Memory cards Reminders / Commitments | Implemented, not yet verified | read-only `RemindersListScreen` / `CommitmentsListScreen` (`screens/memory_lists.dart`), empty states, widget tests |
| Notification settings | Implemented, not yet verified | `NotificationPrefs` (3 categories + lead time) wired into `ReminderService`; screen reached from AppBar of "القواعد والتنبيهات". Applies to **new** reminders only |
| Notification sound selection | Not started / limitation | Android channel sound is immutable after creation; needs a new channel id + `res/raw` sound — native work, not done |
| Bell vs settings | Documented | Bell → `NotificationDebugScreen` (status/diagnostics of reminders). Side menu "القواعد والتنبيهات" → `RulesScreen` (+ settings via AppBar `tune`). Intentionally different screens |
| Rule→category mapping | Partially | rules → `rules`, supplier deliveries → `suppliers`, rest → `reminders`; stored reminders don't keep their category, so `rescheduleAllActive` ignores the toggles (only lead time) |

## 3. Brief — roadmap only (Phase D) — Deferred by product decision
Current Brief (side menu + main screen) is **unchanged and functional**; nothing in this session implements reporting.
Future design (do not claim done): side-menu Brief → historical weekly/monthly **business statement** from stored records
(income/expenses, supplier purchases/payments/outstanding, employee advances/deductions/bonuses, attendance, commitments &
overdue) with date-range selection, subtotals and account-level detail; totals computed deterministically (AI may only explain);
main-screen Brief stays a concise overview/entry point. PDF export/printing is a later phase, explicitly out of scope now.

## 4. Platform / CI audit (Phase E)
Findings (verified by reading repo + workflow + APK analysis):
1. `android/` and `ios/` are **not committed**; CI runs `flutter create --platforms=android --org com.example` every build and patches
   manifest/gradle/proguard with `sed`/`cat >>`. ⇒ application id is `com.example.manager_assistant` (**Google Play rejects `com.example`**).
2. Release APK is signed with the per-runner **debug key** ⇒ every build has a different signature; installing over a previous build can be refused.
3. Flutter `stable` is unpinned. APK 75 vs 76/77 proved dependency/toolchain drift (plugin 2.5.0 JNI) despite `pubspec.lock`; mitigated by
   `dependency_overrides` + CI guard. Why the lock was not honoured is still unknown.
4. No `ios/`; iOS can't be built on this CI (needs macOS/Xcode). Never claim an iOS build.
5. CI now records `flutter --version` + resolved plugin version in each release's notes and targets the release at the built commit.
6. Analyzer: `--no-fatal-infos`; warnings **are** fatal (an unused private function broke build #79).
Decisions needed from the owner (not done on purpose): final application id (changing it installs as a *different* app with empty data),
and a fixed upload keystore (as a GitHub secret) before Google Play. See `استراتيجية نشر…` doc.
Statuses: reproducible platform scaffolding — Not started · fixed signing — Not started · Flutter pin — Not started (needs the version from release notes) ·
toolchain fingerprint — Implemented, not yet verified.

## 5. Verification log
| Build | Commit | CI | Device |
|---|---|---|---|
| 75 | 32df13f | green | owner baseline |
| 76 | 25dbffe | green | **black screen** (plugin drift, not parser) |
| 78 | 16e09ec | green | opens (owner confirmed) |
| 79 | 3c8a886 | **red** (unused `_relativeDate`) | – |
| 80 | 04a2849 | **red** (1 old test: `mark_attendance` mis-grouped in `_isConfident`; 66 others passed) | – |
| 81 | 6134afd | green (analyze, 67 tests, APK) — Flutter 3.47.7 / Dart 3.13.5 | not yet |
| 82 | fea404f | green (Flutter pinned 3.47.7) | owner-confirmed baseline per new vision doc |
| 83 | 8ee9a5a | red (lint warning) | – |
| 84 | 92e42e5 | green (chat choices) | owner tested: works |
| 85 | 4f6e1c8 | red (missing import) | – |
| 86 | cb5f5e7 | green (Today/Brief/instructions/idempotency) | merged → main |
| 87 | 667ebc7 (main) | green | owner confirmed |
| 88-91 | – | red (widget-test/storage-gate/name-clash/ListTile issues, see state file) | – |
| 92 | 1565f25 | green (Gemini removed + Receivables tab, 101 tests) | not yet |

## Session 5 additions (2026-11-21)
- `lib/models/customer.dart`: `opening` flag on `CreditSale`/`CustomerPayment` (additive JSON; legacy item
  «رصيد سابق» also treated as opening), `salesBetween/collectedBetween`, `weekStartSaturday`, `receivablesSummary`.
- `lib/models/commitment.dart`: optional `customerId`.
- `lib/models/employee.dart`: `payType/payRate/shiftHours/shiftPattern`, `EmployeeTip`, `workedHours`,
  `attendancePay` by pay type (monthly default unchanged).
- `lib/services/local_command_parser.dart`: customer intents/queries, `pastBias` dates, `_balanceDirection`,
  `_periodOf`, `confirm_overpay` / `opening_direction` slot answers, extra stop words.
- `lib/services/assistant_controller.dart`: `_addCustomer`, `_customerEntry`, `_customerPromise`, `_accountLookup`,
  `_customerPaymentsPeriod`, resolver without guessing, `resetGuardForTest`, `_pickOption` fix, slot answers beat
  "new command" detection during a pending question.
- `lib/services/storage_service.dart`: `mutateCustomer` (serialised read-modify-write).
- `lib/screens`: brief (receivables section), instructions (customers), employee details (pay type, shifts, tips),
  chat (voice fills the field only).
- `.github/workflows/build-apk.yml`, `ios-compat.yml`, `tool/ios_inject_plist.sh`, `codemagic.yaml`.

## Field-driven deployment work — 2026-11-24

Working branch: `feature/field-driven-v2-implementation`, based directly on `feature/field-driven-v2` (`052c96c`).

The branch audit confirmed SharedPreferences as the persistence layer and found the major requested capabilities already present: validated backup/restore with safety backup, independent shift close plus optional business-day consolidation, shortage tracking, local café profile/logo, renamed Arabic navigation terminology, and financial audit entries. These existing systems were retained.

New implementation: daily-closing detail now exposes an expandable full `TotalsView` for every shift, not only a single net-cash line. UI tests were updated to cover the individual shift breakdown and to avoid flaky lazy-list/animation timing assumptions.

Verification must be read from the CI run against the latest branch HEAD. Run #99 is not green (analyze passed; 256 tests passed, 8 failed). Run #100 targeted an earlier commit than the final follow-up changes. Do not report a verified APK until a fresh run on the final HEAD passes.

## Field-driven branch — final CI and owner installation (2026-11-29)

The Build #124 field-screen widget failures were investigated from the actual Actions logs. The tests were updated to wait for SharedPreferences-backed UI writes using the established `runAsync` + pump synchronization pattern (`570c423`).

Final verification: GitHub Actions [run #129](https://github.com/moamenessamseja-web/manager-assistant-ready/actions/runs/46233890657), source commit `289c04a`, succeeded end-to-end: Flutter analyze, **264 automated tests**, APK build, APK inspection, and release publication. The owner confirmed manual download and installation.

Release: https://github.com/moamenessamseja-web/manager-assistant-ready/releases/tag/build-129  
Package: `com.moamen.manager_assistant` · version `1.3.1` · versionCode `129`  
SHA-256: `b0b1bce6fc5b10b237ff2d07b8a3ab2db3a2768cac3cc473f1c4ae86c5255af8`

The verbatim owner brief and the later shift-closing correction are preserved in `.agent/BRIEF.md`. Prior pending statements above are historical snapshots; this section records the final verified result for this branch state.


## Session 9 additions (2026-12-04)
| Item | Status |
|---|---|
| Supplier/customer account statement + share | Implemented, not yet verified |
| Edit amount with reason (supplier purchase/payment, customer sale/payment) | Implemented, not yet verified |
| Void supplier purchase/payment with reason | Implemented, not yet verified |
| Contrast fixes + AppNetCard (supplier, customer, statement) | Implemented, not yet verified |
| AppNetCard on brief/today/receivables | Not started |
| Direct WhatsApp-to-number send | Deferred by product decision (needs owner decision) |


## Phase 7 — app icon (session 20, 2026-12-13)
| Item | Status |
|---|---|
| Legacy launcher icons (48–192px, rounded square, transparent surround) | Implemented, CI green (build-157), verified inside the APK, not device-tested |
| Adaptive icon (foreground inside 66dp safe zone + extended background) | Implemented, CI green, verified inside the APK, not device-tested on a real launcher |
| Workflow step copying `branding/android-res` over the default icons | Implemented, CI green |
| Themed (monochrome) icon / round icon / notification small icon | Not started |

## Phase 6 — receipt image + Friday summary + week insights (session 19, 2026-12-12)
| Item | Status |
|---|---|
| Closing receipt as text (shared source with the image) | Implemented (build-156); owner-confirmed on device (general "great") |
| Closing receipt as PNG (RepaintBoundary -> temp file -> share) with café name/logo + «إدارة وتنظيم بواسطة مساعد الإدارة» | Implemented; PNG generation covered by test, share sheet/look not device-tested |
| Receipt for already-closed shifts / daily closing | Not started (needs decision: numbers would be "now", not "at close") |
| Friday 10:00 notification, fixed text, no numbers (8 pre-scheduled instants, refreshed on app start) | Implemented, CI green (fake backend), not device-tested (needs notification + exact-alarm permission) |
| Switch «ملخص الجمعة» (default ON) | Implemented, CI green, not device-tested |
| Notification tap opens the weekly report | Not started (tap just opens the app) |
| Weekly report: best sales day (closed shifts, cash+credit) | Implemented, CI green, not device-tested |
| Weekly report: explicit absence days per employee | Implemented, CI green, not device-tested |

## Phase 5 — «وصّي الموردين» (session 18, 2026-12-12)
| Item | Status |
|---|---|
| Group outstanding shortages (pending/ordered) by supplier + «بدون مورد» group | Implemented (build-153); owner-confirmed on device (general "good") |
| Per-supplier message preview (item/qty/unit/note, selectable items) | Implemented, CI green, not device-tested |
| Share / copy of the previewed text | Implemented (SharePlus + clipboard); share sheet not covered by tests, not device-tested |
| «تم الطلب» after owner confirmation (pending -> ordered, history note) | Implemented, CI green, not device-tested |
| No effect on supplier accounts | Verified by test (supplier JSON + `balanceDue` unchanged), CI green |
| Direct WhatsApp-to-number / editable message template | Not started (out of scope) |

## Phase 4 — shift handover (session 16, 2026-12-10)
| Item | Status |
|---|---|
| Day-start full time picker (hour+minute, ص/م) | Owner-confirmed on device (build-151/152, no per-feature detail) |
| Mandatory reason when counted != expected | Owner-confirmed on device (build-151/152, no per-feature detail) |
| Shift optional fields (staff, custodian, planned times) | Owner-confirmed on device (build-151/152, no per-feature detail) |
| Handover sheet after close | Owner-confirmed on device (build-151/152, no per-feature detail) |
| Opening-line info (item 1) | Implemented (build-152); owner-confirmed on device (general "good") |
| Absence in day close (item 5) | Implemented (build-152, explicit absences + `AttendanceRules`); owner-confirmed on device (general "good"); lateness still not modelled |
| Reopen shift/day with audit (item 7) | Implemented (build-152); owner-confirmed on device (general "good") |
