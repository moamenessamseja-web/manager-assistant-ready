# Handoff — SESSION 23b (2026-12-25) — read this block first
- **Newest CI-green: `build-175` = `bd8cfc3`** on `refactor/phase2-screens` (Phase 1 + 2). Not device-tested, NOT merged.
- Do not: merge without owner approval; start Phase 3 before the device check; grow the four split screens past 500 lines (guard test).

# Handoff — SESSION 23 (2026-12-25) — read this block first
- **Newest CI-green: `build-173` = `acfda03`** on `refactor/phase1-untangle` (mission `mission_2026-12-25.md`, Phase 1). Not device-tested, NOT merged to main.
- Waiting on owner: device check, merge approval, decimal-money fix (see IMPLEMENTATION_STATE Session 23), meaning of "screens must not import screens".
- Do not: add upward imports or cycles (guard test); use fixed past dates in tests that reach `NotificationService.scheduleSeries`; commit keys/tokens (repo is PUBLIC).
- Next: Phase 2 (split employee_details and shifts; no behaviour/text change).

# Handoff — SESSION 22 (2026-12-16) — read this block first
- **Phase 0 (stable signing) is implemented and CI-green: `build-170` = `5587106`** (run #170, SHA-256 `9c5cb5f9…e1fb`), branch `feature/phase0-stable-signing` = everything from phases 1-9 + signing. Owner approved fast-forwarding it into `main`; the main build must carry the same certificate fingerprint (**`810e157600d8b4f8f9465f05398e9283fc0fd83dcc2a758cdd7cfedf328881b5`**, also in `signing/EXPECTED_CERT_SHA256.txt` and in every release's notes).
- Owner-confirmed on device: `build-164` (phase 9) tested "good job"; `build-170` installed after uninstalling the old versions. **Still unconfirmed:** a newer build installing over `build-170` (the main build) — ask for that result.
- The key + 4 secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) exist in GitHub; secrets are write-only. The owner holds the keystore backup. Never print, commit or log them; never regenerate the key.
- Do not: touch the signing steps without re-reading the lessons in IMPLEMENTATION_STATE Session 22; scan `android/` in guard tests (use `git ls-files`); push to `main` twice in a row (a new push cancels the running main build); edit generated `android/` by hand.
- If a build fails with `[SIGNING]` in `build_log.txt`: read the message — missing secret, wrong key fingerprint or APK cert mismatch. Maven 429 = transient, re-run.
- Customer instructions for the one-time reinstall: `signing/CUSTOMER_REINSTALL_AR.md`. README.md/README_AR.md now describe the final version (backup/restore, sharing, signing).

