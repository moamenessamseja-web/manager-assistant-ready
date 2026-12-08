import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manager_assistant/app_shell.dart';
import 'package:manager_assistant/design/semantic.dart';
import 'package:manager_assistant/design/strings.dart';
import 'package:manager_assistant/design/tokens.dart';
import 'package:manager_assistant/screens/instructions_screen.dart';

/// جهاز لغته إنجليزي (LTR) — ده السيناريو اللي كان بيبوّظ الاتجاه.
void deviceInEnglish(WidgetTester tester) {
  tester.platformDispatcher.localeTestValue = const Locale('en');
  addTearDown(tester.platformDispatcher.clearLocaleTestValue);
}

void phoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUp(() => L.setLang('ar'));
  tearDown(() => L.setLang('ar'));

  group('الاتجاه فوق الـNavigator (جهاز لغته إنجليزي)', () {
    testWidgets('الصفحة الرئيسية RTL', (tester) async {
      deviceInEnglish(tester);
      TextDirection? dir;
      await tester.pumpWidget(buildManagerMaterialApp(
        home: Builder(builder: (c) {
          dir = Directionality.of(c);
          return const Scaffold(body: Text('أهلًا'));
        }),
      ));
      expect(dir, TextDirection.rtl);
    });

    testWidgets('شاشة بـpush RTL', (tester) async {
      deviceInEnglish(tester);
      TextDirection? pushed;
      await tester.pumpWidget(buildManagerMaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: ElevatedButton(
              onPressed: () => Navigator.push(
                c,
                MaterialPageRoute<void>(builder: (c2) {
                  pushed = Directionality.of(c2);
                  return const Scaffold(body: Text('شاشة'));
                }),
              ),
              child: const Text('افتح'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();
      expect(pushed, TextDirection.rtl);
    });

    testWidgets('حوار وbottom sheet RTL', (tester) async {
      deviceInEnglish(tester);
      phoneScreen(tester);
      TextDirection? dialogDir;
      TextDirection? sheetDir;
      await tester.pumpWidget(buildManagerMaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: Column(children: [
              ElevatedButton(
                onPressed: () => showDialog<void>(
                  context: c,
                  builder: (c2) {
                    dialogDir = Directionality.of(c2);
                    return const AlertDialog(content: Text('حوار'));
                  },
                ),
                child: const Text('حوار'),
              ),
              ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: c,
                  builder: (c2) {
                    sheetDir = Directionality.of(c2);
                    return const SizedBox(height: 80, child: Text('ورقة'));
                  },
                ),
                child: const Text('ورقة'),
              ),
            ]),
          ),
        ),
      ));
      await tester.tap(find.widgetWithText(ElevatedButton, 'حوار'));
      await tester.pumpAndSettle();
      expect(dialogDir, TextDirection.rtl);
      await tester.tapAt(const Offset(5, 5)); // قفل الحوار
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'ورقة'));
      await tester.pumpAndSettle();
      expect(sheetDir, TextDirection.rtl);
    });

    testWidgets('اللغة الإنجليزية في التطبيق = LTR', (tester) async {
      L.setLang('en');
      TextDirection? dir;
      await tester.pumpWidget(buildManagerMaterialApp(
        home: Builder(builder: (c) {
          dir = Directionality.of(c);
          return const Scaffold(body: Text('Hi'));
        }),
      ));
      expect(dir, TextDirection.ltr);
    });
  });

  group('نصوص الـpickers بالعربي (لازم لمنتقي وقت بداية اليوم)', () {
    testWidgets('ص / م من MaterialLocalizations', (tester) async {
      deviceInEnglish(tester);
      late MaterialLocalizations loc;
      await tester.pumpWidget(buildManagerMaterialApp(
        home: Builder(builder: (c) {
          loc = MaterialLocalizations.of(c);
          return const Scaffold(body: SizedBox());
        }),
      ));
      expect(loc.anteMeridiemAbbreviation, 'ص');
      expect(loc.postMeridiemAbbreviation, 'م');
    });

    testWidgets('showTimePicker بيفتح من غير أخطاء', (tester) async {
      deviceInEnglish(tester);
      phoneScreen(tester);
      await tester.pumpWidget(buildManagerMaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: ElevatedButton(
              onPressed: () => showTimePicker(
                  context: c, initialTime: const TimeOfDay(hour: 5, minute: 0)),
              child: const Text('وقت'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('وقت'));
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);
    });
  });

  group('تعليمات الاستخدام', () {
    testWidgets('RTL والشرطة ودجت لوحدها مش جوه النص', (tester) async {
      deviceInEnglish(tester);
      phoneScreen(tester);
      await tester.pumpWidget(
          buildManagerMaterialApp(home: const InstructionsScreen()));
      final ctx = tester.element(find.byType(InstructionsScreen));
      expect(Directionality.of(ctx), TextDirection.rtl);

      await tester.tap(find.text('تسجيل التوريد والمشتريات'));
      await tester.pumpAndSettle();
      expect(find.text('•'), findsWidgets);
      final inlineBullet = find.byWidgetPredicate(
          (w) => w is Text && (w.data ?? '').startsWith('• '));
      expect(inlineBullet, findsNothing);
      expect(find.textContaining('المورد عجمي جاب'), findsOneWidget);
    });
  });

  group('AppSemantic', () {
    test('كل معنى له لون وأيقونة وكلمة، ومفيش اتنين بنفس اللون+الأيقونة', () {
      final all = AppMeaning.values.map(AppSemantic.of).toList();
      for (final s in all) {
        expect(s.word.trim(), isNotEmpty);
      }
      final keys = {for (final s in all) '${s.color.toARGB32()}-${s.icon.codePoint}'};
      expect(keys.length, AppMeaning.values.length);
      expect({for (final s in all) s.word}.length, AppMeaning.values.length);
    });

    test('لك برّه مش أخضر (الأخضر = مسدّد) وعليك ذهبي', () {
      expect(AppSemantic.of(AppMeaning.owedToUs).color,
          isNot(AppSemantic.of(AppMeaning.settled).color));
      expect(AppSemantic.of(AppMeaning.weOwe).color, AppColors.accentStrong);
      expect(AppSemantic.of(AppMeaning.overdue).color, AppColors.danger);
      expect(AppSemantic.of(AppMeaning.settled).color, AppColors.success);
    });
  });
}
