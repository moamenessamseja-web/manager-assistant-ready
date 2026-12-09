import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manager_assistant/design/format.dart';
import 'package:manager_assistant/models/customer.dart';
import 'package:manager_assistant/models/shift.dart';
import 'package:manager_assistant/models/supplier.dart';
import 'package:manager_assistant/screens/quick_actions.dart';
import 'package:manager_assistant/screens/today_screen.dart';
import 'package:manager_assistant/services/shift_card_state.dart';
import 'package:manager_assistant/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump();
  }
  await t.pumpAndSettle();
}

void screenSize(WidgetTester tester, {double width = 800}) {
  tester.view.physicalSize = Size(width, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget host({double textScale = 1.0}) => MaterialApp(
      locale: const Locale('ar'),
      builder: (ctx, w) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(textScale)),
        child: Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
      home: const TodayScreen(),
    );

void main() {
  group('ShiftCardState (دالة نقية)', () {
    final now = DateTime(2026, 12, 9, 15, 0);
    Shift shift(String id, {DateTime? closedAt}) => Shift(
        id: id,
        businessDate: '2026-12-09',
        name: 'شيفت $id',
        openedAt: DateTime(2026, 12, 9, 8),
        closedAt: closedAt);

    test('شيفت مفتوح ← open', () {
      final st = ShiftCardState.of([shift('a')], const [], now: now, startHour: 5);
      expect(st.kind, ShiftCardKind.open);
      expect(st.open?.id, 'a');
    });

    test('مفيش شيفتات ← start', () {
      final st = ShiftCardState.of(const [], const [], now: now, startHour: 5);
      expect(st.kind, ShiftCardKind.start);
    });

    test('شيفتات مقفولة واليوم ما اتجمّعش ← closeDay', () {
      final st = ShiftCardState.of(
          [shift('a', closedAt: DateTime(2026, 12, 9, 14))], const [],
          now: now, startHour: 5);
      expect(st.kind, ShiftCardKind.closeDay);
    });

    test('شيفت مقفول من يوم تشغيلي تاني ← start', () {
      final old = Shift(
          id: 'old',
          businessDate: '2026-12-05',
          name: 'قديم',
          openedAt: DateTime(2026, 12, 5, 8),
          closedAt: DateTime(2026, 12, 5, 16));
      final st = ShiftCardState.of([old], const [], now: now, startHour: 5);
      expect(st.kind, ShiftCardKind.start);
    });
  });

  group('شاشة اليوم', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    Future<void> seedMoney(WidgetTester tester) async {
      await tester.runAsync(() async {
        await StorageService.saveSupplier(
            Supplier(id: 'm1', name: 'مورد البن', itemType: 'بن', totalOwed: 8800));
        await StorageService.saveCustomer(Customer(id: 'c1', name: 'أبو أحمد', sales: [
          CreditSale(id: 's1', item: 'قهوة', total: 450, date: DateTime.now()),
        ]));
      });
    }

    testWidgets('لك برّه وعليك بنفس الحجم، والرقم مش متكرر، وفيه كارت إجراء سريع', (tester) async {
      screenSize(tester);
      await seedMoney(tester);
      await tester.pumpWidget(host());
      await settle(tester);

      expect(find.text('لك برّه'), findsOneWidget);
      expect(find.text('عليك'), findsOneWidget);
      expect(find.text(money(8800)), findsOneWidget); // مرة واحدة بس (من غير شارة مكررة)
      expect(find.text(money(450)), findsOneWidget);
      expect(find.byType(QuickActionCard), findsOneWidget);

      final owedCard = find.ancestor(of: find.text('لك برّه'), matching: find.byType(Card));
      final weOweCard = find.ancestor(of: find.text('عليك'), matching: find.byType(Card));
      if (owedCard.evaluate().isNotEmpty && weOweCard.evaluate().isNotEmpty) {
        expect(tester.getSize(owedCard.first), tester.getSize(weOweCard.first));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('كارت الشيفت: مفيش شيفت ← افتح شيفت، ومع شيفت مفتوح ← اقفل الشيفت', (tester) async {
      screenSize(tester);
      await tester.pumpWidget(host());
      await settle(tester);
      expect(find.text('مفيش شيفت مفتوح'), findsOneWidget);
      expect(find.text('افتح شيفت'), findsOneWidget);

      await tester.runAsync(() => StorageService.saveShift(Shift(
          id: 'o1',
          businessDate: '2026-12-09',
          name: 'صباحي',
          openedAt: DateTime.now())));
      await settle(tester);
      expect(find.text('شيفت مفتوح: صباحي'), findsOneWidget);
      expect(find.text('اقفل الشيفت'), findsOneWidget);
      expect(find.text('افتح شيفت'), findsNothing);
    });

    testWidgets('عرض ضيق 360dp وخط 1.3× من غير overflow', (tester) async {
      screenSize(tester, width: 360);
      await seedMoney(tester);
      await tester.pumpWidget(host(textScale: 1.3));
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