# Handoff — SESSION 21 (2026-12-13/14) — read this block first
- **Newest CI-green: `build-164` = `f935bae`** on `feature/phase9-split-big-files` (= phase 8 + file split; run #164; SHA-256 4601a06d…29c6; **not device-tested**). Phase 8 alone: `build-163` = `ff651e0` on `feature/phase8-relative-dates-shifts` (SHA-256 3fb056dc…fd6e; not device-tested). Last owner-confirmed on device: `build-157` (`2da0777`, tag `baseline-build-157-user-confirmed`).
- Phase 8 in code: friendly relative dates in on-screen lists only (`lib/design/format.dart`); configurable shift definitions (`shift_definitions.dart` + `shift_definitions_form.dart`, pref `shift_definitions`, backup scalar `s`). Phase 9: `local_command_parser.dart` and `assistant_controller.dart` split into same-library `part` files (`services/command_parser/`, `services/assistant/`).
- Do not: put a relative date in anything saved/shared (receipt, statement, chat reply, backup, audit text); turn the parts into separate libraries or rename their members without re-running the analyzer + CI; edit a part file's `part of` line; add a Dart file in `services/command_parser/` or `services/assistant/` without registering it with `part '...';` in the main file (the guard test fails on orphans); touch signing without the owner.
- Tooling tip: a real Dart SDK can be fetched from the conda-forge mirror (allowed domain) and used for `dart analyze` of pure-Dart-ish files (stub `uuid`) and for running the parser on a corpus — see IMPLEMENTATION_STATE session 21 for the method. Before any future refactor of the parser, save its output on a corpus first and diff after.
- Test-mechanics lessons (cost 4 CI runs): a lazily built ListView tile is not found until scrolled to; a widget can be built yet outside the viewport (tap warns "would not hit test") — rebuild the screen with a fresh key instead of chasing scrolls; `cut -c` on Arabic text breaks UTF-8 in shell output (use Python slicing).

# Handoff — SESSION 20 (2026-12-13) — read this block first
- **Newest CI-green: `build-157` = `2da0777`** on `feature/phase7-app-icon` (run #157; SHA-256 b9c90fe9…2731; **not device-tested**; icon files verified inside the APK). Last owner-confirmed on device: `build-156` (`fedcb2b`, Phase 6, owner said great).
- Phase 7: owner's artwork -> adaptive + legacy launcher icons in `branding/android-res`, copied by a workflow step before the build. Regenerate with `branding/generate_android_icons.py`. Signing/appId/permissions untouched.
- Do not: edit generated `android/` by hand (it is regenerated); put the icon anywhere except `branding/android-res`; touch signing without the owner. Next: Phase 8 after the owner approves the icon. Token in `cloud` should be rotated.

# Handoff — SESSION 19 (2026-12-12) — read this block first
- **Newest CI-green: `build-156` = `fedcb2b`** on `feature/phase6-receipt-friday` (run #156; SHA-256 40063f13…451f; **not device-tested**). Last owner-confirmed on device: `build-153` (`1313999`, Phase 5, owner said good).
- Phase 6 in code: closing receipt text+PNG (from the handover sheet), Friday 10:00 fixed-text notification (8 pre-scheduled absolute instants, switch in notification settings, default ON), weekly-report lines (best sales day + explicit absences per employee).
- Do not: use `matchDateTimeComponents`/wall-clock-in-`tz.local` scheduling (tz.local is UTC); infer absence from missing attendance; put numbers in the Friday notification; merge to main. Phase 7 (icon) needs owner approval before touching the workflow/signing. Token in `cloud` should be rotated.

# Handoff — SESSION 18 (2026-12-12) — read this block first
- **Newest CI-green: `build-153` = `1313999`** on `feature/phase5-supplier-orders` (run #153: analyze + tests + APK passed; SHA-256 fc223138…b06f; **not device-tested**). Last owner-confirmed on device: `build-152` (`8909872`, Phase 4 complete; owner said it is good).
- Phase 5 («وصّي الموردين») done in code: shortages grouped by supplier -> message preview -> share/copy -> confirmed «تم الطلب» (pending -> ordered only). Entry: النواقص -> «وصّي الموردين».
- Do not: merge to main; make sharing auto-mark items as ordered; add any supplier-account/money effect; send WhatsApp automatically. Phase 6 next (check `NotificationService` timezone/exact-alarm first). Token in `cloud` should be rotated.

# Handoff — SESSION 17 (2026-12-12) — read this block first
- **Newest CI-green: `build-152` = `8909872`** on `feature/phase4-shift-handover` (run #152: analyze + tests + APK passed; SHA-256 5fa18246…e9af; **not device-tested**). Last owner-confirmed on device: `build-151` (`806c61b`, installed manually).
- Owner decisions (2026-12-11): item 1 YES (opening line); item 5 = explicit absence recorded on the employee screen, one unified rule (absence is never inferred from "no attendance"); item 7 = approved design + day reopen allowed + extra confirmation before reopening.
- Built: `AttendanceRules` (present / absent-recorded / unrecorded), `Employee.absences` + "غياب" action + rows in attendance tab, `DailyClosing.attendance` snapshot (+ stale on change), reopen last shift / last day with mandatory reason and full old snapshot in the audit log, opening line «اتقفل على X وبتفتح بـ Y (فرق Z)». Today/Brief/assistant now say "لسه ما سجلوش" vs "غياب مسجّل".
- Known limits: attendance keys are the **calendar** day (pre-existing), while day close uses the business date, so a check-in after midnight but before day start lands on the next calendar key. Absence has no effect on pay. Lateness is not modelled. Not device-tested. Token in `cloud` should be rotated.

# Handoff — SESSION 16 (2026-12-10) — read this block first
- **Newest CI-green: `build-151` = `806c61b`** on branch `feature/phase4-shift-handover` (not device-tested). Last owner-confirmed on device: `build-150` (`da514d9`).
- Phase 4 done in code: items 2, 3, 4, 6 (time picker for day start, mandatory reason on cash variance, optional shift fields, handover sheet). NOT done: item 1 (optional line), item 5 (absence: needs owner rule), item 7 (reopen with audit: design approval first).
- Do not: merge to main; implement item 7 before the owner approves the design; invent lateness. Owner: keep a JSON backup before installing (signing key still differs per build). Token in `cloud` should be rotated.


# Handoff — SESSION 15b (2026-12-09) — read this block first
- **Newest CI-green: `build-150` = `da514d9`** (not device-tested). Last owner-confirmed on device: `build-148`.
- Phase 2 complete in code (9 quick actions; AppSemantic everywhere balances show) and Phase 3 done (Accounts two tabs, nav 5 items, deep links via `AppNav`).
- Next: owner tries build-150 (Accounts tabs, nav, cards), then Phase 4 (shift handover flow). Do not merge to main; token in project file `cloud` should be revoked/rotated.

# Handoff — SESSION 15 (2026-12-09) — read this block first
- **Trust: `build-145` = `f013195`** (owner installed, said excellent). Phase 2 code is on the branch (`95d3685` at time of writing); runs #146/#147 were RED (causes in IMPLEMENTATION_STATE) — do not use them. **Newest CI-green: `build-148` = `95d3685` (not device-tested)** — this is the one for the owner to install (JSON backup first).
- Phase 2 = commitments screen, quick-action card, shift card, money-first Today. Two quick actions (رد سلفة، مدفوعات أخرى) are deliberately placeholders until the owner decides their financial meaning.
- Do not: merge to `main`; touch workflow signing (Phase 0 is with the owner); invent financial logic in quick actions.
- Token in project file `cloud`: used only via a transient header; owner should revoke/rotate it.

# Handoff — SESSION 14 (2026-12-08) — read this block first
- **Newest CI-green: `build-145` = `f013195`** (Phase 1 done, not device-tested). Phase 2 is next; Phase 0 (signing) is handled by the owner with another Claude session (GitHub Secrets) — do not touch the workflow signing without his go-ahead.
- Phase 1 changed app-wide direction handling (`lib/app_shell.dart`). If anything looks mirrored or odd on a device, start there. `AppSemantic` exists but is unused until Phase 2.
- The owner asked NOT to read his other repos (Flutter-App-Template, Flutter-Android-Build) for now: they are large and burn the quota.

# Handoff — SESSION 12 (2026-12-05) — read this block first
- **Next task: execute `.agent/NEXT_PROMPT.md` (v2, 2026-12-08)** (owner approval of the prompt and of Phase 0 is still pending). Phase 9 (file split) is deliberately last.
- **Known blocker for customer updates:** every CI build is signed with a different key (cert SHA-256 differs between build-142 and build-144; no signing config in the workflow). Users must uninstall to install a new build, which loses local data unless they export a JSON backup first. Fix = Phase 0 (fixed keystore via GitHub Secrets; never commit the keystore).
- build-144 (`d1d0517`): CI green, installed manually by the owner OK. Untouched since: code is identical; only docs commits after it.

# Handoff — SESSION 11 (2026-12-05) — read this block first
- **Newest CI-green: `build-144` = commit `d1d0517`** (branch `feature/ui-statements-corrections`). Not device-tested. **Last owner-reported good APK: `build-142` / `2fc661e`.** Keep a JSON backup before installing build-144.
- **Distrust:** run #143 / `08e6bc9` (red), run #141 / `efb4635` (red).
- New: AppNetCard on Receivables, Brief (customer receivables), Today (suppliers due); dialog controller-lifecycle fix in `void_dialog.dart`; new widget tests. Details: top of IMPLEMENTATION_STATE.md.
- **Do not:** merge into `main` without the owner's explicit approval; push to `main` to trigger CI (use workflow_dispatch on the branch).
- **Open:** on-device look at the new cards; employee amount edit; install-over-update failure; direct WhatsApp-to-number. Rotate the token from the `cloud` project file.

# Handoff — SESSION 10 (2026-12-04) — read this block first
- **Trust / test: `build-142` = commit `2fc661e` (run #142, CI green)** on branch `feature/ui-statements-corrections`. The owner manually downloaded this APK and reported it succeeded (scope of what he tried not specified). Later commits on the branch are docs-only.
- **Distrust:** run #141 / `efb4635` (red). Anything not marked CI-green in CHANGELOG.
- **Do not:** merge into `main` without the owner's explicit approval; push to `main` to trigger CI (use workflow_dispatch on the branch).
- **Open:** AppNetCard on brief/today/receivables; widget tests for StatementScreen + edit dialog; install-over-update failure undiagnosed; employee amount edit absent; direct WhatsApp-to-number not implemented. Full list: top of IMPLEMENTATION_STATE.md.
- The token in the project file `cloud` should be rotated by the owner.

# Handoff — SESSION 9 (2026-12-04)
- Work branch `feature/ui-statements-corrections` (from `main` e07f42d). Do not merge without owner approval. Test `build-142` (commit 2fc661e, green) — the newest green build of this branch; keep a JSON backup before installing (in-place update unverified).
- New: statements (supplier/customer) via share sheet, edit/void with reason for supplier & customer amounts, AppNetCard, contrast fixes, renamed labels. Details: top of IMPLEMENTATION_STATE.md.
- Distrust: anything not marked CI-green in CHANGELOG; nothing here is device-tested.

# Handoff — SESSION 5 (2026-11-21) — read this block first

- Work branch: `feature/customer-receivables-commercial` (from `d2a17ef` = Build #93). **Do not merge to `main`
  without the owner's explicit approval.** Full evidence table: top of `IMPLEMENTATION_STATE.md`.
- **UPDATE (owner decision, later same day): signing/keys work was DROPPED.** The workflow now builds a plain release
  APK (Flutter default debug key) and publishes it as a GitHub Release (pre-release on non-main branches). No secrets,
  no artifact. Build #97 = commit `cb39da8`, green (analyze + 190+ tests + build). Employee deduction/bonus commands
  now execute (were detected but not dispatched). Evidence-table rows about signing are historical.
- Owner actions: (1) revoke the broad-scope GitHub token shared in chat; (2) install build-97 and test on a phone.
- Each CI build may carry a different debug signature → uninstall the previous build before installing the next.

# Handoff — start here

Read this first. For full detail on any claim below, see `.agent/IMPLEMENTATION_STATE.md`
(the authoritative, continuously-updated engineering log). The current mission's original text
is preserved at `.agent/mission_2026-10-16.md`.

## Where things stand right now

> **UPDATE 2026-10-17 (Session 4):** the owner's starting point is now commit **`32df13f` = Build 75**
> (tag `baseline-build-75-user-confirmed`). `main` HEAD `25dbffe` = Build 76 is **untrusted** (owner
> reported wrong behavior; tag `build-76-untrusted`). Work continues on branch `phase-b/from-32df13f`.
> See "Session 4" in `.agent/IMPLEMENTATION_STATE.md` for the review findings and next steps.
> Black-screen cause + fix: see "Build 76 black screen" in the state file. Test the newest green branch build (**`build-92`** (branch; Gemini removed + Receivables tab; `main` = build-87 is the last owner-confirmed one) — earlier: **`build-86`** = chat choices + Today/Brief assistant + instructions + persistent idempotency; `build-84` was owner-tested OK; `build-82` = confirmed baseline) first. Build 78 was the black-screen fix and opens fine; 81/82 add Phases B+C. Do NOT merge to `main` before the owner confirms on device.
> The text below predates this and is kept for history.

- **User-confirmed working baseline:** commit `9f904c6`, tag `baseline-build-66`, GitHub release
  `build-66`. The user manually installed this exact APK and confirmed it works. Never
  force-push or rewrite history over this commit.
- **Current recommended starting point:** commit `003d8cb`, tag `baseline-build-74-ci-verified`,
  GitHub release `build-74`. Identical application behavior to build #66 — the only difference
  is CI now actually runs `flutter analyze` + `flutter test` before building (it never did
  before this was fixed; see "Gotchas" below). Build #74 is genuinely green: analyzer clean
  (0 errors/warnings), 46/46 tests pass, APK built successfully.
- `main` is currently at `003d8cb`, same as the tag above.

## The active mission

`.agent/mission_2026-10-16.md` — 12-phase brief covering: fixing chat command understanding
(highest priority), automatic reminders/commitments being over-eager, supplier archiving,
notification settings vs. notification center confusion, the Memory screen's Reminders/
Commitments cards not navigating, documenting (not yet building) the Brief feature's future
report roadmap, confirming offline+API-key both work, auditing Android/iOS build scaffolding,
and fixing CI test reliability.

**Only Phase A (baseline verification, safety references, this documentation) is done.**
Phases B-F — the actual feature and bug-fix work (items 1-5, 8's fixes if any are warranted,
and 9's new tests) — **have not been started.** `.agent/IMPLEMENTATION_STATE.md`'s "Future /
deferred roadmap" section has the per-item breakdown and what little Phase-A investigation
already happened (mainly item 8: confirmed `android/` was never committed on purpose, and `ios/`
has simply never existed — neither is an accidental deletion).

## Gotchas learned this session — read before you re-debug these

1. **`android/` and `analysis_options.yaml` are never committed** — CI regenerates them every
   run via `flutter create --platforms=android ...`. This used to silently regenerate a default
   `test/widget_test.dart` too, which referenced a nonexistent `MyApp` class (the real root
   widget is `ManagerApp`) and would fail `flutter analyze`. Fixed: that step now deletes
   `test/widget_test.dart` right after `flutter create` runs, every build.
2. **`flutter analyze` runs with `--no-fatal-infos`** — there are 55 pre-existing style-only
   lints (`prefer_const_constructors` etc.) from before analyze was ever enforced. Fixing those
   is a legitimate future cleanup, but it's a broad, unrelated refactor for any single feature
   task — don't let it block an unrelated change. Real errors/warnings still fail the build.
3. **An unresolved oddity**: a `StorageService.setApiKey` call (goes through a static
   `_serialize`/`_gate` write-queue) did not appear to execute at all when invoked from inside a
   `testWidgets` callback — not just slow, genuinely never resumed even after 20 real 100ms
   pumps. The identical call works reliably from plain `test()` functions in the same file. Full
   diagnostic trail is in `.agent/IMPLEMENTATION_STATE.md` under "CI gap closed", builds #70-73.
   Never got to the bottom of it with print-statement debugging alone; needs real Dart tooling
   (debugger/DevTools). The regression guard it was going to strengthen was narrowed to avoid
   that path instead (`test/storage_and_error_test.dart`, the Gemini-key `testWidgets` test) —
   it still catches the actual regression (the Settings field being deleted) without depending
   on the unresolved interaction.
4. **No Flutter/Dart SDK in a plain `bash_tool` sandbox** — `flutter`/`dart` both report "not
   found". All verification has to go through pushing to `main` and polling the GitHub Actions
   API / downloading `build_log_tail.txt` from the `debug-N` release GitHub Actions publishes on
   failure (`if: failure()` step in the workflow). Budget real wall-clock time for this — each
   round trip is roughly 1.5-3 minutes.
5. **A failed `flutter analyze`/`flutter test` step correctly skips the later `Build APK` step**
   (no `if:` conditions on any step) — so a red build genuinely produces no APK, only a
   `debug-N` log release. Don't assume an APK exists just because a workflow run shows up;
   check the run's `conclusion` and, for an actual artifact, that a matching `build-N` release
   (not `debug-N`) has an `app-release.apk` asset.

## Access

GitHub classic PAT used this session for clone/push/Actions-API access was supplied inline in
chat. **Rotate/revoke it** once you no longer need it from this exact token — it was never
written into any file in this repo, only used directly against the GitHub API/git remote URL.

## SESSION 6 UPDATE — 2026-11-24

- Active branch: `feature/field-driven-v2-implementation` (created from `feature/field-driven-v2`, not `main`).
- The field-driven requirements are being audited against existing code. Backup/restore, shift/day closing, shortages, café branding, Arabic terminology, and audit logging already existed at branch start and were preserved.
- New UI adjustment: daily-closing detail now expands each shift to show its individual financial breakdown as well as the consolidated total.
- Widget tests were corrected for lazy lists, current settings fields, async persistence, and non-settling animations.
- CI run #99 analyzed successfully but had 8 widget failures (256 passed); fixes were committed afterward. Run #100 checked out an earlier branch commit than the latest test changes. A fresh run against the latest branch head is required before claiming verification or delivering an APK.
- Do not merge into `main` without explicit owner approval.

## SESSION 7 UPDATE — 2026-11-29 — Build #124

- Inspected run #124 and its job log, not just the summary. Analyze passed; 261 tests passed and 3 failed; APK was skipped.
- The three failures were premature UI assertions against writes performed through SharedPreferences in widget tests. The same repository already documents and uses a `tester.runAsync` + pump settling helper in `test/receivables_test.dart`.
- Applied that helper pattern to the failing shortage and shift UI flows in commit `570c423`.
- Do not treat this correction as verified until a new CI run for `570c423` is green. If any test still fails, inspect its actual log and distinguish product defects from test synchronization before changing code.
- Keep the branch isolated; do not merge to `main`.

## SESSION 8 UPDATE — 2026-11-29 — Build #129 delivered

- Owner confirmed Build #129 succeeded and manually downloaded/installed the APK.
- CI run #129: [46233890657](https://github.com/moamenessamseja-web/manager-assistant-ready/actions/runs/46233890657), commit `289c04a7d1c4ed30a7d1dffe2c243188d19ccad0`, all workflow steps successful.
- Verified CI: Flutter analyze passed; 264 tests passed; APK build and inspection passed; release published.
- Release: https://github.com/moamenessamseja-web/manager-assistant-ready/releases/tag/build-129
- Artifact metadata: `com.moamen.manager_assistant`, version `1.3.1`, versionCode `129`; SHA-256 `b0b1bce6fc5b10b237ff2d07b8a3ab2db3a2768cac3cc473f1c4ae86c5255af8`.
- Read `.agent/BRIEF.md` before future implementation. It preserves the original owner prompt and the later correction to independent shift closing plus optional daily consolidation, verbatim.
- Owner plans to provide UX observations for a future `DECISIONS.md` in another conversation. Do not pre-create or infer its contents.
- Keep the feature branch isolated; no merge to `main` without approval.


## SESSION 8 UPDATE — 2026-12-01 — Owner installation and restore confirmation

- Owner reports that the APK was manually downloaded and installed successfully.
- Important installation constraint: Android refused to install it over the previous app installation; uninstalling the previous app first was required. The reason is **unknown** and must be investigated before claiming seamless in-place upgrades. Do not guess whether the cause was signing, versionCode, package identity, or installer behavior.
- Owner exported the existing application data to JSON before uninstalling. After installing the new APK, the owner used the app's restore flow and confirmed that restoration from the JSON file succeeded.
- Treat this as a successful manual clean-install + JSON-restore acceptance path. It does not establish that in-place upgrade works, nor does it replace broader device regression testing.
- Latest source HEAD accepted by the owner: `15a13ccbff75ce668b8d74cf938099888f049fff` on `feature/field-driven-v2-implementation`.
- Owner explicitly authorized synchronizing the implementation branch and the updated `.agent/` documentation to `main`. The branch comparison showed 63 commits ahead and 0 behind; integration can be a fast-forward.
- Next technical follow-up: diagnose why the APK cannot be installed over the prior installation. Preserve the package identity and signing continuity; inspect the old/new APK package name, versionCode/versionName, and signing certificate before the next release. Never ask the owner to uninstall again as a routine update path without first protecting/exporting data.
