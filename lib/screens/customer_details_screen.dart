import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../design/app_theme.dart';
import '../design/format.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../models/audit_entry.dart';
import '../models/customer.dart';
import '../services/app_state.dart';
import '../services/storage_service.dart';
import 'receivables_screen.dart' show parseMoney;
import 'statement_screen.dart';
import '../services/statement_service.dart';
import 'void_dialog.dart';

/// حساب العميل: الرصيد + بيع آجل + دفعة + السجل. (عكس شاشة تفاصيل الموظف:
/// مفيش حضور ولا سلف.)
class CustomerDetailsScreen extends StatelessWidget {
  final String customerId;
  const CustomerDetailsScreen({super.key, required this.customerId});

  Customer? _find() {
    for (final c in StorageService.customers()) {
      if (c.id == customerId) return c;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final c = _find();
        if (c == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('العميل')),
            body: const AppEmptyState(
                icon: Icons.person_off_outlined,
                title: 'العميل ده مش موجود',
                subtitle: ''),
          );
        }
        final b = c.balanceDue;
        final color = c.owes
            ? AppColors.danger
            : (b < -0.005 ? AppColors.primary : AppColors.success);
        final rows = <_Row>[
          for (final s in c.sales) _Row(s.date, true, s.total, _saleText(s), s.id, s.toJson()),
          for (final p in c.payments)
            _Row(p.date, false, p.amount, p.note.isEmpty ? 'دفعة' : p.note, p.id, p.toJson()),
        ]..sort((a, b) => b.date.compareTo(a.date));

