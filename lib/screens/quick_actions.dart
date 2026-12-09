import 'package:flutter/material.dart';
import '../design/app_theme.dart';
import '../design/format.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../services/storage_service.dart';
import 'customer_details_screen.dart';
import 'employee_details_screen.dart';
import 'receivables_screen.dart';
import 'shifts_screen.dart';
import 'staff_screen.dart';
import 'supplier_details_screen.dart';
import 'suppliers_screen.dart';

/// «الإجراء السريع»: 11 إجراء بترتيب المالك. **مفيش منطق مالي جديد هنا**: كل
/// إجراء بيفتح نموذج الإدخال اليدوي الموجود فعلًا (شاشة الشيفت / العميل /
/// المورد / الموظف)، والحفظ بيتم هناك بنفس قواعده.
enum QuickAction {
  cashSale,
  creditSale,
  paySupplier,
  employeeAdvance,
  salaryPaid,
  expense,
  supplierCreditPurchase,
  collectFromCustomer,
  advanceRepayment,
  otherIncome,
  otherPayments,
}

class QuickActionInfo {
  final QuickAction action;
  final String label;
  final IconData icon;
  const QuickActionInfo(this.action, this.label, this.icon);
}

const List<QuickActionInfo> kQuickActions = [
  QuickActionInfo(QuickAction.cashSale, 'بيع نقدي', Icons.point_of_sale),
  QuickActionInfo(QuickAction.creditSale, 'بيع آجل', Icons.receipt_long_outlined),
  QuickActionInfo(QuickAction.paySupplier, 'سداد لمورد', Icons.local_shipping_outlined),
  QuickActionInfo(QuickAction.employeeAdvance, 'سلفة لعامل', Icons.request_quote_outlined),
  QuickActionInfo(QuickAction.salaryPaid, 'راتب مدفوع', Icons.badge_outlined),
  QuickActionInfo(QuickAction.expense, 'مصروف', Icons.shopping_bag_outlined),
  QuickActionInfo(QuickAction.supplierCreditPurchase, 'توريد من مورد بالآجل',
      Icons.inventory_2_outlined),
  QuickActionInfo(QuickAction.collectFromCustomer, 'تحصيل من عميل', Icons.savings_outlined),
  QuickActionInfo(QuickAction.advanceRepayment, 'رد سلفة', Icons.undo),
  QuickActionInfo(QuickAction.otherIncome, 'إيراد نقدي آخر', Icons.add_card_outlined),
  QuickActionInfo(QuickAction.otherPayments, 'مدفوعات أخرى', Icons.payments_outlined),
];

/// الكارت اللي في «اليوم»: بيفتح شبكة الإجراءات.
class QuickActionCard extends StatelessWidget {
  const QuickActionCard({super.key});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => showQuickActionsSheet(context),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: AppCard(
        elevated: true,
        padding: const EdgeInsets.all(AppSpace.x3),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: const Icon(Icons.bolt, size: AppIconSize.md, color: AppColors.primary),
            ),
            const SizedBox(width: AppSpace.x3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'إجراء سريع',
                    style: AppText.titleMedium
                        .copyWith(fontSize: 16, fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text('${kQuickActions.length} إجراء',
                      style: AppText.caption, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// يفتح الشبكة، وبعد الاختيار ينفّذ الإجراء على نفس [context] (شاشة اليوم).
Future<void> showQuickActionsSheet(BuildContext context) async {
  final picked = await showAppBottomSheet<QuickAction>(
    context: context,
    title: 'إجراء سريع',
    body: const _QuickActionGrid(),
  );
  if (picked == null || !context.mounted) return;
  await runQuickAction(context, picked);
}

class _QuickActionGrid extends StatelessWidget {
  const _QuickActionGrid();

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < kQuickActions.length; i += 2) {
      final first = kQuickActions[i];
      final second = i + 1 < kQuickActions.length ? kQuickActions[i + 1] : null;
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.x2),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _QuickTile(info: first)),
              const SizedBox(width: AppSpace.x2),
              Expanded(
                  child: second == null
                      ? const SizedBox.shrink()
                      : _QuickTile(info: second)),
            ],
          ),
        ),
      ));
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
          AppSpace.x4, 0, AppSpace.x4, AppSpace.x4),
      child: Column(children: rows),
    );
  }
}

