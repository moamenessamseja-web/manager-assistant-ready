import 'package:flutter_test/flutter_test.dart';
import 'package:manager_assistant/models/audit_entry.dart';
import 'package:manager_assistant/models/customer.dart';
import 'package:manager_assistant/models/supplier.dart';
import 'package:manager_assistant/services/statement_service.dart';

Supplier supplier() => Supplier(
      id: 's1',
      name: 'مورد البن',
      itemType: 'بن',
      purchases: [
        SupplierPurchase(id: 'p0', item: 'بن', quantity: 10, unit: 'كيلو', total: 1000, date: DateTime(2026, 9, 20)),
        SupplierPurchase(id: 'p1', item: 'بن', quantity: 5, unit: 'كيلو', total: 500, date: DateTime(2026, 10, 5)),
        SupplierPurchase(id: 'p2', item: 'لبن', total: 300, date: DateTime(2026, 10, 20)),
        SupplierPurchase(id: 'p3', item: 'بن', total: 999, date: DateTime(2026, 11, 3)),
      ],
      payments: [
        SupplierPayment(id: 'y0', amount: 400, date: DateTime(2026, 9, 25)),
        SupplierPayment(id: 'y1', amount: 200, date: DateTime(2026, 10, 10), method: 'كاش'),
      ],
    );

void main() {
  group('كشف حساب المورد', () {
    final st = StatementService.forSupplier(supplier(),
        from: DateTime(2026, 10, 1), to: DateTime(2026, 10, 31), now: DateTime(2026, 11, 5));

    test('رصيد سابق وإجماليات الفترة والرصيد المتبقي', () {
      expect(st.opening, 600); // 1000 - 400
      expect(st.totalCharges, 800);
      expect(st.totalPayments, 200);
      expect(st.closing, 1200);
      expect(st.rows.length, 3);
    });

    test('حركات بعد الفترة مش داخلة', () {
      expect(st.rows.any((r) => r.charge == 999), isFalse);
    });

    test('النص فيه كل البنود ووصف الرصيد بالكلمات', () {
      final t = StatementService.renderText(st, businessName: 'كافيه النيل');
      expect(t, contains('كافيه النيل'));
      expect(t, contains('كشف حساب مورد'));
      expect(t, contains('المورد: مورد البن'));
      expect(t, contains('الفترة: من 1/10/2026 إلى 31/10/2026'));
      expect(t, contains('تاريخ إصدار الكشف: 5/11/2026'));
      expect(t, contains('إجمالي التوريدات: 800 ج'));
      expect(t, contains('إجمالي المدفوعات: 200 ج'));
      expect(t, contains('الرصيد المتبقي (مستحق لك عندنا): 1,200 ج'));
    });

    test('الرصيد القديم المختصر يدخل في الرصيد السابق', () {
      final s = Supplier(id: 'x', name: 'م', itemType: '', totalOwed: 250);
      final r = StatementService.forSupplier(s, from: DateTime(2026, 10, 1), to: DateTime(2026, 10, 31));
      expect(r.opening, 250);
      expect(r.closing, 250);
    });
  });

  group('كشف حساب العميل', () {
    Customer cust() => Customer(id: 'c1', name: 'حموده', sales: [
          CreditSale(id: 'o', item: 'رصيد سابق', total: 300, date: DateTime(2026, 10, 15), opening: true),
          CreditSale(id: 's1', item: 'بن', quantity: 2, unit: 'كيلو', total: 200, date: DateTime(2026, 10, 10)),
        ], payments: [
          CustomerPayment(id: 'p1', amount: 100, date: DateTime(2026, 10, 12)),
        ]);

    test('الرصيد الافتتاحي في الرصيد السابق مهما كان تاريخه', () {
      final st = StatementService.forCustomer(cust(), from: DateTime(2026, 10, 1), to: DateTime(2026, 10, 31));
      expect(st.opening, 300);
      expect(st.totalCharges, 200);
      expect(st.totalPayments, 100);
      expect(st.closing, 400);
      expect(StatementService.closingLabel(st), 'الرصيد المتبقي (عليك)');
    });

    test('دفع زيادة = رصيد لصالحه ومسدّد = الحساب مسدّد', () {
      final over = Customer(id: 'c', name: 'ع', payments: [CustomerPayment(id: 'p', amount: 50, date: DateTime(2026, 10, 2))]);
      final a = StatementService.forCustomer(over, from: DateTime(2026, 10, 1), to: DateTime(2026, 10, 31));
      expect(a.closing, -50);
      expect(StatementService.closingLabel(a), 'رصيد لصالحك');
      final done = Customer(id: 'd', name: 'ع')
        ..addSale(CreditSale(id: 's', item: 'x', total: 50, date: DateTime(2026, 10, 2)))
        ..addPayment(CustomerPayment(id: 'p', amount: 50, date: DateTime(2026, 10, 3)));
      final b = StatementService.forCustomer(done, from: DateTime(2026, 10, 1), to: DateTime(2026, 10, 31));
      expect(b.isSettled, isTrue);
      expect(StatementService.closingLabel(b), 'الحساب مسدّد');
    });
  });

  test('فترات جاهزة', () {
    final now = DateTime(2026, 12, 4);
    expect(StatementService.thisMonth(now).from, DateTime(2026, 12, 1));
    expect(StatementService.lastMonth(now).from, DateTime(2026, 11, 1));
    expect(StatementService.lastMonth(now).to, DateTime(2026, 11, 30));
    expect(StatementService.last30Days(now).from, DateTime(2026, 11, 5));
  });

  test('AuditEntry: التعديل يحفظ الأصل والجديد ويرجع من JSON', () {
    final e = AuditEntry(
      id: 'a', at: DateTime(2026, 12, 1), action: 'edit', ownerType: 'supplier', ownerId: 's1',
      ownerName: 'م', recordType: 'payment', recordId: 'y1', summary: 'دفعة: 500 ← 50',
      amount: 500, reason: 'غلطة', original: {'id': 'y1', 'amount': 500},
      correctedTo: {'id': 'y1', 'amount': 50});
    final back = AuditEntry.fromJson(e.toJson());
    expect(back.isEdit, isTrue);
    expect(back.original['amount'], 500);
    expect(back.correctedTo!['amount'], 50);
    final old = AuditEntry.fromJson({...e.toJson()}..remove('correctedTo'));
    expect(old.correctedTo, isNull);
  });
}
