/// نماذج الحركات المالية والملاحظة.
library;

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../design/app_theme.dart';
import '../../design/format.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import '../../models/employee.dart';
import '../../services/storage_service.dart';

/// ما تحتاجه النماذج من الشاشة: رسالة سريعة وإعادة رسم بعد الحفظ.
typedef EmployeeSheetHooks = ({void Function(String) snack, VoidCallback saved});

Future<void> _amountSheet(
  BuildContext context,
  Employee e,
  EmployeeSheetHooks hooks, {
  required String title,
  required String label,
  required String historyLabel,
  required List<String> entries,
  required void Function(double, String) onAdd,
}) async {
  final amount = TextEditingController();
  final extra = TextEditingController();
  await showAppBottomSheet<void>(
    context: context,
    title: title,
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.x4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: amount,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: label, hintText: '500'),
          ),
          const SizedBox(height: AppSpace.x3),
          TextField(
            controller: extra,
            decoration: const InputDecoration(labelText: 'السبب / ملاحظة (اختياري)'),
          ),
          const SizedBox(height: AppSpace.x4),
          FilledButton(
            onPressed: () async {
              final v = double.tryParse(amount.text.trim()) ?? 0;
              if (v <= 0) {
                hooks.snack('من فضلك أدخل مبلغًا صحيحًا');
                return;
              }
              onAdd(v, extra.text.trim());
              await StorageService.saveEmployee(e);
              if (context.mounted) Navigator.pop(context);
              hooks.saved();
            },
            child: const Text('تسجيل'),
          ),
          if (entries.isNotEmpty) ...[
            const SizedBox(height: AppSpace.x6),
            Text(historyLabel, style: AppText.label),
            const SizedBox(height: AppSpace.x2),
            for (final line in entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(children: [
                  const Icon(Icons.circle, size: 6, color: AppColors.textDisabled),
                  const SizedBox(width: AppSpace.x2),
                  Expanded(child: Text(line, style: AppText.caption)),
                ]),
              ),
          ],
        ],
      ),
    ),
  );
}

Future<void> showAdvanceSheet(
        BuildContext context, Employee e, EmployeeSheetHooks hooks) =>
    _amountSheet(
        context,
        e,
        hooks,
      title: 'سلفة لـ ${e.name}',
      label: 'المبلغ (ج)',
      historyLabel: 'سجل السلف',
      entries: e.advances.map((a) => '${money(a.amount)} — ${friendlyDateTime(a.date)}').toList(),
      onAdd: (v, note) => e.advances
          .add(Advance(id: const Uuid().v4(), amount: v, date: DateTime.now(), note: note)),
    );

Future<void> showSalaryPaymentSheet(
        BuildContext context, Employee e, EmployeeSheetHooks hooks) =>
    _amountSheet(
        context,
        e,
        hooks,
      title: 'دفعة راتب لـ ${e.name}',
      label: 'المبلغ المدفوع (ج)',
      historyLabel: 'سجل الدفعات',
      entries: e.payments.map((p) => '${money(p.amount)} — ${friendlyDateTime(p.date)}').toList(),
      onAdd: (v, note) => e.payments
          .add(EmployeePayment(id: const Uuid().v4(), amount: v, date: DateTime.now(), note: note)),
    );

Future<void> showDeductionSheet(
        BuildContext context, Employee e, EmployeeSheetHooks hooks) =>
    _amountSheet(
        context,
        e,
        hooks,
      title: 'خصم على ${e.name}',
      label: 'قيمة الخصم (ج)',
      historyLabel: 'سجل الخصومات',
      entries: e.deductions
          .map((d) => '${money(d.amount)} — ${d.reason} (${friendlyDateTime(d.date)})')
          .toList(),
      onAdd: (v, reason) => e.deductions.add(EmployeeDeduction(
          id: const Uuid().v4(), amount: v, reason: reason, date: DateTime.now())),
    );

Future<void> showBonusSheet(
        BuildContext context, Employee e, EmployeeSheetHooks hooks) =>
    _amountSheet(
        context,
        e,
        hooks,
      title: 'مكافأة لـ ${e.name}',
      label: 'قيمة المكافأة (ج)',
      historyLabel: 'سجل المكافآت',
      entries: e.bonuses
          .map((b) => '${money(b.amount)} — ${b.reason} (${friendlyDateTime(b.date)})')
          .toList(),
      onAdd: (v, reason) => e.bonuses.add(EmployeeBonus(
          id: const Uuid().v4(), amount: v, reason: reason, date: DateTime.now())),
    );

Future<void> showTipSheet(
        BuildContext context, Employee e, EmployeeSheetHooks hooks) =>
    _amountSheet(
        context,
        e,
        hooks,
      title: 'إكرامية لـ ${e.name}',
      label: 'قيمة الإكرامية (ج)',
      historyLabel: 'سجل الإكراميات (منفصلة عن الأجر)',
      entries: e.tips
          .map((t) => '${money(t.amount)} — ${friendlyDateTime(t.date)}')
          .toList(),
      onAdd: (v, note) => e.tips
          .add(EmployeeTip(id: const Uuid().v4(), amount: v, date: DateTime.now(), note: note)),
    );

Future<void> showNoteSheet(
    BuildContext context, Employee e, EmployeeSheetHooks hooks) async {
  final t = TextEditingController();
  await showAppBottomSheet<void>(
    context: context,
    title: 'ملاحظة على ${e.name}',
    body: Padding(
      padding: const EdgeInsets.all(AppSpace.x4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'الملاحظة نص حر ولا تُخصم تلقائيًا من الراتب — الخصم إجراء مالي منفصل.',
            style: AppText.caption,
          ),
          const SizedBox(height: AppSpace.x3),
          TextField(
            controller: t,
            autofocus: true,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'الملاحظة'),
          ),
          const SizedBox(height: AppSpace.x4),
          FilledButton(
            onPressed: () async {
              if (t.text.trim().isEmpty) return;
              e.notes.add(EmployeeNote(
                  id: const Uuid().v4(), text: t.text.trim(), date: DateTime.now()));
              await StorageService.saveEmployee(e);
              if (context.mounted) Navigator.pop(context);
              hooks.saved();
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    ),
  );
}