        return Scaffold(
          appBar: AppBar(
            title: Text(c.name),
            actions: [
              IconButton(
                tooltip: c.archived ? 'إلغاء الأرشفة' : 'أرشفة',
                icon: Icon(c.archived ? Icons.unarchive_outlined : Icons.archive_outlined),
                onPressed: () => _toggleArchive(context, c),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppSpace.x4),
            children: [
              AppNetCard(
                title: 'الرصيد المتبقي على العميل',
                value: money(b.abs()),
                description: c.owes
                    ? 'ده اللي على العميل لنا'
                    : (b < -0.005 ? 'العميل دفع زيادة — رصيد لصالحه' : 'الحساب مسدّد — مفيش رصيد'),
                icon: c.owes
                    ? Icons.arrow_circle_up_outlined
                    : (b < -0.005 ? Icons.arrow_circle_down_outlined : Icons.check_circle_outline),
                color: color,
                footnote:
                    'إجمالي المبيعات ${money(c.totalSales)} • المدفوع ${money(c.totalPaid)}${c.phone.isEmpty ? '' : ' • ${c.phone}'}',
              ),
              const SizedBox(height: AppSpace.x3),
              if (c.archived)
                const Padding(
                  padding: EdgeInsets.only(bottom: AppSpace.x2),
                  child: Text('العميل مؤرشف — فك الأرشفة لتسجيل عمليات جديدة.'),
                ),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: c.archived ? null : () => _sale(context, c),
                      icon: const Icon(Icons.shopping_bag_outlined),
                      label: const Text('بيع آجل'),
                    ),
                  ),
                  const SizedBox(width: AppSpace.x3),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: c.archived ? null : () => _payment(context, c),
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('تسجيل دفعة'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.x2),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StatementScreen(
                      title: 'كشف حساب — ${c.name}',
                      build: (from, to) {
                        final cur = _find() ?? c;
                        return StatementService.forCustomer(cur, from: from, to: to);
                      },
                    ),
                  ),
                ),
                icon: const Icon(Icons.description_outlined),
                label: const Text('كشف حساب للمشاركة (واتساب)'),
              ),
              const AppSectionHeader(title: 'السجل'),
              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(AppSpace.x4),
                  child: Text('مفيش حركات لسه.'),
                ),
              for (final r in rows)
                Card(
                  child: ListTile(
                    leading: Icon(
                      r.isSale ? Icons.add_shopping_cart : Icons.south_west,
                      color: r.isSale ? AppColors.danger : AppColors.success,
                    ),
                    title: Text(r.text),
                    subtitle: Text(arabicDate(r.date)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${r.isSale ? '+' : '−'} ${money(r.amount)}',
                          style: TextStyle(
                              color: r.isSale ? AppColors.danger : AppColors.success,
                              fontWeight: FontWeight.w700),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          color: AppColors.primary,
                          tooltip: 'تعديل المبلغ (بسبب)',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _editEntry(context, c, r),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          color: AppColors.danger,
                          tooltip: 'إلغاء الحركة (بسبب)',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _voidEntry(context, c, r),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// تعديل مبلغ بيع/دفعة بسبب مسجّل: الأصل والجديد بيتحفظوا في سجل التصحيحات،
  /// والرصيد بيتحسب بالمبلغ الجديد.
  Future<void> _editEntry(BuildContext context, Customer c, _Row r) async {
    final label = r.isSale ? (r.text.isEmpty ? 'مبيعات آجلة' : r.text) : 'دفعة';
    final sum = '$label ${money(r.amount)} — ${arabicDate(r.date)}';
    final field = r.isSale ? 'total' : 'amount';
    await editAmountWithAudit(
      context,
      title: r.isSale ? 'تعديل مبلغ بيع آجل' : 'تعديل مبلغ دفعة',
      summary: sum,
      current: r.amount,
      entry: (id, reason, at, n) => AuditEntry(
        id: id,
        at: at,
        action: 'edit',
        ownerType: 'customer',
        ownerId: c.id,
        ownerName: c.name,
        recordType: r.isSale ? 'sale' : 'payment',
        recordId: r.id,
        summary: '$label: ${money(r.amount)} ← ${money(n)}',
        amount: r.amount,
        reason: reason,
        original: r.original,
        correctedTo: {...r.original, field: n},
      ),
      apply: (n) async {
        final ok = await StorageService.mutateCustomer(c.id, (x) {
          if (r.isSale) {
            final i = x.sales.indexWhere((e) => e.id == r.id);
            if (i < 0) return false;
            final o = x.sales[i];
            x.sales[i] = CreditSale(
              id: o.id,
              item: o.item,
              quantity: o.quantity,
              unit: o.unit,
              total: n,
              date: o.date,
              note: o.note,
              opening: o.opening,
            );
            return true;
          }
          final i = x.payments.indexWhere((e) => e.id == r.id);
          if (i < 0) return false;
          final o = x.payments[i];
          x.payments[i] = CustomerPayment(
            id: o.id,
            amount: n,
            date: o.date,
            note: o.note,
            opening: o.opening,
          );
          return true;
        });
        if (!ok) throw StateError('الحركة مش موجودة');
      },
    );
  }

  /// إلغاء بيع/دفعة بسبب مسجّل: الأصل بيتحفظ في سجل التصحيحات والرصيد بيتحسب من
  /// الحركات الفعالة. تصحيح الغلطة = إلغاء الحركة وتسجيل الصح.
  Future<void> _voidEntry(BuildContext context, Customer c, _Row r) async {
    final label = r.isSale ? (r.text.isEmpty ? 'مبيعات آجلة' : r.text) : 'دفعة';
    final sum = '$label ${money(r.amount)} — ${arabicDate(r.date)}';
    await voidWithAudit(
      context,
      title: r.isSale ? 'إلغاء بيع آجل' : 'إلغاء دفعة',
      summary: sum,
      entry: (id, reason, at) => AuditEntry(
        id: id,
        at: at,
        action: 'void',
        ownerType: 'customer',
        ownerId: c.id,
        ownerName: c.name,
        recordType: r.isSale ? 'sale' : 'payment',
        recordId: r.id,
        summary: sum,
        amount: r.amount,
        reason: reason,
        original: r.original,
      ),
      apply: () async {
        final ok = await StorageService.mutateCustomer(c.id, (x) {
          final before = x.sales.length + x.payments.length;
          if (r.isSale) {
            x.sales.removeWhere((e) => e.id == r.id);
          } else {
            x.payments.removeWhere((e) => e.id == r.id);
          }
          return x.sales.length + x.payments.length != before;
        });
        if (!ok) throw StateError('الحركة مش موجودة');
      },
    );
  }

  static String _saleText(CreditSale s) {
    final q = s.quantity == null
        ? ''
        : ' ${s.quantity!.toStringAsFixed(s.quantity! % 1 == 0 ? 0 : 1)} ${s.unit}'.trimRight();
    return '${s.item}$q';
  }

  Future<void> _toggleArchive(BuildContext context, Customer c) async {
    // فلوسنا ما بتختفيش بالأرشفة: ممنوع نأرشف عميل لسه عليه رصيد.
    if (!c.archived && c.owes) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('لسه عليه فلوس — سدّد الحساب الأول قبل الأرشفة.'),
      ));
      return;
    }
    c.archived = !c.archived;
    await StorageService.saveCustomer(c);
  }

  Future<void> _sale(BuildContext context, Customer c) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _SaleForm(customerId: c.id),
      );

  Future<void> _payment(BuildContext context, Customer c) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _PaymentForm(customerId: c.id),
      );
}

