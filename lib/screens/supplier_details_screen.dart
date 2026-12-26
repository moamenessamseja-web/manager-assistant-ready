import 'package:flutter/material.dart';
import '../models/audit_entry.dart';
import 'void_dialog.dart';
import '../models/supplier.dart';
import '../services/storage_service.dart';
import '../design/tokens.dart';
import '../design/semantic.dart';
import '../design/app_theme.dart';
import '../design/widgets.dart';
import '../design/format.dart';
import 'supplier_records.dart';
import 'statement_screen.dart';
import '../services/statement_service.dart';
import 'supplier_details/sheets.dart';
import 'supplier_details/widgets.dart';

/// تفاصيل المورد — Premium Supplier Detail Screen
/// إجراء يتفتح تلقائي أول ما الشاشة تظهر (من «الإجراء السريع»).
enum SupplierQuickAction { pay, purchase }

class SupplierDetailsScreen extends StatefulWidget {
  final Supplier supplier;
  final SupplierQuickAction? initialAction;
  const SupplierDetailsScreen(
      {super.key, required this.supplier, this.initialAction});

  @override
  State<SupplierDetailsScreen> createState() => _SupplierDetailsScreenState();
}

class _SupplierDetailsScreenState extends State<SupplierDetailsScreen> {
  late Supplier s;

  /// إلغاء حركة بسبب مسجّل — الأصل بيتحفظ في سجل التصحيحات (مش حذف صامت).
  Future<void> _voidSupplierRecord(String type, String label, double? amount, String recordId,
      Map<String, dynamic> original, VoidCallback remove) async {
    final sum = '$label${amount == null ? '' : ' ${amount.toStringAsFixed(0)} ج'}';
    await voidWithAudit(
      context,
      title: 'إلغاء $label',
      summary: sum,
      entry: (id, reason, at) => AuditEntry(
        id: id,
        at: at,
        action: 'void',
        ownerType: 'supplier',
        ownerId: s.id,
        ownerName: s.name,
        recordType: type,
        recordId: recordId,
        summary: sum,
        amount: amount,
        reason: reason,
        original: original,
      ),
      apply: () async {
        remove();
        await StorageService.saveSupplier(s);
        if (mounted) setState(() {});
      },
    );
  }

  void _refresh() => setState(() {});

