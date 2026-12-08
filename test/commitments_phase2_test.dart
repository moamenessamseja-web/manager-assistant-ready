import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manager_assistant/design/brand.dart';
import 'package:manager_assistant/design/status_labels.dart';
import 'package:manager_assistant/models/commitment.dart';
import 'package:manager_assistant/models/reminder.dart';
import 'package:manager_assistant/screens/memory_lists.dart';
import 'package:manager_assistant/screens/memory_screen.dart';
import 'package:manager_assistant/services/commitment_groups.dart';
import 'package:manager_assistant/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// حفظ فعلي في التخزين: بيحتاج runAsync + pump عشان الكتابة ما تفضلش معلّقة.
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump();
  }
  await t.pumpAndSettle();
}

void tallScreen(WidgetTester tester, {double width = 800}) {
  tester.view.physicalSize = Size(width, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Commitment c(String id, String person, DateTime due,
        {String status = 'pending', double? amount}) =>
    Commitment(
      id: id,
      textOriginal: 'بند $id',
      person: person,
      type: 'task',
      amount: amount,
      dueDate: due,
      remindAt: due,
      status: status,
    );

Widget host(Widget child, {double textScale = 1.0}) => MaterialApp(
      locale: const Locale('ar'),
      builder: (ctx, w) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(textScale)),
        child: Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
      home: child,
    );

void main() {
  group('CommitmentGroups (دالة نقية)', () {
    final now = DateTime(2026, 12, 9, 15, 30);

    test('كل التزام في قسم واحد بس، والنهارده مش بيتكرر في جاي', () {
      final g = CommitmentGroups.of([
        c('old', 'أ', DateTime(2026, 12, 7, 10)),
        c('today-am', 'ب', DateTime(2026, 12, 9, 9)),
        c('today-pm', 'ج', DateTime(2026, 12, 9, 17)),
        c('tomorrow', 'د', DateTime(2026, 12, 10, 8)),
        c('done-old', 'هـ', DateTime(2026, 12, 1), status: 'done'),
      ], now: now);
      expect(g.overdue.map((x) => x.id), ['old']);
      expect(g.today.map((x) => x.id), ['today-am', 'today-pm']);
      expect(g.upcoming.map((x) => x.id), ['tomorrow']);
      expect(g.history.map((x) => x.id), ['done-old']);
      expect(g.pendingCount, 4);
    });

    test('المنتهي لا يدخل أي قسم معلّق مهما كان تاريخه', () {
      final g = CommitmentGroups.of([
        c('d1', 'أ', DateTime(2026, 12, 9, 17), status: 'done'),
        c('d2', 'ب', DateTime(2026, 12, 20), status: 'done'),
      ], now: now);
      expect(g.pendingCount, 0);
      expect(g.history.length, 2);
    });

    test('التأجيل يوم بحساب التقويم ويحافظ على الساعة والدقيقة', () {
      final d = CommitmentGroups.plusOneDay(DateTime(2026, 12, 31, 17, 45));
      expect(d, DateTime(2027, 1, 1, 17, 45));
    });
  });

  group('نصوص الحالات', () {
    test('كل حالة تذكير بالعربي ومفيش نص خام بالإنجليزي', () {
      for (final s in [
        'created',
        'scheduled',
        'delivered',
        'cancelled',
        'permission_required',
        'channel_disabled',
        'schedule_failed',
        'something_new',
      ]) {
        final label = reminderStatusAr(s, true);
        expect(RegExp(r'[A-Za-z_]').hasMatch(label), isFalse, reason: '$s -> $label');
        expect(label.isNotEmpty, isTrue);
      }
      expect(reminderStatusAr('scheduled', true), 'مجدول');
      expect(reminderStatusAr('scheduled', false), 'متوقف');
      expect(commitmentStatusAr('pending'), 'قائم');
      expect(commitmentStatusAr('done'), 'تم');
      expect(commitmentStatusAr('x'), 'غير معروف');
    });

    test('بصمة المالك مكان «v1.0»', () {
      expect(AppBrand.signature, contains('moamenessam.seja@gmail.com'));
      expect(AppBrand.signature.contains('v1.0'), isFalse);
    });
  });

  group('شاشة «اللي عليك»', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    Future<void> seed(WidgetTester tester, List<Commitment> items) async {
      await tester.runAsync(() async {
        for (final x in items) {
          await StorageService.saveCommitment(x);
        }
      });
    }

    final now = DateTime.now();
    DateTime day(int plus, int hour) =>
        DateTime(now.year, now.month, now.day + plus, hour, 0);

    testWidgets('المعلّق بس بأقسام، والمنتهي مخفي ورا «السجل»', (tester) async {
      tallScreen(tester);
      await seed(tester, [
        c('a', 'متأخر قديم', day(-3, 10)),
        c('b', 'بند اليوم', day(0, 23)),
        c('c', 'بكرة', day(2, 9)),
        c('d', 'خلصان', day(-5, 9), status: 'done'),
      ]);
      await tester.pumpWidget(host(const CommitmentsListScreen()));
      await settle(tester);

      expect(find.text('اتأخر'), findsOneWidget);
      expect(find.text('النهارده'), findsWidgets);
      expect(find.text('جاي'), findsOneWidget);
      expect(find.text('متأخر قديم'), findsOneWidget);
      expect(find.text('خلصان'), findsNothing);

      await tester.tap(find.text('السجل'));
      await settle(tester);
      expect(find.text('سجل اللي عليك'), findsOneWidget);
      expect(find.text('خلصان'), findsOneWidget);
      expect(find.text('متأخر قديم'), findsNothing);
    });

    testWidgets('حالة فاضية: مفيش حاجة عليك النهارده', (tester) async {
      tallScreen(tester);
      await seed(tester, [c('d', 'خلصان', day(-5, 9), status: 'done')]);
      await tester.pumpWidget(host(const CommitmentsListScreen()));
      await settle(tester);
      expect(find.text('مفيش حاجة عليك النهارده'), findsOneWidget);
    });

    testWidgets('زر «تم» بيشيل البند من المعلّق وبينقله للسجل فعلًا', (tester) async {
      tallScreen(tester);
      await seed(tester, [c('a', 'بند للإنجاز', day(0, 23))]);
      await tester.pumpWidget(host(const CommitmentsListScreen()));
      await settle(tester);
      expect(find.text('بند للإنجاز'), findsOneWidget);

      await tester.tap(find.byTooltip('تم'));
      await settle(tester);

      expect(find.text('بند للإنجاز'), findsNothing);
      expect(find.text('مفيش حاجة عليك النهارده'), findsOneWidget);
      expect(StorageService.commitments().single.status, 'done');
    });

    testWidgets('عرض ضيق 360dp وخط 1.3× من غير overflow + رجوع سليم', (tester) async {
      tallScreen(tester, width: 360);
      await seed(tester, [
        c('a', 'مورد اللبن الطويل جدًا اسمه', day(-1, 9), amount: 1250),
        c('b', 'عام', day(0, 20)),
        c('c', 'جمال', day(3, 9), amount: 80),
      ]);
      await tester.pumpWidget(host(
        Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.push(ctx,
                    MaterialPageRoute<void>(builder: (_) => const CommitmentsListScreen())),
                child: const Text('افتح'),
              ),
            ),
          ),
        ),
        textScale: 1.3,
      ));
      await tester.tap(find.text('افتح'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(CommitmentsListScreen), findsOneWidget);

      await tester.pageBack();
      await settle(tester);
      expect(find.byType(CommitmentsListScreen), findsNothing);
      expect(find.text('افتح'), findsOneWidget);
    });
  });

  group('الدفتر (النشاط الأخير)', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    testWidgets('حالة التذكير بالعربي، وتذكير القاعدة المتكررة مش نشاط', (tester) async {
      tallScreen(tester);
      final due = DateTime.now().add(const Duration(days: 2));
      await tester.runAsync(() async {
        await StorageService.saveReminder(Reminder(
            id: 'r1', title: 'تذكير عادي', body: 'اتصل بالمورد', dueAt: due, status: 'scheduled'));
        await StorageService.saveReminder(Reminder(
            id: 'r2',
            title: 'قاعدة الإيجار',
            body: 'دفع الإيجار',
            dueAt: due,
            status: 'scheduled',
            relatedEntityId: 'rule-1',
            relatedEntityType: 'rule'));
      });
      await tester.pumpWidget(host(const MemoryScreen()));
      await settle(tester);

      expect(find.text('scheduled'), findsNothing);
      expect(find.text('تذكير عادي'), findsOneWidget);
      expect(find.text('مجدول'), findsWidgets);
      expect(find.text('قاعدة الإيجار'), findsNothing);
    });
  });
}