class _Row {
  final DateTime date;
  final bool isSale;
  final double amount;
  final String text;
  final String id;
  final Map<String, dynamic> original;
  _Row(this.date, this.isSale, this.amount, this.text, this.id, this.original);
}

Customer? _customer(String id) {
  for (final c in StorageService.customers()) {
    if (c.id == id) return c;
  }
  return null;
}

class _SaleForm extends StatefulWidget {
  final String customerId;
  const _SaleForm({required this.customerId});
  @override
  State<_SaleForm> createState() => _SaleFormState();
}

class _SaleFormState extends State<_SaleForm> {
  final _item = TextEditingController();
  final _qty = TextEditingController();
  final _unit = TextEditingController();
  final _total = TextEditingController();
  final _note = TextEditingController();
  final String _id = const Uuid().v4(); // ثابت للنموذج: ضغطتين = بيع واحد
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_item, _qty, _unit, _total, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final item = _item.text.trim();
    final total = parseMoney(_total.text);
    if (item.isEmpty) {
      setState(() => _error = 'اكتب اسم الصنف.');
      return;
    }
    if (total == null || total <= 0) {
      setState(() => _error = 'اكتب قيمة البيع أرقام فقط وأكبر من صفر.');
      return;
    }
    double? qty;
    if (_qty.text.trim().isNotEmpty) {
      qty = parseMoney(_qty.text);
      if (qty == null || qty <= 0) {
        setState(() => _error = 'الكمية لازم تكون رقم أكبر من صفر.');
        return;
      }
    }
    final c = _customer(widget.customerId);
    if (c == null || c.archived) {
      setState(() => _error = 'العميل مش متاح للتسجيل.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    c.addSale(CreditSale(
      id: _id,
      item: item,
      quantity: qty,
      unit: _unit.text.trim(),
      total: total,
      date: DateTime.now(),
      note: _note.text.trim(),
    ));
    await StorageService.saveCustomer(c);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return _FormShell(
      title: 'بيع آجل',
      error: _error,
      saving: _saving,
      onSave: _save,
      children: [
        TextField(controller: _item, decoration: const InputDecoration(labelText: 'الصنف')),
        Row(children: [
          Expanded(
              child: TextField(
                  controller: _qty,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'الكمية (اختياري)'))),
          const SizedBox(width: 8),
          Expanded(
              child: TextField(
                  controller: _unit,
                  decoration: const InputDecoration(labelText: 'الوحدة'))),
        ]),
        TextField(
            controller: _total,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'إجمالي القيمة (جنيه)')),
        TextField(controller: _note, decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)')),
      ],
    );
  }
}

class _PaymentForm extends StatefulWidget {
  final String customerId;
  const _PaymentForm({required this.customerId});
  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final String _id = const Uuid().v4();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final amount = parseMoney(_amount.text);
    if (amount == null || amount <= 0) {
      setState(() => _error = 'اكتب المبلغ أرقام فقط وأكبر من صفر.');
      return;
    }
    final c = _customer(widget.customerId);
    if (c == null || c.archived) {
      setState(() => _error = 'العميل مش متاح للتسجيل.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    c.addPayment(CustomerPayment(
      id: _id,
      amount: amount,
      date: DateTime.now(),
      note: _note.text.trim(),
    ));
    await StorageService.saveCustomer(c);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = _customer(widget.customerId);
    return _FormShell(
      title: 'تسجيل دفعة',
      error: _error,
      saving: _saving,
      onSave: _save,
      children: [
        if (c != null && c.owes)
          Text('المتبقي عليه ${money(c.balanceDue)}', style: AppText.caption),
        TextField(
            controller: _amount,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'المبلغ المدفوع (جنيه)')),
        TextField(controller: _note, decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)')),
      ],
    );
  }
}

class _FormShell extends StatelessWidget {
  final String title;
  final String? error;
  final bool saving;
  final VoidCallback onSave;
  final List<Widget> children;
  const _FormShell({
    required this.title,
    required this.error,
    required this.saving,
    required this.onSave,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 8, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 8),
            ...children,
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(error!, style: const TextStyle(color: AppColors.danger)),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: saving ? null : onSave,
                child: Text(saving ? 'جاري الحفظ…' : 'حفظ'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// فتح نموذج «بيع آجل» الموجود لعميل معيّن (للإجراء السريع).
Future<void> showCustomerSaleSheet(BuildContext context, String customerId) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _SaleForm(customerId: customerId),
    );

/// فتح نموذج «تحصيل» الموجود لعميل معيّن (للإجراء السريع).
Future<void> showCustomerPaymentSheet(BuildContext context, String customerId) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _PaymentForm(customerId: customerId),
    );
