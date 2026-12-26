/// تبويب المالية.
library;

import 'package:flutter/material.dart';
import '../../design/app_theme.dart';
import '../../design/format.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import '../../models/employee.dart';
import 'void_record.dart';

// ── تبويب المالية ──
List<Widget> employeeMoneyTab(
    Employee e, EmployeeVoidRecord voidRecord, Future<void> Function(int) deleteNote) {
  final groups = <({String title, List<({String label, String sub, double amount, Color color, VoidCallback onDelete})> rows})>[
    (
      title: 'السلف (${money(e.totalAdvances)})',
      rows: [
        for (var i = 0; i < e.advances.length; i++)
          (
            label: 'سلفة',
            sub: '${friendlyDateTime(e.advances[i].date)}${e.advances[i].note.isEmpty ? '' : ' · ${e.advances[i].note}'}',
            amount: e.advances[i].amount,
            color: AppColors.warning,
            onDelete: () => voidRecord('advance', 'سلفة', e.advances[i].amount, e.advances[i].id,
                e.advances[i].toJson(), arabicDateTime(e.advances[i].date), () => e.advances.removeAt(i)),
          ),
      ]
    ),
    (
      title: 'المدفوعات (${money(e.totalPayments)})',
      rows: [
        for (var i = 0; i < e.payments.length; i++)
          (
            label: 'دفعة راتب',
            sub: '${friendlyDateTime(e.payments[i].date)}${e.payments[i].note.isEmpty ? '' : ' · ${e.payments[i].note}'}',
            amount: e.payments[i].amount,
            color: AppColors.success,
            onDelete: () => voidRecord('payment', 'دفعة راتب', e.payments[i].amount, e.payments[i].id,
                e.payments[i].toJson(), arabicDateTime(e.payments[i].date), () => e.payments.removeAt(i)),
          ),
      ]
    ),
    (
      title: 'الخصومات (${money(e.totalDeductions)})',
      rows: [
        for (var i = 0; i < e.deductions.length; i++)
          (
            label: e.deductions[i].reason.isEmpty ? 'خصم' : e.deductions[i].reason,
            sub: friendlyDateTime(e.deductions[i].date),
            amount: e.deductions[i].amount,
            color: AppColors.danger,
            onDelete: () => voidRecord('deduction', 'خصم', e.deductions[i].amount, e.deductions[i].id,
                e.deductions[i].toJson(), arabicDateTime(e.deductions[i].date), () => e.deductions.removeAt(i)),
          ),
      ]
    ),
    (
      title: 'المكافآت (${money(e.totalBonuses)})',
      rows: [
        for (var i = 0; i < e.bonuses.length; i++)
          (
            label: e.bonuses[i].reason.isEmpty ? 'مكافأة' : e.bonuses[i].reason,
            sub: friendlyDateTime(e.bonuses[i].date),
            amount: e.bonuses[i].amount,
            color: AppColors.accentStrong,
            onDelete: () => voidRecord('bonus', 'مكافأة', e.bonuses[i].amount, e.bonuses[i].id,
                e.bonuses[i].toJson(), arabicDateTime(e.bonuses[i].date), () => e.bonuses.removeAt(i)),
          ),
      ]
    ),
    (
      title: 'الملاحظات (${e.notes.length})',
      rows: [
        for (var i = 0; i < e.notes.length; i++)
          (
            label: e.notes[i].text,
            sub: friendlyDateTime(e.notes[i].date),
            amount: 0.0,
            color: AppColors.info,
            onDelete: () => deleteNote(i),
          ),
      ]
    ),
  ];

  return [
    for (final g in groups) ...[
      if (g.rows.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.x3),
          child: AppCard(
            padding: const EdgeInsets.all(AppSpace.x4),
            child: Row(children: [
              const Icon(Icons.inbox_outlined, size: AppIconSize.md, color: AppColors.textDisabled),
              const SizedBox(width: AppSpace.x3),
              Expanded(child: Text(g.title, style: AppText.bodyMuted)),
            ]),
          ),
        )
      else ...[
        AppSectionHeader(title: g.title),
        const SizedBox(height: AppSpace.x2),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final r in g.rows)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpace.x4, vertical: AppSpace.x3),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.border, width: 0.5)),
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.label, style: AppText.body.copyWith(fontSize: 14)),
                      Text(r.sub, style: AppText.caption),
                    ]),
                  ),
                  if (r.amount > 0)
                    Text(money(r.amount),
                        style: AppText.label.copyWith(fontWeight: FontWeight.w700, color: r.color)),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18),
                    color: AppColors.danger,
                    visualDensity: VisualDensity.compact,
                    tooltip: 'إلغاء الحركة (بسبب)',
                    onPressed: () => r.onDelete(),
                  ),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: AppSpace.x3),
      ],
    ],
  ];
}
