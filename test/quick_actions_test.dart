import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manager_assistant/models/customer.dart';
import 'package:manager_assistant/models/employee.dart';
import 'package:manager_assistant/models/shift.dart';
import 'package:manager_assistant/models/supplier.dart';
import 'package:manager_assistant/screens/quick_actions.dart';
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
      home: const Scaffold(body: Center(child: QuickActionCard())),
    );

Future<void> openSheet(WidgetTester t) async {
  await t.tap(find.byType(QuickActionCard));
  await t.pumpAndSettle();
}

Future<void> choose(WidgetTester t, QuickAction a) async {
  await t.tap(find.byKey(ValueKey('quick-${a.name}')));
  await settle(t);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
  });

  test('الـ11 إجراء كلهم موجودين مرة واحدة بترتيب المالك', () {
    expect(kQuickActions.length, 11);
    expect(kQuickActions.map((x) => x.action).toSet().length, 11);
    expect(kQuickActions.map((x) => x.action).toSet(), QuickAction.values.toSet());
    expect(kQuickActions.map((x) => x.label).toList(), [
      'بيع نقدي',
      'بيع آجل',
      'سداد لمورد',
      'سلفة لعامل',
      'راتب مدفوع',
      'مصروف',
      'توريد من مورد بالآجل',
      'تحصيل من عميل',
      'رد سلفة',
      'إيراد نقدي آخر',
      'مدفوعات أخرى',
    ]);
  });

  testWidgets('الشبكة بتعرض الـ11 إجراء من غير overflow (360dp وخط 1.3×)', (tester) async {
    screenSize(tester, width: 360);
    await tester.pumpWidget(host(textScale: 1.3));
    await openSheet(tester);
    for (final a in kQuickActions) {
      expect(find.text(a.label), findsOneWidget, reason: a.label);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('بيع نقدي من غير شيفت مفتوح: رسالة، ومفيش حاجة اتسجلت', (tester) async {
    screenSize(tester);
    await tester.pumpWidget(host());
    await openSheet(tester);
    await choose(tester, QuickAction.cashSale);
    expect(find.text('مفيش شيفت مفتوح'), findsOneWidget);
    expect(StorageService.shifts(), isEmpty);
  });

  testWidgets('مع شيفت مفتوح: بيع نقدي / إيراد آخر / مصروف بيفتحوا نماذج الشيفت الموجودة', (tester) async {
    screenSize(tester);
    await tester.runAsync(() => StorageService.saveShift(Shift(
        id: 's1', businessDate: '2026-12-09', name: 'صباحي', openedAt: DateTime.now())));

    for (final c in [
      (QuickAction.cashSale, 'مبيعات الكاش للشيفت'),
      (QuickAction.otherIncome, 'دخل نقدي آخر'),
      (QuickAction.expense, 'مصروف نقدي (تشغيل)'),
    ]) {
      await tester.pumpWidget(host());
      await openSheet(tester);
      await choose(tester, c.$1);
      expect(find.text(c.$2), findsOneWidget, reason: c.$2);
      await tester.tapAt(const Offset(5, 5)); // إغلاق النموذج
      await tester.pumpAndSettle();
    }
  });

  testWidgets('رد سلفة ومدفوعات أخرى: شرح صريح إن مفيش نموذج، من غير تسجيل', (tester) async {
    screenSize(tester);
    await tester.runAsync(() => StorageService.saveEmployee(Employee(
        id: 'e1', name: 'عادل', role: 'ويتر', startDate: DateTime(2026, 1, 1), salaryMonthly: 3000)));
    await tester.pumpWidget(host());

    await openSheet(tester);
    await choose(tester, QuickAction.advanceRepayment);
    expect(find.textContaining('لسه ملوش نموذج تسجيل'), findsOneWidget);
    await tester.tap(find.text('تمام'));
    await tester.pumpAndSettle();

    await openSheet(tester);
    await choose(tester, QuickAction.otherPayments);
    expect(find.textContaining('لسه ملهاش نموذج مستقل'), findsOneWidget);

    final e = StorageService.employees().single;
    expect(e.advances, isEmpty);
    expect(e.payments, isEmpty);
  });

  testWidgets('مفيش عملاء/موردين/موظفين: رسالة بدل شاشة فاضية', (tester) async {
    screenSize(tester);
    for (final c in [
      (QuickAction.creditSale, 'مفيش عملاء لسه'),
      (QuickAction.paySupplier, 'مفيش موردين لسه'),
      (QuickAction.employeeAdvance, 'مفيش موظفين لسه'),
    ]) {
      await tester.pumpWidget(host());
      await openSheet(tester);
      await choose(tester, c.$1);
      expect(find.text(c.$2), findsOneWidget, reason: c.$2);
      await tester.tap(find.text('لاحقًا'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('سلفة لعامل: اختيار الموظف بيفتح نموذج السلفة الموجود', (tester) async {
    screenSize(tester);
    await tester.runAsync(() => StorageService.saveEmployee(Employee(
        id: 'e1', name: 'عادل', role: 'ويتر', startDate: DateTime(2026, 1, 1), salaryMonthly: 3000)));
    await tester.pumpWidget(host());
    await openSheet(tester);
    await choose(tester, QuickAction.employeeAdvance);
    expect(find.text('سلفة لمين؟'), findsOneWidget);

    await tester.tap(find.text('عادل'));
    await settle(tester);
    expect(find.text('سلفة لـ عادل'), findsOneWidget);
    expect(StorageService.employees().single.advances, isEmpty); // لسه ما اتسجّلش
  });

  testWidgets('بيع آجل: اختيار العميل بيفتح نموذج البيع الموجود', (tester) async {
    screenSize(tester);
    await tester.runAsync(() =>
        StorageService.saveCustomer(Customer(id: 'c1', name: 'أبو أحمد')));
    await tester.pumpWidget(host());
    await openSheet(tester);
    await choose(tester, QuickAction.creditSale);
    await tester.tap(find.text('أبو أحمد'));
    await settle(tester);
    expect(find.text('بيع آجل لمين؟'), findsNothing);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(StorageService.customers().single.sales, isEmpty);
  });

  testWidgets('سداد لمورد ما عليهوش مستحقات: رسالة وماينفتحش نموذج دفع', (tester) async {
    screenSize(tester);
    await tester.runAsync(() => StorageService.saveSupplier(
        Supplier(id: 'm1', name: 'مورد اللبن', itemType: 'لبن')));
    await tester.pumpWidget(host());
    await openSheet(tester);
    await choose(tester, QuickAction.paySupplier);
    await tester.tap(find.text('مورد اللبن'));
    await settle(tester);
    expect(find.text('المورد ده مفيش عليه مستحقات للسداد.'), findsOneWidget);
    expect(StorageService.suppliers().single.payments, isEmpty);
  });
}
