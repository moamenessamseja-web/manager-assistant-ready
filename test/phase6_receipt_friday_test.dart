import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manager_assistant/models/employee.dart';
import 'package:manager_assistant/models/shift.dart';
import 'package:manager_assistant/screens/brief_screen.dart';
import 'package:manager_assistant/screens/closing_receipt_screen.dart';
import 'package:manager_assistant/screens/notification_settings_screen.dart';
import 'package:manager_assistant/services/attendance_rules.dart';
import 'package:manager_assistant/services/closing_receipt.dart';
import 'package:manager_assistant/services/closing_service.dart';
import 'package:manager_assistant/services/day_start_prefs.dart';
import 'package:manager_assistant/services/notification_prefs.dart';
import 'package:manager_assistant/services/notification_service.dart';
import 'package:manager_assistant/services/shift_handover.dart';
import 'package:manager_assistant/services/storage_service.dart';
import 'package:manager_assistant/services/week_insights.dart';
import 'package:manager_assistant/services/weekly_digest.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// المرحلة 6: إيصال القفل (نص + صورة من نفس المصدر)، إشعار الجمعة ١٠ ص بنص
/// ثابت، ولمحات الأسبوع (أكتر يوم مبيعات + غياب كل موظف).
class FakeBackend implements NotificationBackend {
  bool perm = true;
  bool exact = true;
  final scheduled = <({int id, String title, String body, DateTime when, bool exact})>[];
  final cancelled = <int>[];
  @override
  Future<bool> permissionGranted() async => perm;
  @override
  Future<bool> canScheduleExact() async => exact;
  @override
  Future<bool> requestExact() async => true;
  @override
  Future<void> schedule(int id, String title, String body, DateTime when, {required bool exact}) async =>
      scheduled.add((id: id, title: title, body: body, when: when, exact: exact));
  @override
  Future<void> cancel(int id) async => cancelled.add(id);
}

Future<void> pumpRtl(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(720, 1480);
  t.view.devicePixelRatio = 2.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    locale: const Locale('ar'),
    builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
    home: home,
  ));
  await t.pump();
}