class _QuickTile extends StatelessWidget {
  final QuickActionInfo info;
  const _QuickTile({required this.info});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: ValueKey('quick-${info.action.name}'),
      onTap: () => Navigator.pop(context, info.action),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.x3, vertical: AppSpace.x3),
        decoration: BoxDecoration(
          color: AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          children: [
            Icon(info.icon, size: AppIconSize.md, color: AppColors.primary),
            const SizedBox(width: AppSpace.x2),
            Expanded(
              child: Text(
                info.label,
                style: AppText.titleMedium
                    .copyWith(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── التنفيذ (توجيه للموجود بس) ─────────────────────────

Future<void> runQuickAction(BuildContext context, QuickAction action) async {
  switch (action) {
    case QuickAction.cashSale:
      return _shiftEntry(context, ShiftQuickEntry.cashSales);
    case QuickAction.otherIncome:
      return _shiftEntry(context, ShiftQuickEntry.income);
    case QuickAction.expense:
      return _shiftEntry(context, ShiftQuickEntry.expense);
    case QuickAction.creditSale:
      return _withCustomer(context, 'بيع آجل لمين؟',
          (id) => showCustomerSaleSheet(context, id));
    case QuickAction.collectFromCustomer:
      return _withCustomer(context, 'تحصيل من مين؟',
          (id) => showCustomerPaymentSheet(context, id));
    case QuickAction.paySupplier:
      return _withSupplier(context, 'سداد لأنهي مورد؟', SupplierQuickAction.pay);
    case QuickAction.supplierCreditPurchase:
      return _withSupplier(
          context, 'توريد بالآجل من أنهي مورد؟', SupplierQuickAction.purchase);
    case QuickAction.employeeAdvance:
      return _withEmployee(
          context, 'سلفة لمين؟', EmployeeQuickAction.advance);
    case QuickAction.salaryPaid:
      return _withEmployee(
          context, 'راتب مدفوع لمين؟', EmployeeQuickAction.salaryPayment);
    case QuickAction.advanceRepayment:
      return _info(
        context,
        'رد السلفة',
        'رد السلفة لسه ملوش نموذج تسجيل. لازم نقرر معناه المالي الأول '
            '(فلوس بتدخل الدرج ولا خصم من المرتب) عشان ما نغيّرش حسابات قائمة.',
      );
    case QuickAction.otherPayments:
      return _info(
        context,
        'مدفوعات أخرى',
        'المدفوعات الأخرى لسه ملهاش نموذج مستقل. الموجود دلوقتي «مصروف». '
            'لازم نقرر هي نفس المصروف ولا نوع تاني قبل ما نضيفها.',
      );
  }
}

Future<void> _info(BuildContext context, String title, String message) =>
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('تمام')),
        ],
      ),
    );

Future<void> _offerScreen(BuildContext context,
    {required String title,
    required String message,
    required String openLabel,
    required Widget Function() screen}) async {
  final open = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('لاحقًا')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true), child: Text(openLabel)),
      ],
    ),
  );
  if (open != true || !context.mounted) return;
  await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen()));
}

Future<void> _shiftEntry(BuildContext context, ShiftQuickEntry kind) async {
  if (openShiftEntryForm(context, kind)) return;
  await _offerScreen(
    context,
    title: 'مفيش شيفت مفتوح',
    message: 'البيع النقدي والدخل والمصروف النقدي بيتسجلوا على شيفت مفتوح. '
        'افتح شيفت الأول وبعدين سجّل.',
    openLabel: 'افتح شاشة الشيفت',
    screen: () => const ShiftsScreen(),
  );
}

class _PickItem<T> {
  final String title;
  final String? subtitle;
  final T value;
  const _PickItem(this.title, this.subtitle, this.value);
}

Future<T?> _pick<T>(
    BuildContext context, String title, List<_PickItem<T>> items) {
  return showAppBottomSheet<T>(
    context: context,
    title: title,
    // Material شفاف فوق الـListTile: خلفية الـbottom sheet ملوّنة وبتخفي الـsplash.
    body: Material(
      type: MaterialType.transparency,
      child: Builder(
        builder: (ctx) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: AppSpace.x4),
          children: [
            for (final i in items)
              ListTile(
                title: Text(i.title),
                subtitle: i.subtitle == null ? null : Text(i.subtitle!),
                onTap: () => Navigator.pop(ctx, i.value),
              ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _withCustomer(BuildContext context, String title,
    Future<void> Function(String customerId) open) async {
  final customers =
      StorageService.customers().where((c) => !c.archived).toList();
  if (customers.isEmpty) {
    return _offerScreen(context,
        title: 'مفيش عملاء لسه',
        message: 'ضيف العميل من شاشة «الحسابات» الأول.',
        openLabel: 'افتح الحسابات',
        screen: () => const ReceivablesScreen());
  }
  final id = await _pick<String>(context, title, [
    for (final c in customers)
      _PickItem(
          c.name, c.balanceDue > 0.005 ? 'عليه ${money(c.balanceDue)}' : null, c.id),
  ]);
  if (id == null || !context.mounted) return;
  await open(id);
}

Future<void> _withSupplier(BuildContext context, String title,
    SupplierQuickAction action) async {
  final suppliers =
      StorageService.suppliers().where((s) => !s.archived).toList();
  if (suppliers.isEmpty) {
    return _offerScreen(context,
        title: 'مفيش موردين لسه',
        message: 'ضيف المورد من شاشة «الموردين» الأول.',
        openLabel: 'افتح الموردين',
        screen: () => const SuppliersScreen());
  }
  final picked = await _pick<String>(context, title, [
    for (final s in suppliers)
      _PickItem(s.name,
          s.balanceDue > 0.005 ? 'عليك ${money(s.balanceDue)}' : null, s.id),
  ]);
  if (picked == null || !context.mounted) return;
  final chosen = suppliers.firstWhere((s) => s.id == picked);
  await Navigator.push(
    context,
    MaterialPageRoute<void>(
        builder: (_) =>
            SupplierDetailsScreen(supplier: chosen, initialAction: action)),
  );
}

Future<void> _withEmployee(BuildContext context, String title,
    EmployeeQuickAction action) async {
  final employees =
      StorageService.employees().where((e) => !e.archived).toList();
  if (employees.isEmpty) {
    return _offerScreen(context,
        title: 'مفيش موظفين لسه',
        message: 'ضيف الموظف من شاشة «الموظفين» الأول.',
        openLabel: 'افتح الموظفين',
        screen: () => const StaffScreen());
  }
  final picked = await _pick<String>(
      context, title, [for (final e in employees) _PickItem(e.name, null, e.id)]);
  if (picked == null || !context.mounted) return;
  final chosen = employees.firstWhere((e) => e.id == picked);
  await Navigator.push(
    context,
    MaterialPageRoute<void>(
        builder: (_) =>
            EmployeeDetailsScreen(employee: chosen, initialAction: action)),
  );
}
