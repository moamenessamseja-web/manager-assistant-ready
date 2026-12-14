import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manager_assistant/design/format.dart';
import 'package:manager_assistant/screens/shifts_screen.dart';
import 'package:manager_assistant/services/backup_codec.dart';
import 'package:manager_assistant/services/backup_service.dart';
import 'package:manager_assistant/services/cafe_profile_service.dart';
import 'package:manager_assistant/services/shift_definitions.dart';
import 'package:manager_assistant/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/backup_sample.dart';

/// المرحلة ٨: تواريخ نسبية (النهارده / امبارح / بكرة) في قوائم الشاشات فقط،
/// وتعريف الشيفتات (عدد / أسماء / مواعيد مخططة) كاقتراحات في «ابدأ شيفت».

Future<void> pumpRtl(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(720, 1480); // ٣٦٠×٧٤٠ منطقيًا
  t.view.devicePixelRatio = 2.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    locale: const Locale('ar'),
    builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
    home: home,
  ));
  await t.pump();
}

Future<void> pumpTransitions(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump();
}

Future<void> settleStorage(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// القائمة كسولة، والعنصر ممكن يكون متبني بس نصه برا الشاشة (run #160: «ابدأ شيفت»
/// كان فوق الحافة بـ15 بكسل). فالشرط «ظاهر وقابل للضغط» مش «موجود». بنجرّب الاتجاهين.
Future<void> bringIntoView(WidgetTester t, Finder f) async {
  for (final dy in [300.0, -300.0]) {
    if (f.hitTestable().evaluate().isNotEmpty) break;
    try {
      await t.scrollUntilVisible(f, dy,
          scrollable: find.byType(Scrollable).first, maxScrolls: 30);
    } on StateError {
      // مش متبني في الاتجاه ده — نجرّب التاني.
    }
  }
  await t.ensureVisible(f);
  await t.pump(const Duration(milliseconds: 100));
}

/// يوصّل للعنصر (يسحب لو لسه ما اتبناش) ويضغط عليه.
Future<void> tapIt(WidgetTester t, Finder f) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await t.pump();
  await bringIntoView(t, f);
  await t.tap(f);
  await t.pump();
  await pumpTransitions(t);
}

/// عنصر «تعريف الشيفتات» في آخر القائمة (ListView كسول): لازم نوصله الأول
/// وإلا النص مش هيكون اتبنى لسه (run #158: الاختبارين الأولانيين فشلوا كده).
Future<void> revealDefs(WidgetTester t) async {
  await bringIntoView(t, find.byKey(const Key('shift-definitions-button')));
}