Future<void> settleStorage(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Shift closedShift(String id, String date, {double cash = 0, double credit = 0, bool closed = true}) => Shift(
      id: id,
      businessDate: date,
      name: 'شيفت $id',
      openedAt: DateTime(2026, 12, 1, 9),
      closedAt: closed ? DateTime(2026, 12, 1, 17) : null,
      snapshot: closed ? ShiftTotals(cashSales: cash, creditSales: credit) : null,
    );

Employee emp(String id, String name, {bool archived = false}) => Employee(
    id: id, name: name, role: '', startDate: DateTime(2026, 1, 1), salaryMonthly: 3000, archived: archived);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    await NotificationPrefs.init();
  });

  group('إيصال القفل — النص', () {
    Shift shift({String note = '', double? counted}) => Shift(
          id: 's1',
          businessDate: '2026-12-11',
          name: 'الشيفت الصباحي',
          openedAt: DateTime(2026, 12, 11, 8),
          closedAt: DateTime(2026, 12, 11, 16, 5),
          openingCash: 500,
          countedCash: counted,
          note: note,
        );
    const h = ShiftHandover(
      cashIn: 2000,
      cashOut: 300,
      expected: 2200,
      counted: 2150,
      variance: -50,
      receivables: 1200,
      suppliersDue: 800,
      commitmentsToday: 2,
      commitmentsOverdue: 1,
      shortages: 3,
    );

    test('بيطلع كل الأقسام + الفرق + العهدة + الملاحظة + سطر «مساعد الإدارة»', () {
      final r = ClosingReceipt.forShift(shift(note: 'عجز بسيط'), h,
          businessName: 'كافيه الورد', custodianName: 'منى', fmt: (v) => '${v.toStringAsFixed(0)} ج');
      expect(
        r.toText(),
        [
          'كافيه الورد',
          'إيصال قفل — الشيفت الصباحي',
          r.closedAtLabel,
          '────────',
          'الدرج',
          'كاش داخل: 2000 ج',
          'كاش خارج: 300 ج',
          'المتوقع في الدرج: 2200 ج',
          'المعدود فعليًا: 2150 ج',
          'الفرق (عجز): 50 ج',
          '────────',
          'الحسابات',
          'لك برّه (عملاء): 1200 ج',
          'عليك (موردين): 800 ج',
          '────────',
          'اللي ورا الشيفت',
          'التزامات النهارده: 2',
          'التزامات متأخرة: 1',
          'نواقص: 3',
          '────────',
          'مسؤول العهدة: منى',
          '────────',
          'ملاحظة: عجز بسيط',
          '────────',
          ClosingReceipt.disclaimer,
          'إدارة وتنظيم بواسطة مساعد الإدارة',
        ].join('\n'),
      );
      expect(r.closedAtLabel, startsWith('اتقفل '));
    });

    test('من غير معدود/عهدة/ملاحظة/متأخر: الأسطر دي مش بتظهر، والمتوازن = مفيش فرق ✓', () {
      const bal = ShiftHandover(
          cashIn: 100, cashOut: 0, expected: 600, counted: 600, variance: 0,
          receivables: 0, suppliersDue: 0, commitmentsToday: 0, commitmentsOverdue: 0, shortages: 0);
      final t = ClosingReceipt.forShift(shift(), bal, businessName: 'كافيه').toText();
      expect(t, contains('الفرق: مفيش فرق ✓'));
      expect(t, isNot(contains('مسؤول العهدة')));
      expect(t, isNot(contains('ملاحظة')));
      expect(t, isNot(contains('التزامات متأخرة')));
      const noCount = ShiftHandover(
          cashIn: 0, cashOut: 0, expected: 500, counted: null, variance: null,
          receivables: 0, suppliersDue: 0, commitmentsToday: 0, commitmentsOverdue: 0, shortages: 0);
      final t2 = ClosingReceipt.forShift(shift(), noCount, businessName: 'كافيه').toText();
      expect(t2, isNot(contains('المعدود')));
      expect(t2, isNot(contains('الفرق')));
    });
  });

  group('إيصال القفل — الصورة', () {
    testWidgets('الشاشة بتعرض اسم الكافيه والفوتر، والالتقاط بيطلع PNG حقيقي بنفس عرض الإيصال', (tester) async {
      final r = ClosingReceipt.forShift(
        Shift(
            id: 's1',
            businessDate: '2026-12-11',
            name: 'صباحي',
            openedAt: DateTime(2026, 12, 11, 8),
            closedAt: DateTime(2026, 12, 11, 16)),
        const ShiftHandover(
            cashIn: 10, cashOut: 0, expected: 10, counted: 10, variance: 0,
            receivables: 0, suppliersDue: 0, commitmentsToday: 0, commitmentsOverdue: 0, shortages: 0),
        businessName: 'كافيه الورد',
      );
      await pumpRtl(tester, ClosingReceiptScreen(receipt: r));
      expect(find.text('كافيه الورد'), findsOneWidget);
      expect(find.text('إدارة وتنظيم بواسطة مساعد الإدارة'), findsOneWidget);
      // الأزرار تحت الإيصال: ListView بيبني بالكسل، فلازم نوصلهم الأول.
      for (final k in const ['receipt-share-text', 'receipt-share-image']) {
        await tester.scrollUntilVisible(find.byKey(ValueKey(k)), 200,
            scrollable: find.byType(Scrollable).first);
        expect(find.byKey(ValueKey(k)), findsOneWidget);
      }
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000)); // نرجع لأول الإيصال
      await tester.pump();

      final boundary = tester
          .element(find.byKey(const ValueKey('receipt-boundary')))
          .findAncestorRenderObjectOfType<RenderRepaintBoundary>()!;
      final bytes = (await tester.runAsync(() => ReceiptImage.capturePng(boundary, pixelRatio: 2)))!;
      expect(bytes.sublist(0, 8), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]); // توقيع PNG
      expect(bytes.length, greaterThan(1000));
      expect(tester.takeException(), isNull);
    });

    test('اسم الملف وكتابته في مجلد مؤقت', () async {
      expect(ReceiptImage.fileNameFor(DateTime(2026, 12, 11, 9, 5)), 'closing-receipt-20261211-0905.png');
      final dir = await Directory.systemTemp.createTemp('rcpt');
      addTearDown(() => dir.delete(recursive: true));
      final f = await ReceiptImage.writeTemp(
          Uint8List.fromList([1, 2, 3]), now: DateTime(2026, 12, 11, 9, 5), dir: dir);
      expect(f.readAsBytesSync(), [1, 2, 3]);
      expect(f.path, endsWith('closing-receipt-20261211-0905.png'));
    });
  });

  group('إشعار الجمعة', () {
    late FakeBackend fake;
    late NotificationBackend original;
    setUp(() {
      original = NotificationService.backend;
      fake = FakeBackend();
      NotificationService.backend = fake;
    });
    tearDown(() => NotificationService.backend = original);

    // الجدولة الفعلية بتتجاهل أي موعد فات حسب ساعة الجهاز، فلازم «الدلوقتي»
    // هنا يبقى في المستقبل، وإلا الاختبار يقع لوحده مع مرور الأيام.
    final future = DateTime(DateTime.now().year + 1, 1, 10, 9);

    test('upcoming: أقرب ٨ جمع الساعة ١٠، كلها بعد الدلوقتي وبينهم ٧ أيام', () {
      final now = DateTime(2026, 12, 12, 9); // السبت
      final u = WeeklyDigest.upcoming(now);
      expect(u, hasLength(8));
      expect(u.first, DateTime(2026, 12, 18, 10));
      for (var i = 0; i < u.length; i++) {
        expect(u[i].weekday, DateTime.friday);
        expect(u[i].hour, 10);
        expect(u[i].minute, 0);
        expect(u[i].isAfter(now), isTrue);
        if (i > 0) expect(u[i], DateTime(u[i - 1].year, u[i - 1].month, u[i - 1].day + 7, 10));
      }
    });

    test('جمعة قبل ١٠ = النهارده، ١٠:٠٠ بالظبط أو بعدها = الجمعة الجاية', () {
      expect(WeeklyDigest.upcoming(DateTime(2026, 12, 11, 9, 59)).first, DateTime(2026, 12, 11, 10));
      expect(WeeklyDigest.upcoming(DateTime(2026, 12, 11, 10)).first, DateTime(2026, 12, 18, 10));
      expect(WeeklyDigest.upcoming(DateTime(2026, 12, 11, 23, 59)).first, DateTime(2026, 12, 18, 10));
      expect(WeeklyDigest.upcoming(DateTime(2026, 12, 17, 23, 59)).first, DateTime(2026, 12, 18, 10));
    });

    test('sync: بيجدول ٨ إشعارات بنص ثابت من غير أي رقم', () async {
      final res = await WeeklyDigest.sync(now: future);
      expect(res!.success, isTrue);
      expect(fake.scheduled, hasLength(8));
      expect(fake.scheduled.map((s) => s.id).toSet(), hasLength(8)); // ids مختلفة
      for (final s in fake.scheduled) {
        expect(s.title, 'ملخص أسبوعك جاهز');
        expect(s.body, WeeklyDigest.body);
        expect(RegExp(r'[0-9٠-٩]').hasMatch(s.title + s.body), isFalse);
        expect(s.when.weekday, DateTime.friday);
        expect(s.when.hour, 10);
        expect(s.exact, isTrue);
      }
    });

    test('منبه دقيق مش مسموح: بيجدول تقريبي وبيعلّم النتيجة inexact', () async {
      fake.exact = false;
      final res = await WeeklyDigest.sync(now: future);
      expect(res!.success, isTrue);
      expect(res.message, 'inexact');
      expect(fake.scheduled.every((s) => !s.exact), isTrue);
    });

    test('صلاحية الإشعارات مقفولة: مفيش جدولة، والنتيجة permission_required', () async {
      fake.perm = false;
      final res = await WeeklyDigest.sync(now: future);
      expect(res!.success, isFalse);
      expect(res.status, 'permission_required');
      expect(fake.scheduled, isEmpty);
    });

    test('الإيقاف من الإعدادات: بيلغي كل السلسلة ومفيش جدولة', () async {
      await NotificationPrefs.setWeeklySummary(false);
      final res = await WeeklyDigest.sync(now: future);
      expect(res, isNull);
      expect(fake.scheduled, isEmpty);
      expect(fake.cancelled.toSet(),
          {for (var i = 0; i < WeeklyDigest.weeks; i++) NotificationService.seriesId(WeeklyDigest.baseId, i)});
    });

    test('الإعداد بيتحفظ ويرجع بعد إعادة التشغيل (الافتراضي مفعّل)', () async {
      expect(NotificationPrefs.weeklySummary, isTrue);
      await NotificationPrefs.setWeeklySummary(false);
      await NotificationPrefs.init();
      expect(NotificationPrefs.weeklySummary, isFalse);
      await NotificationPrefs.setWeeklySummary(true);
      await NotificationPrefs.init();
      expect(NotificationPrefs.weeklySummary, isTrue);
    });

    testWidgets('مفتاح «ملخص الجمعة» في الإعدادات بيغيّر الجدولة فعلًا', (tester) async {
      await pumpRtl(tester, const NotificationSettingsScreen());
      await settleStorage(tester);
      final sw = find.byKey(const ValueKey('weekly-summary-switch'));
      await tester.scrollUntilVisible(sw, 200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(sw); // scrollUntilVisible بيقف والمفتاح على الحافة: الضغطة كانت بتفوت
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.widget<SwitchListTile>(sw).value, isTrue);
      await tester.tap(sw);
      await settleStorage(tester);
      expect(NotificationPrefs.weeklySummary, isFalse);
      expect(fake.cancelled, isNotEmpty);
      await tester.tap(sw);
      await settleStorage(tester);
      expect(NotificationPrefs.weeklySummary, isTrue);
      expect(fake.scheduled.where((s) => s.title == 'ملخص أسبوعك جاهز'), hasLength(8));
      expect(tester.takeException(), isNull);
    });
  });

  group('لمحات الأسبوع', () {
    test('أكتر يوم مبيعات (كاش + آجل) من الشيفتات المقفولة داخل الفترة فقط', () {
      final shifts = [
        closedShift('a', '2026-12-05', cash: 500, credit: 100),
        closedShift('b', '2026-12-05', cash: 300), // نفس اليوم: 900 إجمالي
        closedShift('c', '2026-12-06', cash: 850),
        closedShift('d', '2026-12-07', cash: 5000, closed: false), // مفتوح: مستبعد
        closedShift('e', '2026-11-30', cash: 9999), // برّه الفترة
      ];
      final best = WeekInsights.bestSalesDay(shifts, '2026-12-05', '2026-12-11')!;
      expect(best.businessDate, '2026-12-05');
      expect(best.amount, 900);
      expect(best.weekdayName, 'السبت');
      expect(WeekInsights.weekdayNameOf('2026-12-11'), 'الجمعة');
    });

    test('تعادل = الأقدم، ولا مبيعات = null', () {
      final tie = WeekInsights.bestSalesDay(
          [closedShift('a', '2026-12-06', cash: 700), closedShift('b', '2026-12-05', cash: 700)],
          '2026-12-05', '2026-12-11')!;
      expect(tie.businessDate, '2026-12-05');
      expect(WeekInsights.bestSalesDay([closedShift('a', '2026-12-05')], '2026-12-05', '2026-12-11'), isNull);
      expect(WeekInsights.bestSalesDay(const [], '2026-12-05', '2026-12-11'), isNull);
    });

    test('غياب كل موظف: المسجّل صراحةً داخل الفترة فقط، مرتّب بالأكتر ثم الاسم، والمؤرشف بيظهر', () {
      final a = emp('1', 'منى')..markAbsence('2026-12-05')..markAbsence('2026-12-06')..markAbsence('2026-11-20');
      final b = emp('2', 'أحمد')..markAbsence('2026-12-07');
      final c = emp('3', 'سعيد', archived: true)..markAbsence('2026-12-08')..markAbsence('2026-12-09');
      final d = emp('4', 'هبة')..attendance.add('2026-12-05'); // حضور بس = مش غياب
      final rows = WeekInsights.absences([a, b, c, d], '2026-12-05', '2026-12-11');
      expect(rows.map((r) => '${r.name}:${r.days}'), ['سعيد:2', 'منى:2', 'أحمد:1']);
      expect(WeekInsights.absencesLine(rows), 'سعيد 2 · منى 2 · أحمد 1');
      expect(WeekInsights.absences([d], '2026-12-05', '2026-12-11'), isEmpty);
    });

    testWidgets('تقرير الأسبوع بيعرض السطرين من البيانات الفعلية', (tester) async {
      final now = DateTime.now();
      final ds = DayStartPrefs.read();
      final today = ClosingService.businessDateOf(now, startHour: ds.hour, startMinute: ds.minute);
      final e = emp('1', 'أحمد')..markAbsence(AttendanceRules.dayKey(now));
      await tester.runAsync(() async {
        await StorageService.saveShift(closedShift('x', today, cash: 500, credit: 100));
        await StorageService.saveEmployee(e);
      });
      await pumpRtl(tester, const BriefScreen());
      final best = find.byKey(const ValueKey('best-sales-day'));
      await tester.scrollUntilVisible(best, 300, scrollable: find.byType(Scrollable).first);
      final bestText = tester.widget<Text>(best).data!;
      expect(bestText, contains('أكتر يوم مبيعات'));
      expect(bestText, contains(WeekInsights.weekdayNameOf(today)));
      expect(bestText, contains('600'));
      expect(tester.widget<Text>(find.byKey(const ValueKey('week-absences'))).data, contains('أحمد 1'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('من غير بيانات: رسائل «مفيش» واضحة مش أصفار مضللة', (tester) async {
      await pumpRtl(tester, const BriefScreen());
      final best = find.byKey(const ValueKey('best-sales-day'));
      await tester.scrollUntilVisible(best, 300, scrollable: find.byType(Scrollable).first);
      expect(tester.widget<Text>(best).data, contains('مفيش مبيعات'));
      expect(tester.widget<Text>(find.byKey(const ValueKey('week-absences'))).data, contains('مفيش غياب'));
      expect(tester.takeException(), isNull);
    });
  });
}
