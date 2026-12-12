import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manager_assistant/models/shortage.dart';
import 'package:manager_assistant/models/supplier.dart';
import 'package:manager_assistant/screens/shortages_screen.dart';
import 'package:manager_assistant/screens/supplier_orders_screen.dart';
import 'package:manager_assistant/services/storage_service.dart';
import 'package:manager_assistant/services/supplier_orders.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// المرحلة 5 — «وصّي الموردين»: تجميع النواقص القائمة حسب المورد، رسالة جاهزة،
/// وتعليم «تم الطلب» بتأكيد. مفيش أي أثر على حسابات الموردين.
ShortageItem sh(
  String id,
  String name, {
  double? q,
  String unit = '',
  String note = '',
  String supplierId = '',
  String supplierName = '',
  String status = ShortageItem.pending,
  int minute = 0,
}) {
  final x = ShortageItem(
    id: id,
    item: name,
    quantity: q,
    unit: unit,
    note: note,
    supplierId: supplierId,
    supplierName: supplierName,
    createdAt: DateTime(2026, 12, 10, 9, minute),
  );
  if (status != ShortageItem.pending) x.setStatus(status, DateTime(2026, 12, 10, 10, minute));
  return x;
}

Future<void> pumpRtl(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(720, 1480); // 360x740 logical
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

Future<void> tapScrolled(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(f);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
  });

  group('التجميع حسب المورد', () {
    test('بيجمّع القائمة فقط (مطلوب + تم الطلب) ويستبعد تم الشراء والملغي', () {
      final g = SupplierOrders.group([
        sh('1', 'بن', supplierId: 's1', supplierName: 'جمال'),
        sh('2', 'لبن', supplierId: 's1', supplierName: 'جمال', status: ShortageItem.ordered),
        sh('3', 'سكر', supplierId: 's1', supplierName: 'جمال', status: ShortageItem.purchased),
        sh('4', 'أكواب', supplierId: 's1', supplierName: 'جمال', status: ShortageItem.cancelled),
      ]);
      expect(g, hasLength(1));
      expect(g.single.items.map((x) => x.id), ['1', '2']);
      expect(g.single.pendingItems.map((x) => x.id), ['1']);
      expect(g.single.orderedItems.map((x) => x.id), ['2']);
    });

    test('مورد لكل مجموعة، «بدون مورد» آخر واحدة، وفاضية = مش موجودة', () {
      final g = SupplierOrders.group([
        sh('1', 'فلتر'),
        sh('2', 'بن', supplierId: 's2', supplierName: 'ياسر'),
        sh('3', 'لبن', supplierId: 's1', supplierName: 'جمال'),
        sh('4', 'سكر', supplierId: 's1', supplierName: 'جمال'),
      ]);
      expect(g.map((x) => x.supplierName), ['جمال', 'ياسر', '']);
      expect(g.last.hasSupplier, isFalse);
      expect(g.last.items.single.item, 'فلتر');
      expect(g.first.items.map((x) => x.item), ['لبن', 'سكر']);

      final onlySupplied = SupplierOrders.group([sh('1', 'بن', supplierId: 's2', supplierName: 'ياسر')]);
      expect(onlySupplied.any((x) => !x.hasSupplier), isFalse);
      expect(SupplierOrders.group(const []), isEmpty);
    });

    test('الاسم الحالي للمورد بيغلب الاسم القديم المحفوظ مع النقص، والمحذوف بيرجع للمحفوظ', () {
      final items = [
        sh('1', 'بن', supplierId: 's1', supplierName: 'اسم قديم'),
        sh('2', 'لبن', supplierId: 'gone', supplierName: 'مورد اتمسح'),
      ];
      final g = SupplierOrders.group(items, suppliers: [
        Supplier(id: 's1', name: 'جمال الجديد', itemType: 'بن'),
      ]);
      expect(g.map((x) => x.supplierName), containsAll(['جمال الجديد', 'مورد اتمسح']));
      expect(g.map((x) => x.supplierName), isNot(contains('اسم قديم')));
    });

    test('اسم مورد من غير معرّف بيتجمّع بالاسم', () {
      final g = SupplierOrders.group([
        sh('1', 'بن', supplierName: 'أبو علي'),
        sh('2', 'سكر', supplierName: 'أبو علي'),
      ]);
      expect(g, hasLength(1));
      expect(g.single.hasSupplier, isTrue);
      expect(g.single.items, hasLength(2));
    });
  });

  group('نص الرسالة', () {
    test('صنف + كمية + وحدة + ملاحظة، وتاريخ واسم الكافيه', () {
      final text = SupplierOrders.renderText(
        supplierName: 'جمال',
        items: [
          sh('1', 'بن', q: 5, unit: 'كيلو', note: 'من النوع الغامق'),
          sh('2', 'لبن', q: 12, unit: 'لتر'),
          sh('3', 'فلتر'),
          sh('4', 'نعناع', q: 2.5, unit: 'كيلو'),
        ],
        now: DateTime(2026, 12, 12, 9),
        businessName: 'كافيه الورد',
      );
      expect(
        text,
        [
          'السلام عليكم يا جمال',
          'محتاجين من حضرتك الأصناف دي:',
          '',
          '1. بن — 5 كيلو (من النوع الغامق)',
          '2. لبن — 12 لتر',
          '3. فلتر',
          '4. نعناع — 2.5 كيلو',
          '',
          'التاريخ: 12/12/2026',
          'من: كافيه الورد',
          'شكرًا',
        ].join('\n'),
      );
    });

    test('من غير اسم كافيه: مفيش سطر «من»', () {
      final text = SupplierOrders.renderText(
        supplierName: 'جمال',
        items: [sh('1', 'بن')],
        now: DateTime(2026, 1, 5),
      );
      expect(text, isNot(contains('من:')));
      expect(text, contains('التاريخ: 5/1/2026'));
    });
  });

  group('تم الطلب', () {
    test('بيحوّل «مطلوب» بس، وبيسجّل سطر في التاريخ، وبيسيب الباقي زي ما هو', () {
      final a = sh('1', 'بن', supplierId: 's1', supplierName: 'جمال');
      final b = sh('2', 'لبن', supplierId: 's1', supplierName: 'جمال', status: ShortageItem.ordered);
      final c = sh('3', 'سكر', supplierId: 's1', supplierName: 'جمال', status: ShortageItem.purchased);
      final bHistory = b.history.length;
      final changed = SupplierOrders.markOrdered([a, b, c], DateTime(2026, 12, 12, 11), supplierName: 'جمال');
      expect(changed, [a]);
      expect(a.status, ShortageItem.ordered);
      expect(a.history.last.status, ShortageItem.ordered);
      expect(a.history.last.note, 'طلب لـ جمال');
      expect(a.completedAt, isNull);
      expect(b.history.length, bHistory);
      expect(c.status, ShortageItem.purchased);
    });

    test('بيتحفظ، ومفيش أي تغيير في حساب المورد', () async {
      final sup = Supplier(id: 's1', name: 'جمال', itemType: 'لبن');
      await StorageService.saveSupplier(sup);
      final supplierBefore = jsonEncode(StorageService.suppliers().single.toJson());
      final balanceBefore = StorageService.suppliers().single.balanceDue;
      await StorageService.saveShortage(sh('1', 'بن', q: 5, unit: 'كيلو', supplierId: 's1', supplierName: 'جمال'));

      final x = StorageService.shortages().single;
      for (final c in SupplierOrders.markOrdered([x], DateTime(2026, 12, 12, 11), supplierName: 'جمال')) {
        await StorageService.saveShortage(c);
      }
      await StorageService.init(); // محاكاة إعادة تشغيل
      final r = StorageService.shortages().single;
      expect(r.status, ShortageItem.ordered);
      expect(r.history.map((e) => e.status), [ShortageItem.pending, ShortageItem.ordered]);
      expect(jsonEncode(StorageService.suppliers().single.toJson()), supplierBefore);
      expect(StorageService.suppliers().single.balanceDue, balanceBefore);
    });
  });

  group('الواجهة', () {
    testWidgets('زر «وصّي الموردين» بيظهر في النواقص لما فيه نواقص قائمة بس', (tester) async {
      await pumpRtl(tester, const ShortagesScreen());
      expect(find.byKey(const ValueKey('open-supplier-orders')), findsNothing);
      await tester.runAsync(() => StorageService.saveShortage(sh('1', 'بن', q: 5, unit: 'كيلو')));
      await settleStorage(tester);
      expect(find.byKey(const ValueKey('open-supplier-orders')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('حالة فارغة', (tester) async {
      await pumpRtl(tester, const SupplierOrdersScreen());
      expect(find.text('مفيش نواقص تتوصّى'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('مجموعات المورد و«بدون مورد»، ومعاينة بنفس نص الرسالة', (tester) async {
      await tester.runAsync(() async {
        await StorageService.saveSupplier(Supplier(id: 's1', name: 'جمال', itemType: 'لبن'));
        await StorageService.saveShortage(
            sh('n1', 'بن', q: 5, unit: 'كيلو', supplierId: 's1', supplierName: 'جمال', minute: 1));
        await StorageService.saveShortage(
            sh('n2', 'لبن', q: 12, unit: 'لتر', supplierId: 's1', supplierName: 'جمال', minute: 2));
        await StorageService.saveShortage(sh('n3', 'فلتر', minute: 3));
      });
      await pumpRtl(tester, const SupplierOrdersScreen());
      expect(find.text('جمال'), findsOneWidget);
      expect(find.text('بدون مورد'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('order-group-s1')));
      await pumpTransitions(tester);
      final textFinder = find.byKey(const ValueKey('order-text'));
      String shown() => tester.widget<SelectableText>(textFinder).data!;
      expect(shown(), contains('1. بن — 5 كيلو'));
      expect(shown(), contains('2. لبن — 12 لتر'));
      expect(shown(), isNot(contains('فلتر')));

      // شيل «لبن» من الرسالة: النص بيتحدّث.
      await tapScrolled(tester, find.byKey(const ValueKey('order-item-n2')));
      await tester.pump();
      expect(shown(), contains('1. بن — 5 كيلو'));
      expect(shown(), isNot(contains('لبن')));
      expect(tester.takeException(), isNull);
    });

    testWidgets('«تم الطلب» ← تأكيد ← الأصناف المختارة بس تتحول', (tester) async {
      await tester.runAsync(() async {
        await StorageService.saveSupplier(Supplier(id: 's1', name: 'جمال', itemType: 'لبن'));
        await StorageService.saveShortage(
            sh('n1', 'بن', q: 5, unit: 'كيلو', supplierId: 's1', supplierName: 'جمال', minute: 1));
        await StorageService.saveShortage(
            sh('n2', 'لبن', q: 12, unit: 'لتر', supplierId: 's1', supplierName: 'جمال', minute: 2));
      });
      await pumpRtl(tester, const SupplierOrderPreviewScreen(groupKey: 's1'));
      await tapScrolled(tester, find.byKey(const ValueKey('order-item-n2'))); // شيل «لبن»
      await tester.pump();

      await tapScrolled(tester, find.widgetWithText(FilledButton, 'تم الطلب'));
      await pumpTransitions(tester);
      expect(find.text('تأكيد «تم الطلب»'), findsOneWidget);
      // قبل التأكيد: مفيش تغيير.
      expect(StorageService.shortages().every((x) => x.status == ShortageItem.pending), isTrue);

      await tester.tap(find.text('أيوه، تم الطلب'));
      await settleStorage(tester);
      final byId = {for (final x in StorageService.shortages()) x.id: x};
      expect(byId['n1']!.status, ShortageItem.ordered);
      expect(byId['n2']!.status, ShortageItem.pending);
      expect(StorageService.suppliers().single.balanceDue, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('إلغاء التأكيد ما بيغيّرش حاجة', (tester) async {
      await tester.runAsync(() => StorageService.saveShortage(
          sh('n1', 'بن', q: 5, unit: 'كيلو', supplierId: 's1', supplierName: 'جمال')));
      await pumpRtl(tester, const SupplierOrderPreviewScreen(groupKey: 's1'));
      await tapScrolled(tester, find.widgetWithText(FilledButton, 'تم الطلب'));
      await pumpTransitions(tester);
      await tester.tap(find.text('لأ'));
      await pumpTransitions(tester);
      expect(StorageService.shortages().single.status, ShortageItem.pending);
      expect(tester.takeException(), isNull);
    });

    testWidgets('أسماء طويلة على شاشة ضيقة: مفيش overflow', (tester) async {
      final long = 'كابتشينو بنكهة الفانيليا والكراميل المملّح ' * 3;
      await tester.runAsync(() async {
        await StorageService.saveShortage(sh('n1', long,
            q: 1234567, unit: 'كرتونة كبيرة', note: 'ملاحظة طويلة جدًا ' * 6,
            supplierId: 's1', supplierName: 'مورد باسم طويل جدًا جدًا جدًا جدًا'));
        await StorageService.saveShortage(sh('n2', long));
      });
      await pumpRtl(tester, const SupplierOrdersScreen());
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('order-group-s1')));
      await pumpTransitions(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
