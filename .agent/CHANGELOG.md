# Session 23b — 2026-12-25 (branch refactor/phase2-screens, not merged)
- `494fc21` Phase 2: four large screens split (run #174 RED). `bd8cfc3` fix two missed names. Run #175 GREEN -> `build-175`.

# Session 23 — 2026-12-25 (branch refactor/phase1-untangle, not merged)
- Added the 2026-12-25 mission brief.
- `3d44766` Phase 1 untangling (parseMoney/normalizer -> design, attendance types -> models, layering guard test). Run #172 RED (pre-existing expired test).
- `acfda03` test(phase6): future `now` so the Friday-series tests no longer expire. Run #173 GREEN -> `build-173`.

# Session 22 — 2026-12-16 (branch feature/phase0-stable-signing, fast-forwarded into main)
- `32ba047`..`5587106` Phase 0: workflow steps «Configure stable release signing» + «Verify the APK is signed with the stable key» (no fallback key; fingerprint check against `signing/EXPECTED_CERT_SHA256.txt`; fingerprint in release notes), `.gitignore` for key files, `test/phase0_signing_guard_test.dart`, `signing/CUSTOMER_REINSTALL_AR.md`. Runs #165-#170 (#170 green -> `build-170`).
- README.md / README_AR.md: describe backup/restore (manual JSON export, checksum, full-replace restore with automatic safety backup), sharing (statements, closing receipt text/PNG, supplier orders), stable signing; removed the outdated "no backup" / "debug key" statements.
- `.agent/*` handoff files updated; `main` fast-forwarded (owner-approved).

# Session 21 — 2026-12-13/14 (branches feature/phase8-relative-dates-shifts, feature/phase9-split-big-files)
- Phase 8 `18d224b`..`ff651e0`: `friendlyDate*`/`calendarDayDiff` in `lib/design/format.dart` + 35 display call-site swaps in 12 screens; `ShiftDefinitions` service, `ShiftDefinitionsForm`, settings row + start-shift chips; backup scalar `shift_definitions`; `test/phase8_relative_dates_shifts_test.dart`. Runs #158-#161 red (new-test mechanics only), #163 GREEN -> `build-163`. Not device-tested.
- Phase 9 `4ef9bbb`..`f935bae`: verbatim split of `local_command_parser.dart` (-> `services/command_parser/*`) and `assistant_controller.dart` (-> `services/assistant/*`) into same-library `part` files; one line edited (`AssistantController.resolvePurchaseTotal` qualified); `test/phase9_split_guard_test.dart`. Run #162 = only the old phase-8 test failing, #164 GREEN -> `build-164`. Not device-tested.
- Tag `baseline-build-157-user-confirmed` on `2da0777`.

# Session 20 — 2026-12-13 (branch feature/phase7-app-icon)
- `2da0777` Phase 7: `branding/app_icon_source.png`, `branding/generate_android_icons.py`, `branding/android-res/*` (adaptive + legacy), workflow step «Install launcher icon…» + informational `application-icon` print, `phase7_app_icon_test.dart`. Run #157 GREEN -> `build-157`; icons verified pixel-identical inside the APK. Not device-tested.

# Session 19 — 2026-12-12 (branch feature/phase6-receipt-friday)
- `e2e596e` Phase 6: `ClosingReceipt` + `ClosingReceiptScreen` (text/PNG share), `WeeklyDigest` (Friday 10:00 series) + `NotificationPrefs.weeklySummary` + settings switch + `NotificationService.cancelSeries`, `WeekInsights` + two lines in the weekly report, `phase6_receipt_friday_test.dart`. Run #154 failed (unused import).
- `66dbba3` remove unused import. Run #155 failed (2 test-mechanics failures).
- `fedcb2b` tests: scroll to lazily built buttons / fully reveal the switch. Run #156 GREEN -> `build-156`. Not device-tested.

# Session 18 — 2026-12-12 (branch feature/phase5-supplier-orders)
- `1313999` Phase 5 «وصّي الموردين»: `SupplierOrders` (group / renderText / markOrdered), `SupplierOrdersScreen` + `SupplierOrderPreviewScreen`, entry button in النواقص, event notes in the shortage history dialog, new `phase5_supplier_orders_test.dart`. Run #153 GREEN -> `build-153`. Not device-tested.

# Session 17 — 2026-12-12 (branch feature/phase4-shift-handover)
- Phase 4 items 1, 5, 7 implemented per owner decisions: opening handover line; explicit absences with unified `AttendanceRules` (Today badge, Brief row, assistant `absent_today`, day-close snapshot); reopen last shift / last consolidated day with mandatory reason + full old snapshot in the audit log (`action: reopen`, ownerType `shift`/`day`); shift reopen clears closedAt/snapshot/counted/note so the new close is computed from the records; day close becomes stale on shift or attendance change; `StorageService.removeDailyClosing`. New tests: `test/phase4_absence_reopen_test.dart`. Run #152 GREEN -> `build-152` (`8909872`). Not device-tested.

# Session 16 — 2026-12-10 (branch feature/phase4-shift-handover)
- `806c61b` Phase 4: full time-picker for day start (hour+minute, new pref `business_day_start_minute`), mandatory reason when counted != expected (UI + service), optional Shift fields (participants, custodian, planned start/end), handover sheet after close. Run #151 GREEN -> `build-151`. Not device-tested.


# Session 15b — 2026-12-09 (branch feature/ui-statements-corrections)
- Quick actions 11 -> 9 (owner decision). AppSemantic on balance cards + ledger cards (Phase 2 item 6). Phase 3: AccountsScreen with two tabs, bottom nav 6 -> 5, AppNav deep links, new card titles. Run #149 RED (test-only: speech_to_text channel), #150 GREEN -> `build-150` (`da514d9`).

# Session 15 — 2026-12-09 (branch feature/ui-statements-corrections)
- Phase 2a (`826c816`, `fed2b49`): commitments screen (pending sections + history), shared `CommitmentGroups`, Arabic status labels, rule reminders out of recent activity, owner signature in drawer. #146 RED (missing import).
- Phase 2b (`a46e8f2`): quick-action card + 11-action sheet routed to existing forms. #147 RED (tile overflow at 360dp x1.3; picker ListTile Material).
- Fix `8087fde` + Phase 2c `95d3685`: tile layout stacked; picker Material; shift status card; Today money-first layout. Run #148 GREEN -> release `build-148` (`95d3685`).

# Session 14 — 2026-12-08 (branch feature/ui-statements-corrections)
- Phase 1: app-wide RTL/locale (`buildManagerMaterialApp`, delegates, builder-level Directionality, `flutter_localizations`), `AppSemantic` tokens (not applied yet), instructions-screen bullets as widgets, new tests. CI run #145 (`f013195`) GREEN: analyze + tests + APK, release `build-145`, SHA-256 c8e4789e…d78f. Not device-tested.

# Session 13 — 2026-12-08 — docs only
- Merged the owner's second round of feedback into `.agent/NEXT_PROMPT.md` (v2). No app code or workflow changed; no CI run triggered.

# Session 12 — 2026-12-05 — docs only
- Recorded owner feedback on build-144, the verified signing-certificate mismatch between build-142 and build-144 (cause of no in-place update), the repo-vs-brainstorm gap list, and added `.agent/NEXT_PROMPT.md`. No app code or workflow changed; no CI run triggered.

# Session 11 — 2026-12-05 (branch feature/ui-statements-corrections)
- AppNetCard for the headline number on Receivables, Brief (customer receivables) and Today (suppliers due; customers-owed mini metric). Tests added (`headline_cards_and_statement_ui_test.dart`). CI: run #143 (08e6bc9) RED — 2 failed tests caught a real bug: dialogs disposed TextEditingControllers while the close animation still used them. Fixed in d1d0517 (`_AmountDialog`/`_ReasonDialog` own their controllers). Run #144 (d1d0517) GREEN: analyze + tests + APK, release `build-144`, SHA-256 ccf3f6a1…20b5. Not device-tested.

# Session 10 — 2026-12-04 (branch feature/ui-statements-corrections) — docs only
- No app code changed. Recorded that the last CI-green commit is `2fc661e` (run #142, release `build-142`) and that the owner manually downloaded this APK and reported success. Updated `.agent/` handoff files and README pointer. No CI build was triggered by this session.

# Session 9 — 2026-12-04 (branch feature/ui-statements-corrections)
- Added account statements (supplier/customer), documented amount edit + void for supplier purchases/payments and customer sales/payments, AppNetCard, contrast fixes, label renames, tests. CI: run #141 (efb4635) RED — analyzer warning `unnecessary_non_null_assertion` in void_dialog.dart (`v!`); fixed in 2fc661e. Run #142 (2fc661e) GREEN: analyze + tests + APK. Release `build-142`, SHA-256 8be98d58…1318, versionCode 142. Not device-tested.

# Session 5 — 2026-11-21 (branch feature/customer-receivables-commercial)
- قرار المالك: إلغاء موضوع المفاتيح. البناء بقى APK عادي بيتنشر كـRelease للتنزيل اليدوي. أوامر خصم/مكافأة الموظفين بقت بتتنفّذ فعلًا (كانت بتتفهم بس ومبتتنفذش). build #97 = `cb39da8`.
- ميزة: **مستحقات العملاء من الشات** — عميل جديد (برصيد سابق عليه/له)، بيع آجل وزيادات (بتاريخ ماضي/امبارح)،
  دفعات جزئية وكاملة، وعد بالدفع (تذكير مربوط بالعميل ومبيغيّرش الرصيد)، واستعلامات (حساب فلان، مين عليه فلوس،
  فلان دفع كام الأسبوع ده). حماية تكرار على مستوى السجل (op_id)، وتأكيد قبل دفعة أكبر من المتبقي.
- بريف: قسم «مستحقات العملاء» بيفصل الإجمالي الحالي عن مبيعات/تحصيلات الأسبوع (من السبت).
- إصلاح: اختيار العميل/المورد من أزرار الأسماء المتشابهة كان بيطابق الاسم الأول بس.
- إصلاح: «مين عليه فلوس؟» بقت بتقرا حسابات العملاء مش التزامات قديمة.
- إصلاح: الصوت **مبيتبعتش تلقائيًا** — بيدخل الحقل للمراجعة، والعربية بتتأكد من الجهاز.
- موظفين: طريقة أجر (شهري/يومية/شيفت/ساعة) وطول ونمط الشيفت وإكراميات منفصلة — إضافي ومتوافق مع القديم.
- CI: معرّف التطبيق `com.moamen.manager_assistant`، توقيع Release بمفتاح خاص من secrets (فشل واضح لو ناقص)،
  فحص الـ APK الفعلي (aapt2/apksigner)، ووضع selftest. iOS: سكربت plist + فحص compile بس.
- توثيق: README / README_AR بصياغة جديدة بدون أي ادعاء ذكاء اصطناعي.

# 1.3.1+5 (builds #66-74)
- إصلاح: **استعادة حقل مفتاح Gemini في شاشة الإعدادات** (كان اتشال في 1.2.0+3
  بالمخالفة لتعليمات البريف الصريحة بالحفاظ عليه). المحرك المحلي يفضل هو
  المسار الأساسي والافتراضي دايمًا — وجود المفتاح أو غيابه ما بيأثرش على أي
  عملية محلية (§8/§9). الحقل بيحفظ مفتاح المستخدم نفسه محليًا فقط (مش في
  الكود ولا في المستودع)، مع زرار حفظ ومسح وإخفاء/إظهار النص. (build #66،
  مرجع أمان: git tag `baseline-build-66`، ثبّته المستخدم يدويًا وأكّد إنه شغال.)
- CI: `flutter analyze` و`flutter test --exclude-tags live` بقوا فعليًا بيتشغّلوا قبل بناء الـ
  APK لأول مرة في تاريخ المستودع (كانت بس `flutter build apk --release`). كشف ده عن باگ حقيقي
  كان مخفي من زمان: ملف `test/widget_test.dart` افتراضي كانت بتعيد توليده خطوة `flutter create`
  كل مرة (لأن `android/` مش متحفوظ)، وبيفشل لأنه بيشاور على كلاس `MyApp` مش موجود. اتصلح بحذف
  الملف ده أول ما يتولد. التحليل الساكن بيشتغل بـ `--no-fatal-infos` عشان الـ 55 ملاحظة أسلوب
  (style) القديمة من قبل التفعيل متوقفش البيلد، مع إبقاء الأخطاء والتحذيرات الحقيقية فاشلة للبيلد.
  (build #74، مرجع أمان: git tag `baseline-build-74-ci-verified`.)
- اختبارات: 3 اختبارات تخزين جديدة (حفظ/قراءة/مسح مفتاح Gemini) + اختبار widget يتأكد إن حقل
  المفتاح وزرار الحفظ وزرار المسح موجودين فعليًا ومفعّلين في شاشة الإعدادات — حارس انحدار ضد
  حذف الحقل تاني بالغلط (إجمالي 46 اختبارًا محليًا، متحقَّق منهم فعليًا على CI لأول مرة في build #74).
- توثيق: إضافة `HANDOFF.md` كنقطة بداية لأي جلسة قادمة، وحفظ نص المهمة الحالية في
  `.agent/mission_2026-10-16.md`، وقسم "خارطة الطريق المستقبلية" في `.agent/IMPLEMENTATION_STATE.md`
  يوثّق كل البنود المؤجلة من البريف الحالي.

# 1.3.0+4
- أُضيف (§6): تحصين التخزين — قراءة متسامحة مع السجلات التالفة (تُتخطّى وتُسجَّل، **بدون مسح أي بيانات**)، كتابة مؤكَّدة ترمي خطأً لو فشل الحفظ (فمافيش نجاح وهمي)، وتسلسل الكتابات المتزامنة حتى لا يضيع أي تعديل.
- أُضيف (§7): سجل محادثة دائم (`chat_history_service.dart`) — الرسائل تُحفظ بنوعها (مستخدم/مساعد/حالة) ووقتها، وتُستعاد عند فتح الشاشة، مع «مسح المحادثة» بطلب صريح.
- أُضيف (§7): رسالة المستخدم تُحفظ فورًا ولا تُفقد لو فشلت العملية، مع فقاعة حالة «جارٍ التنفيذ…»، ومنع الإرسال المزدوج (زر + صوت) نهائيًا، وعرض النص المسموع كرسالة المستخدم.
- أُضيف (§8): طبقة أخطاء موحّدة (`app_error_service.dart`) — تصنيف الخطأ وإرجاع رسالة عربية واضحة **بدون أي نص استثناء أو أسماء ملفات أو مسارات داخلية**، مع سجل تشخيص محلي مُنقّى من أي مفاتيح.
- إصلاح (§8): إزالة طباعة الاستثناء الخام من المحادثة، وإعادة صياغة رسالة فشل جدولة التذكير بلغة موجّهة للمستخدم، وتحويل أي فشل حفظ إلى رسالة صادقة بدل نجاح وهمي.
- إصلاح: بدء التطبيق لم يعد يتوقف لو فشلت خدمة الإشعارات.
- نظافة: `flutter analyze` أصبح **بدون أي ملاحظة** (إزالة الاستيرادات/العناصر غير المستخدمة وتحديث واجهات مهجورة).
- اختبارات: 11 اختبارًا جديدًا للتخزين وطبقة الأخطاء وسجل المحادثة (إجمالي 42 اختبارًا محليًا).

# 1.2.0+3
- أُضيف: **محرك أوامر محلي** كامل — التطبيق يفهم العامي المصري وينفّذ العمليات **بدون إنترنت وبدون أي مفتاح API**.
- أُضيف: محلل أوامر محلي (`lib/services/local_command_parser.dart`) يغطّي الحضور والسلف والخصومات والمكافآت والتوريدات والدفعات والموردين والموظفين والالتزامات والقواعد المتكررة، مع دعم الأرقام العربية والهندية وكلمات الأعداد (ألف / ألفين / خمسة آلاف).
- أُضيف: سياق محادثة دائم (`lib/services/conversation_context_service.dart`) — يفهم «سجلهم حضور» بعد استعلام الغياب، ويستكمل على **معرّفات السجلات** مش على نص المحادثة، ويحل التباس الأسماء بـ«التاني/الأول»، وله مهلة صلاحية.
- تغيير: **Gemini أصبح اختياريًا بالكامل** — غيابه أو فشل الاتصال لا يعطّل أي عملية محلية.
- تغيير: إزالة حقل مفتاح Gemini من واجهة العميل نهائيًا (لا يوجد أي مفتاح في الكود أو التطبيق المنشور).
- إصلاح: منع اختراع الراتب عند إضافة موظف، ومنع إنشاء سجلات موظفين مكررة، ومنع تنفيذ عملية مالية على سجل غير مقصود عند تشابه الأسماء.
- إضافة اختبارات: 18 اختبارًا للمحلل المحلي تعمل offline بدون مفتاح.

# 1.1.0+2
- أُضيف: موديول الموردين الكامل (Suppliers) — تسجيل مورد، توريدات متوقعة، تأكيد استلام، مديونية ودفعات.
- أُضيف: شاشة الذاكرة (Memory) — بحث شامل بالاسم عبر العملاء/الموردين/العاملين.
- أُضيف: شاشة القواعد والتنبيهات المتكررة (Follow-up Rules) — قواعد شهرية/أسبوعية/يومية تتحول تلقائياً لتذكيرات.
- إصلاح: موديل Gemini تم تثبيته على gemini-2.5-flash-lite ليتوافق مع صلاحيات المفتاح الحالي (كان مضبوط على gemini-2.5-flash وبيرجع خطأ صلاحيات).
- تحديث: الشات والمساعد الذكي يفهمون الآن نوايا الموردين والقواعد المتكررة بالإضافة للنوايا السابقة.
- تحديث: التنقل أصبح 5 شاشات أساسية (شات/اليوم/الذاكرة/العاملين/الموردين) + قائمة جانبية (القواعد/البريف/الإعدادات).
- تحديث: AndroidManifest يُضاف له تلقائياً أثناء الـ CI أذونات RECORD_AUDIO وPOST_NOTIFICATIONS وINTERNET.
- بريف الأسبوع أصبح يشمل ملخص مستحقات الموردين والتوريدات المنتظرة.

# 1.0.0+1
- MVP: commitments, staff, attendance, advances, local notifications, Arabic voice input.
- Gemini REST API with structured JSON output.
- Local API key storage; no key shipped in source.

## Session 4 — 2026-10-17 (branch `phase-b/from-32df13f`)
- `16e09ec`: pin `shared_preferences_android` to 2.4.28 (dependency_overrides); startup failures now show
  a readable error screen instead of a black screen; CI guard fails on plugin version drift.
  CI #78 green. Device behavior of APK 78 not yet confirmed by the owner.
- `3c8a886`/`6134afd` Phase B: quantity is not money; explicit day+hour for reminders and expected deliveries (asked, never defaulted);
  expected-delivery item/quantity/unit/total; attached-waw multi-names; short-reply slot filling; Gemini quantity/date fixes; duplicate-send guard.
- Phase C: supplier archive filter root-cause fix; archived suppliers excluded from new transactions; real notification settings
  (3 categories + lead time); Memory Reminders/Commitments cards open read-only lists.
- CI: toolchain fingerprint in release notes, release targets built commit, Flutter pinned to 3.47.7.
  Builds: #79 red (unused function), #80 red (case-grouping regression), #81 green (CI only).
- Gemini / external AI removed completely; legacy key purged at startup; `http` dropped. (branch, CI #92 green)
- Receivables (المستحقات) tab: customers, credit sales, payments; replaces the main Brief tab (Brief stays in drawer). (branch, CI #92 green)
- Priorities 4-6: AskAssistantBar + sheet (Today, Brief), tappable Today metrics, confirm-receipt dialog for expected deliveries (also closes the commitment),
  instructions page, persistent `IdempotencyService`. CI #85 red (import), #86 green.
- Chat choices (Priority 3): `PendingOperation.id`, `ChoiceBuilder`, `handleChoice`, chat choice bar + tests. CI #83 red (lint), #84 green.
- Docs: all working docs consolidated into `.agent/` with a README index; owner's Implementation Plan added there.
- Docs: `implementation.md` created (inventory, Brief roadmap, platform audit).
- Docs: Build 75 (`32df13f`) designated as start; Build 76 (`25dbffe`) marked untrusted (tags
  `baseline-build-75-user-confirmed`, `build-76-untrusted`).

## 2026-11-24 — Field-driven implementation branch

- Created `feature/field-driven-v2-implementation` from `feature/field-driven-v2` at `052c96c`.
- Audited the existing SharedPreferences architecture and preserved implemented backup/restore, shift/day closing, shortages, café identity, terminology, and audit trail.
- Expanded daily closing details to reveal each shift's full totals breakdown.
- Stabilized/updated widget tests for lazy lists, asynchronous shortage status saves, settings identity fields, and bounded UI animation pumps.
- Added branch-specific CI push trigger to run analyze, tests, APK packaging, and prerelease publication on this work branch.
- Latest verification remains pending; earlier run #99 had 256 passing tests and 8 widget failures, with corrections committed afterward.

## 2026-11-29 — Build #124 investigation

- Inspected the failing GitHub Actions job logs: analyze passed; 261 tests passed and 3 field-screen widget tests failed before APK packaging.
- Root cause identified: UI-triggered SharedPreferences writes were not given the real async settling window already used by receivables widget tests.
- Added the established runAsync/pump settling helper to shortage creation and shift start/sales/close/daily-close UI test flows (`570c423`).
- CI verification of the correction remains pending; no successful APK is claimed.

## 2026-11-29 — Build #129 delivered

- Corrected field-screen widget-test synchronization in `test/field_screens_test.dart` using the established asynchronous storage-settling pattern.
- Build #129 CI passed on commit `289c04a`: Flutter analyze passed, 264 tests passed, APK build and APK inspection passed, and release `build-129` was published.
- Owner confirmed the APK was manually downloaded and installed.
- Added `.agent/BRIEF.md` with the original field-driven brief and the owner's shift-closing correction, both verbatim.


## 2026-12-01 — Owner device acceptance and documentation sync

- Owner confirmed the APK built from the latest implementation branch was downloaded manually and installed successfully.
- The new APK did **not** install over the previous app installation. The owner had to uninstall the previous version first. The exact cause (package/version/signing/update-path mismatch) has not been diagnosed; do not claim in-place upgrade compatibility.
- Before uninstalling, the owner exported application data to JSON. After installing the new APK, the owner restored that JSON backup successfully.
- This is owner-confirmed manual device acceptance and backup/restore success for this installation path. It is not a full device test matrix and does not prove all backup formats or all older app versions.
- Latest implementation branch HEAD at documentation sync: `15a13ccbff75ce668b8d74cf938099888f049fff`.
- The owner explicitly authorized publishing the implementation branch and updated `.agent/` documentation to `main`; main was an ancestor of the implementation branch (63 commits ahead, 0 behind), so the integration is a fast-forward with no history rewrite.
