import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manager_assistant/design/format.dart';
import 'package:manager_assistant/design/widgets.dart';
import 'package:manager_assistant/models/customer.dart';
import 'package:manager_assistant/models/supplier.dart';
import 'package:manager_assistant/screens/receivables_screen.dart';
import 'package:manager_assistant/screens/statement_screen.dart';
import 'package:manager_assistant/screens/void_dialog.dart';
import 'package:manager_assistant/services/statement_service.dart';
import 'package:manager_assistant/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// شاشة طويلة عشان ListView يبني كل العناصر (مفيش عنصر برّه الشاشة).
void tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump();
  }
  await t.pumpAndSettle();
}

/// مورد حركاته كلها قديمة (2020) — فالفترة الافتراضية «هذا الشهر» فاضية دايمًا
/// بغض النظر عن تاريخ تشغيل الاختبار.
Supplier oldSupplier() => Supplier(
      id: 's1',
      name: 'مورد البن',
      itemType: 'بن',
      purchases: [
        SupplierPurchase(
            id: 'p1', item: 'بن', quantity: 5, unit: 'كيلو', total: 500, date: DateTime(2020, 1, 5)),
      ],
      payments: [SupplierPayment(id: 'y1', amount: 200, date: DateTime(2020, 1, 10))],
    );

Widget openerFor(Widget screen) => MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (c) => ElevatedButton(
            onPressed: () =>
                Navigator.push(c, MaterialPageRoute<void>(builder: (_) => screen)),
            child: const Text('افتح'),
          ),
        ),
      ),
    );

void main() {
  group('المستحقات — الرقم الرئيسي AppNetCard', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    testWidgets('مفيش عملاء: الإجمالي صفر + وصف بالكلمات', (tester) async {
      tallScreen(tester);
      await tester.pumpWidget(const MaterialApp(home: ReceivablesScreen()));
      await tester.pump();
      expect(find.byType(AppNetCard), findsOneWidget);
      final card = find.byType(AppNetCard);
      expect(find.descendant(of: card, matching: find.text('إجمالي فلوس لينا عند العملاء')),
          findsOneWidget);
      expect(find.descendant(of: card, matching: find.text(money(0))), findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('مفيش عميل عليه فلوس')),
          findsOneWidget);
    });

    testWidgets('عميل عليه 300: الرقم والعدد بالكلمات', (tester) async {
      tallScreen(tester);
      final c = Customer(id: 'a', name: 'سالم');
      c.addSale(CreditSale(
          id: 's1', item: 'بن', quantity: 1, unit: 'كيلو', total: 300, date: DateTime(2026, 10, 1)));
      await tester.runAsync(() => StorageService.saveCustomer(c));
      await tester.pumpWidget(const MaterialApp(home: ReceivablesScreen()));
      await settle(tester);
      final card = find.byType(AppNetCard);
      expect(card, findsOneWidget);
      expect(find.descendant(of: card, matching: find.text(money(300))), findsOneWidget);
      expect(find.descendant(of: card, matching: find.textContaining('عدد العملاء اللي عليهم فلوس: 1')),
          findsOneWidget);
    });
  });

  group('شاشة كشف الحساب', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    StatementScreen screen() => StatementScreen(
          title: 'كشف حساب مورد البن',
          build: (from, to) =>
              StatementService.forSupplier(oldSupplier(), from: from, to: to),
        );

    testWidgets('حالة فاضية للفترة + الرصيد بالكلمات + رجوع سليم', (tester) async {
      tallScreen(tester);
      await tester.pumpWidget(openerFor(screen()));
      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();

      expect(find.text('كشف حساب مورد البن'), findsOneWidget);
      expect(find.text('معاينة قبل المشاركة'), findsOneWidget);
      expect(find.text('مفيش حركات في الفترة دي.'), findsOneWidget);
      expect(find.byType(AppNetCard), findsOneWidget);
      expect(find.descendant(of: find.byType(AppNetCard), matching: find.text('الرصيد المتبقي')),
          findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(StatementScreen), findsNothing);
      expect(find.text('افتح'), findsOneWidget);
    });

    testWidgets('اختيار «كل الفترة» بيظهر الحركات ويحسب الرصيد', (tester) async {
      tallScreen(tester);
      await tester.pumpWidget(openerFor(screen()));
      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('كل الفترة'));
      await tester.pumpAndSettle();

      expect(find.text('مفيش حركات في الفترة دي.'), findsNothing);
      expect(find.text('الحركات (2)'), findsOneWidget);
      // 500 توريد − 200 دفعة = 300 متبقي للمورد
      expect(find.descendant(of: find.byType(AppNetCard), matching: find.text(money(300))),
          findsOneWidget);
    });
  });

  group('حوار تعديل المبلغ', () {
    ({double amount, String reason})? result;
    var closed = false;

    Widget host() => MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (c) => ElevatedButton(
                onPressed: () async {
                  result = await askAmountCorrection(c,
                      title: 'تعديل مبلغ', summary: 'توريد بن', current: 500);
                  closed = true;
                },
                child: const Text('عدّل'),
              ),
            ),
          ),
        );

    setUp(() {
      result = null;
      closed = false;
    });

    bool saveEnabled(WidgetTester t) =>
        t.widget<TextButton>(find.widgetWithText(TextButton, 'حفظ التعديل')).onPressed != null;

    testWidgets('الحفظ متعطّل لحد ما المبلغ يتغيّر والسبب يتكتب', (tester) async {
      await tester.pumpWidget(host());
      await tester.tap(find.text('عدّل'));
      await tester.pumpAndSettle();

      expect(saveEnabled(tester), isFalse); // نفس المبلغ + مفيش سبب

      await tester.enterText(find.widgetWithText(TextField, 'المبلغ الصح (ج)'), '50');
      await tester.pump();
      expect(saveEnabled(tester), isFalse); // مبلغ جديد بس من غير سبب

      await tester.enterText(find.widgetWithText(TextField, 'سبب التعديل (مطلوب)'), 'غلط');
      await tester.pump();
      expect(saveEnabled(tester), isTrue);
      expect(find.textContaining('بعد: ${money(50)}'), findsOneWidget);
    });

    testWidgets('حفظ بيرجّع المبلغ الجديد والسبب', (tester) async {
      await tester.pumpWidget(host());
      await tester.tap(find.text('عدّل'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'المبلغ الصح (ج)'), '50');
      await tester.enterText(find.widgetWithText(TextField, 'سبب التعديل (مطلوب)'), 'غلط');
      await tester.pump();
      await tester.tap(find.text('حفظ التعديل'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(result?.amount, 50);
      expect(result?.reason, 'غلط');
    });

    testWidgets('تراجع بيرجّع null ومفيش تعديل', (tester) async {
      await tester.pumpWidget(host());
      await tester.tap(find.text('عدّل'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تراجع'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(result, isNull);
    });
  });
}