String _src(String path) => File(path).readAsStringSync();

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    await CafeProfileService.init();
  });

  group('تواريخ نسبية', () {
    final now = DateTime(2026, 12, 13, 15, 30);

    test('النهارده / امبارح / بكرة، وبعدهم تاريخ كامل', () {
      expect(friendlyDate(DateTime(2026, 12, 13, 0, 5), now: now), 'النهارده');
      expect(friendlyDate(DateTime(2026, 12, 13, 23, 59), now: now), 'النهارده');
      expect(friendlyDate(DateTime(2026, 12, 12, 23, 59), now: now), 'امبارح');
      expect(friendlyDate(DateTime(2026, 12, 14, 0, 1), now: now), 'بكرة');
      expect(friendlyDate(DateTime(2026, 12, 15), now: now), arabicDate(DateTime(2026, 12, 15)));
      expect(friendlyDate(DateTime(2026, 12, 11), now: now), arabicDate(DateTime(2026, 12, 11)));
    });

    test('الحساب بأيام التقويم مش بعدد الساعات: نفس النتيجة صباحًا ومساءً', () {
      final early = DateTime(2026, 12, 13, 0, 1);
      final late = DateTime(2026, 12, 13, 23, 59);
      final d = DateTime(2026, 12, 12, 23, 59);
      expect(friendlyDate(d, now: early), 'امبارح');
      expect(friendlyDate(d, now: late), 'امبارح');
      // بعد منتصف الليل بدقيقتين من «امبارح 23:59» لسه امبارح (مش النهارده).
      expect(friendlyDate(DateTime(2026, 12, 12, 23, 59), now: DateTime(2026, 12, 13, 0, 1)),
          'امبارح');
    });

    test('حدود الشهر والسنة والسنة الكبيسة', () {
      expect(friendlyDate(DateTime(2025, 12, 31, 23, 59), now: DateTime(2026, 1, 1, 0, 30)),
          'امبارح');
      expect(friendlyDate(DateTime(2026, 3, 1), now: DateTime(2026, 2, 28, 12)), 'بكرة');
      expect(friendlyDate(DateTime(2028, 2, 29), now: DateTime(2028, 2, 28, 12)), 'بكرة');
      expect(friendlyDate(DateTime(2028, 3, 1), now: DateTime(2028, 2, 28, 12)),
          arabicDate(DateTime(2028, 3, 1)));
    });

    test('calendarDayDiff: موجب = مستقبل', () {
      expect(calendarDayDiff(DateTime(2026, 12, 20), now: now), 7);
      expect(calendarDayDiff(DateTime(2026, 12, 6, 23), now: now), -7);
      expect(calendarDayDiff(now, now: now), 0);
    });

    test('مع الوقت: 24 ساعة و12 ساعة', () {
      expect(friendlyDateTime(DateTime(2026, 12, 13, 9, 5), now: now), 'النهارده · 09:05');
      expect(friendlyDateTime12(DateTime(2026, 12, 14, 17, 30), now: now), 'بكرة · 05:30 م');
      expect(friendlyDateTime(DateTime(2026, 12, 25, 9, 5), now: now),
          '${arabicDate(DateTime(2026, 12, 25))} · 09:05');
    });

    test('relativeDay القديمة بقت بنفس الكلمات المصرية', () {
      expect(relativeDay(DateTime.now()), 'النهارده');
    });

    test('حارس: النصوص اللي بتتحفظ أو بتتشارك ماتستخدمش تاريخ نسبي', () {
      // «النهارده» جوه إيصال أو كشف حساب أو رسالة محفوظة هتبقى غلط بكرة.
      for (final f in [
        'lib/services/closing_receipt.dart',
        'lib/services/statement_service.dart',
        'lib/services/assistant_controller.dart',
        'lib/services/backup_service.dart',
        'lib/services/supplier_orders.dart',
        'lib/screens/audit_log_screen.dart',
        'lib/screens/backup_screen.dart',
        'lib/screens/closing_receipt_screen.dart',
        'lib/screens/statement_screen.dart',
      ]) {
        final s = _src(f);
        expect(s.contains('friendlyDate'), isFalse, reason: f);
        expect(s.contains('relativeDay'), isFalse, reason: f);
      }
    });
  });

  group('تعريف الشيفتات — المنطق', () {
    test('من غير حفظ = الافتراضي القديم (صباحي/مسائي/ليلي من غير مواعيد)', () {
      final d = ShiftDefinitions.read();
      expect(d.map((e) => e.name), ['صباحي', 'مسائي', 'ليلي']);
      expect(d.every((e) => e.startMinute == null && e.endMinute == null), isTrue);
    });

    test('حفظ وقراءة بالمواعيد، والأسماء بتتقلّم', () async {
      await ShiftDefinitions.write(const [
        ShiftDefinition('  الصبح   بدري ', startMinute: 6 * 60, endMinute: 14 * 60),
        ShiftDefinition('بعد الضهر', startMinute: 14 * 60),
        ShiftDefinition('سهر'),
      ]);
      final d = ShiftDefinitions.read();
      expect(d.map((e) => e.name), ['الصبح بدري', 'بعد الضهر', 'سهر']);
      expect(d[0].startMinute, 360);
      expect(d[0].endMinute, 840);
      expect(d[1].startMinute, 840);
      expect(d[1].endMinute, isNull);
      expect(d[2].startMinute, isNull);
    });

    test('التحقق: فاضي، أكتر من الحد، اسم فاضي، اسم متكرر، اسم طويل، ميعاد غلط', () {
      expect(ShiftDefinitions.validate(const []), isNotNull);
      expect(
          ShiftDefinitions.validate([
            for (var i = 0; i < ShiftDefinitions.maxCount + 1; i++) ShiftDefinition('ش$i'),
          ]),
          isNotNull);
      expect(ShiftDefinitions.validate(const [ShiftDefinition('   ')]), 'اكتب اسم لكل شيفت.');
      expect(
          ShiftDefinitions.validate(const [ShiftDefinition('أ'), ShiftDefinition(' أ ')]),
          contains('متكرر'));
      expect(ShiftDefinitions.validate([ShiftDefinition('ا' * 21)]), contains('أطول'));
      expect(ShiftDefinitions.validate(const [ShiftDefinition('أ', startMinute: 24 * 60)]),
          contains('ميعاد غير صالح'));
      expect(ShiftDefinitions.validate(const [ShiftDefinition('أ', endMinute: -1)]),
          contains('ميعاد غير صالح'));
      expect(
          ShiftDefinitions.validate(const [
            ShiftDefinition('أ', startMinute: 0, endMinute: 24 * 60 - 1),
            ShiftDefinition('ب'),
          ]),
          isNull);
      expect(
          ShiftDefinitions.validate([
            for (var i = 0; i < ShiftDefinitions.maxCount; i++) ShiftDefinition('ش$i'),
          ]),
          isNull);
    });

    test('الحفظ غير الصالح بيرمي ومابيغيّرش المحفوظ', () async {
      await ShiftDefinitions.write(const [ShiftDefinition('ستاتي')]);
      await expectLater(
          ShiftDefinitions.write(const [ShiftDefinition('أ'), ShiftDefinition('أ')]),
          throwsA(isA<ArgumentError>()));
      expect(ShiftDefinitions.read().map((e) => e.name), ['ستاتي']);
    });

    test('بيانات تالفة = الافتراضي (مش كراش)', () async {
      for (final bad in ['مش json', '{"a":1}', '[]', '[1,"x",{"name":""},{"name":5}]']) {
        SharedPreferences.setMockInitialValues({ShiftDefinitions.key: bad});
        await StorageService.init();
        expect(ShiftDefinitions.read().map((e) => e.name), ['صباحي', 'مسائي', 'ليلي'],
            reason: bad);
      }
    });

    test('عنصر تالف بيتتجاهل، والمكرر والزايد عن الحد بيتشالوا، والميعاد الغلط بيتفضّى', () async {
      final raw = jsonEncode([
        {'name': 'أ', 'start': 60, 'end': 99999},
        'تالف',
        {'name': 'أ'},
        {'name': 'ب', 'start': 'x'},
        for (var i = 0; i < 10; i++) {'name': 'ز$i'},
      ]);
      SharedPreferences.setMockInitialValues({ShiftDefinitions.key: raw});
      await StorageService.init();
      final d = ShiftDefinitions.read();
      expect(d.length, ShiftDefinitions.maxCount);
      expect(d[0].name, 'أ');
      expect(d[0].startMinute, 60);
      expect(d[0].endMinute, isNull); // 99999 خارج اليوم
      expect(d[1].name, 'ب');
      expect(d[1].startMinute, isNull);
      expect(d.map((e) => e.name).toSet().length, d.length);
    });

    test('reset بيمسح المفتاح ويرجّع الافتراضي', () async {
      await ShiftDefinitions.write(const [ShiftDefinition('واحد')]);
      expect(StorageService.prefs.containsKey(ShiftDefinitions.key), isTrue);
      await ShiftDefinitions.reset();
      expect(StorageService.prefs.containsKey(ShiftDefinitions.key), isFalse);
      expect(ShiftDefinitions.read().map((e) => e.name), ['صباحي', 'مسائي', 'ليلي']);
    });

    test('النسخ الاحتياطي: المفتاح نوعه نص، ويتصدّر ويتفك ويرجع مطابق', () async {
      expect(BackupKeys.scalars['shift_definitions'], 's');
      await ShiftDefinitions.write(const [
        ShiftDefinition('الصبح', startMinute: 360, endMinute: 840),
        ShiftDefinition('المسا'),
      ]);
      final exported = BackupService.readPrefs(SharedPrefsStore(StorageService.prefs));
      final entry = exported['shift_definitions'] as Map;
      expect(entry['t'], 's');

      final data = sampleData();
      data['shift_definitions'] = entry;
      final text = BackupCodec.encode(BackupCodec.packPhotos(data, (p) => null),
          now: DateTime(2026, 12, 13, 10), appVersion: '1.3.1');
      final back = BackupCodec.decode(text);
      expect(back.snapshot.prefs['shift_definitions'], entry);
    });

    test('نسخة قديمة من غير المفتاح بتتفك عادي', () {
      final text = BackupCodec.encode(BackupCodec.packPhotos(sampleData(), (p) => null),
          now: DateTime(2026, 12, 13, 10), appVersion: '1.3.1');
      expect(BackupCodec.decode(text).snapshot.prefs.containsKey('shift_definitions'), isFalse);
    });
  });

  group('تعريف الشيفتات — واجهة', () {
    testWidgets('الافتراضي: «3 شيفت»، وإضافة شيفت وحفظ بيظهر اختصار في «ابدأ شيفت»', (tester) async {
      await pumpRtl(tester, const ShiftsScreen());
      await revealDefs(tester);
      expect(find.text('3 شيفت'), findsOneWidget);

      await tapIt(tester, find.byKey(const Key('shift-definitions-button')));
      expect(find.text('تعريف الشيفتات'), findsNWidgets(2)); // عنوان الشاشة + سطر الإعداد
      await tapIt(tester, find.byKey(const Key('shiftdef-add')));
      await tester.enterText(find.byKey(const Key('shiftdef-name-3')), 'الظهر');
      await tester.pump();
      await tapIt(tester, find.widgetWithText(FilledButton, 'حفظ'));
      await settleStorage(tester);

      expect(ShiftDefinitions.read().map((e) => e.name), ['صباحي', 'مسائي', 'ليلي', 'الظهر']);
      await revealDefs(tester);
      expect(find.text('4 شيفت'), findsOneWidget);

      // شاشة جديدة (التمرير يرجع لفوق) — مطاردة السحب فشلت في run #159-#161.
      await pumpRtl(tester, ShiftsScreen(key: UniqueKey()));
      await tapIt(tester, find.text('ابدأ شيفت'));
      expect(find.widgetWithText(ActionChip, 'الظهر'), findsOneWidget);
      expect(find.widgetWithText(ActionChip, 'صباحي'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('حذف شيفتات: آخر واحد مايتحذفش، والحفظ بيثبّت الباقي', (tester) async {
      await pumpRtl(tester, const ShiftsScreen());
      await tapIt(tester, find.byKey(const Key('shift-definitions-button')));
      await tapIt(tester, find.byKey(const Key('shiftdef-remove-2')));
      await tapIt(tester, find.byKey(const Key('shiftdef-remove-1')));
      final last = tester.widget<IconButton>(find.byKey(const Key('shiftdef-remove-0')));
      expect(last.onPressed, isNull);
      await tapIt(tester, find.widgetWithText(FilledButton, 'حفظ'));
      await settleStorage(tester);
      expect(ShiftDefinitions.read().map((e) => e.name), ['صباحي']);
      await revealDefs(tester);
      expect(find.text('1 شيفت'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('اسم فاضي أو مكرر: رسالة خطأ ومفيش حفظ', (tester) async {
      await pumpRtl(tester, const ShiftsScreen());
      await tapIt(tester, find.byKey(const Key('shift-definitions-button')));

      await tester.enterText(find.byKey(const Key('shiftdef-name-0')), '   ');
      await tester.pump();
      await tapIt(tester, find.widgetWithText(FilledButton, 'حفظ'));
      expect(find.text('اكتب اسم لكل شيفت.'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('shiftdef-name-0')), 'مسائي');
      await tester.pump();
      await tapIt(tester, find.widgetWithText(FilledButton, 'حفظ'));
      expect(find.textContaining('متكرر'), findsOneWidget);

      expect(StorageService.prefs.containsKey(ShiftDefinitions.key), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('«رجّع الافتراضي» + حفظ = مسح المفتاح', (tester) async {
      await tester.runAsync(() => ShiftDefinitions.write(const [ShiftDefinition('مخصص')]));
      await pumpRtl(tester, const ShiftsScreen());
      await revealDefs(tester);
      expect(find.text('1 شيفت'), findsOneWidget);
      await tapIt(tester, find.byKey(const Key('shift-definitions-button')));
      await tapIt(tester, find.byKey(const Key('shiftdef-reset')));
      await tapIt(tester, find.widgetWithText(FilledButton, 'حفظ'));
      await settleStorage(tester);
      expect(StorageService.prefs.containsKey(ShiftDefinitions.key), isFalse);
      await revealDefs(tester);
      expect(find.text('3 شيفت'), findsOneWidget);
    });

    testWidgets('ابدأ شيفت: أول تعريف مختار بمواعيده، والاختصار التاني بيبدّل الاسم والمواعيد',
        (tester) async {
      await tester.runAsync(() => ShiftDefinitions.write(const [
            ShiftDefinition('الصبح', startMinute: 6 * 60, endMinute: 14 * 60),
            ShiftDefinition('بعد الضهر'),
          ]));
      await pumpRtl(tester, const ShiftsScreen());
      await tapIt(tester, find.text('ابدأ شيفت'));

      TextField nameField() => tester.widget<TextField>(find.byType(TextField).first);
      expect(nameField().controller!.text, 'الصبح');
      expect(find.text('من 6:00 ص'), findsOneWidget);
      expect(find.text('إلى 2:00 م'), findsOneWidget);

      await tapIt(tester, find.widgetWithText(ActionChip, 'بعد الضهر'));
      expect(nameField().controller!.text, 'بعد الضهر');
      expect(find.text('بداية مخططة'), findsOneWidget);
      expect(find.text('نهاية مخططة'), findsOneWidget);

      await tapIt(tester, find.widgetWithText(ActionChip, 'الصبح'));
      expect(find.text('من 6:00 ص'), findsOneWidget);
      await tapIt(tester, find.widgetWithText(FilledButton, 'ابدأ'));
      await settleStorage(tester);

      final s = StorageService.shifts().single;
      expect(s.name, 'الصبح');
      expect(s.plannedStartMinute, 360);
      expect(s.plannedEndMinute, 840);
      expect(tester.takeException(), isNull);
    });

    testWidgets('تغيير التعريف مابيلمسش شيفت اتفتح قبل كده', (tester) async {
      await pumpRtl(tester, const ShiftsScreen());
      await tapIt(tester, find.text('ابدأ شيفت'));
      await tapIt(tester, find.widgetWithText(FilledButton, 'ابدأ'));
      await settleStorage(tester);
      expect(StorageService.shifts().single.name, 'صباحي');

      await tester.runAsync(() => ShiftDefinitions.write(const [ShiftDefinition('جديد')]));
      expect(StorageService.shifts().single.name, 'صباحي');
      expect(StorageService.shifts().single.plannedStartMinute, isNull);
    });
  });
}