  @override
  void initState() {
    super.initState();
    s = widget.supplier;
    final action = widget.initialAction;
    if (action != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (action == SupplierQuickAction.purchase) {
          _addPurchase();
        } else if (s.balanceDue > 0) {
          showSupplierQuickPaymentSheet(context, s, _refresh);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('المورد ده مفيش عليه مستحقات للسداد.')),
          );
        }
      });
    }
  }

  /// فتح تقرير تفصيلي حقيقي لأحد أرقام المورد (To Accio §2).
  Future<void> _openReport(SupplierReportKind kind) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => SupplierReportScreen(supplier: s, kind: kind)),
    );
    // التقرير ممكن يكون عدّل/ألغى حركات في التخزين: نقرأ النسخة الحالية عشان
    // أي حفظ بعد كده ما يرجّعش بيانات قديمة.
    if (!mounted) return;
    for (final x in StorageService.suppliers()) {
      if (x.id == s.id) {
        setState(() => s = x);
        break;
      }
    }
  }

  void _openStatement() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StatementScreen(
          title: 'كشف حساب — ${s.name}',
          build: (from, to) => StatementService.forSupplier(s, from: from, to: to),
        ),
      ),
    );
  }

  /// تسجيل توريد بقيمة — مسار مستقل عن الدفعات.
  Future<void> _addPurchase() async {
    if (await showAddPurchaseSheet(context, s)) {
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(s.name)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.x4),
        children: [
          // ── Profile Header ─────────────────────────────────
          AppCard(
            elevated: true,
            padding: const EdgeInsets.all(AppSpace.x5),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AppColors.primaryTint,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                      ),
                      child: const Icon(
                        Icons.local_shipping,
                        size: 32,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: AppSpace.x4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.name, style: AppText.titleMedium),
                          if (s.itemType.isNotEmpty)
                            Text(s.itemType, style: AppText.bodyMuted),
                          if (s.phone.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.phone_outlined,
                                    size: 12, color: AppColors.textSecondary),
                                const SizedBox(width: 4),
                                Text(s.phone, style: AppText.caption),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (s.archived) ...[
                  const SizedBox(height: AppSpace.x3),
                  AppBadge(label: 'مؤرشف', kind: BadgeKind.neutral),
                ],
              ],
            ),
          ),

          const SizedBox(height: AppSpace.x3),

          // ── Financial Summary ────────────────────────────────
          AppCard(
            padding: const EdgeInsets.all(AppSpace.x4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'الموقف المالي',
                  style: AppText.titleMedium.copyWith(fontSize: 15),
                ),
                const SizedBox(height: AppSpace.x4),
                Row(
                  children: [
                    Expanded(
                      child: SupplierFinanceTile(
                        label: 'إجمالي البضاعة',
                        value: money(s.goodsTotal),
                        icon: Icons.inventory_2_outlined,
                        color: AppColors.info,
                        onTap: () => _openReport(SupplierReportKind.purchases),
                      ),
                    ),
                    const SizedBox(width: AppSpace.x3),
                    Expanded(
                      child: SupplierFinanceTile(
                        label: 'إجمالي المدفوع',
                        value: money(s.totalPaid),
                        icon: Icons.payments_outlined,
                        color: AppColors.success,
                        onTap: () => _openReport(SupplierReportKind.payments),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.x3),
                // الصافي: أهم رقم في الشاشة — عنوان + قيمة + وصف بالكلمات (مش باللون بس)
                AppNetCard(
                  title: 'الرصيد المتبقي للمورد',
                  value: money(s.balanceDue.abs()),
                  description: s.balanceDue > 0.005
                      ? 'ده اللي علينا نسدده للمورد'
                      : (s.balanceDue < -0.005
                          ? 'دفعنا زيادة — رصيد لنا عند المورد'
                          : 'الحساب مسدّد — مفيش مستحقات'),
                  icon: AppSemantic.ofBalance(s.balanceDue,
                          positive: AppMeaning.weOwe, negative: AppMeaning.owedToUs)
                      .icon,
                  color: AppSemantic.ofBalance(s.balanceDue,
                          positive: AppMeaning.weOwe, negative: AppMeaning.owedToUs)
                      .color,
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpace.x3),

          // ── Quick Actions ────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: SupplierActionButton(
                  icon: Icons.local_shipping_outlined,
                  label: 'توريد متوقع',
                  color: AppColors.info,
                  onTap: () => showSupplierDeliverySheet(context, s, _refresh),
                ),
              ),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: SupplierActionButton(
                  icon: Icons.payments_outlined,
                  label: 'تسجيل دفعة',
                  color: AppColors.success,
                  onTap: s.balanceDue > 0 ? () => showSupplierQuickPaymentSheet(context, s, _refresh) : null,
                ),
              ),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: SupplierActionButton(
                  icon: Icons.edit_outlined,
                  label: 'تعديل',
                  color: AppColors.primary,
                  onTap: () => showSupplierEditSheet(context, s, _refresh),
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSpace.x3),

          // ── مسار التوريد بقيمة (منفصل عن الدفعات) + تقرير المستحقات ──
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _addPurchase,
                  icon: const Icon(Icons.inventory_2_outlined,
                      size: AppIconSize.md),
                  label: const Text('تسجيل توريد بقيمة'),
                ),
              ),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openReport(SupplierReportKind.balance),
                  icon: const Icon(Icons.account_balance_wallet_outlined,
                      size: AppIconSize.md),
                  label: const Text('تقرير الحسابات'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x2),
          OutlinedButton.icon(
            onPressed: _openStatement,
            icon: const Icon(Icons.description_outlined, size: AppIconSize.md),
            label: const Text('كشف حساب للمشاركة (واتساب)'),
          ),

          const SizedBox(height: AppSpace.x4),

          // ── Deliveries ───────────────────────────────────────
          AppSectionHeader(
            title: 'التوريدات',
            trailing: Text(
              '${s.deliveries.length} توريد',
              style: AppText.caption,
            ),
          ),
          const SizedBox(height: AppSpace.x2),
          if (s.deliveries.isEmpty)
            AppCard(
              padding: const EdgeInsets.all(AppSpace.x6),
              child: Column(
                children: [
                  const Icon(Icons.local_shipping_outlined,
                      size: 32, color: AppColors.textDisabled),
                  const SizedBox(height: AppSpace.x2),
                  Text('لا توجد توريدات', style: AppText.bodyMuted),
                ],
              ),
            )
          else
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.x2),
              child: Column(
                children: [
                  for (var i = 0; i < s.deliveries.length; i++)
                    SupplierDeliveryRow(
                      delivery: s.deliveries[i],
                      onMarkReceived: () async {
                        s.deliveries[i].received = true;
                        s.deliveries[i].receivedDate = DateTime.now();
                        await StorageService.saveSupplier(s);
                        setState(() {});
                      },
                      onDelete: () => _voidSupplierRecord('delivery', 'توريد ${s.deliveries[i].item}', null,
                          s.deliveries[i].id, s.deliveries[i].toJson(), () => s.deliveries.removeAt(i)),
                      isLast: i == s.deliveries.length - 1,
                    ),
                ],
              ),
            ),

          const SizedBox(height: AppSpace.x4),

          // ── Payments ─────────────────────────────────────────
          AppSectionHeader(
            title: 'سجل الدفعات',
            trailing: Text(
              '${s.payments.length} دفعة',
              style: AppText.caption,
            ),
          ),
          const SizedBox(height: AppSpace.x2),
          if (s.payments.isEmpty)
            AppCard(
              padding: const EdgeInsets.all(AppSpace.x6),
              child: Column(
                children: [
                  const Icon(Icons.payments_outlined,
                      size: 32, color: AppColors.textDisabled),
                  const SizedBox(height: AppSpace.x2),
                  Text('لا توجد دفعات', style: AppText.bodyMuted),
                ],
              ),
            )
          else
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.x2),
              child: Column(
                children: [
                  for (var i = 0; i < s.payments.length; i++)
                    SupplierPaymentRow(
                      payment: s.payments[i],
                      onDelete: () => _voidSupplierRecord('payment', 'دفعة للمورد', s.payments[i].amount,
                          s.payments[i].id, s.payments[i].toJson(), () => s.payments.removeAt(i)),
                      isLast: i == s.payments.length - 1,
                    ),
                ],
              ),
            ),

          const SizedBox(height: AppSpace.x16),
        ],
      ),
    );
  }

}

