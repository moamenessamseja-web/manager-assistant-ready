/// تبويب النشاط.
library;

import 'package:flutter/material.dart';
import '../../design/app_theme.dart';
import '../../design/format.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import '../../models/employee.dart';

// ── تبويب النشاط ──
List<Widget> employeeActivityTab(Employee e) {
  final events = e.timeline;
  if (events.isEmpty) {
    return [
      const AppEmptyState(
        icon: Icons.history,
        title: 'لا يوجد نشاط بعد',
        subtitle: 'أي حضور أو حركة مالية هتظهر هنا بالتاريخ والوقت.',
      ),
    ];
  }
  return [
    AppSectionHeader(title: 'النشاط الأخير', trailing: Text('${events.length} سجل', style: AppText.caption)),
    const SizedBox(height: AppSpace.x2),
    AppCard(
      padding: const EdgeInsets.all(AppSpace.x3),
      child: Column(
        children: [
          for (final ev in events) _timelineRow(ev),
        ],
      ),
    ),
  ];
}

Widget _timelineRow(EmployeeEvent ev) {
  final (IconData icon, Color color) = switch (ev.kind) {
    'advance' => (Icons.account_balance_wallet_outlined, AppColors.warning),
    'payment' => (Icons.payments_outlined, AppColors.success),
    'deduction' => (Icons.remove_circle_outline, AppColors.danger),
    'bonus' => (Icons.card_giftcard_outlined, AppColors.accentStrong),
    'note' => (Icons.sticky_note_2_outlined, AppColors.info),
    _ => (Icons.check_circle_outline, AppColors.success),
  };
  final detail = switch (ev.payload) {
    Advance a => a.note,
    EmployeePayment p => p.note,
    EmployeeDeduction d => d.reason,
    EmployeeBonus b => b.reason,
    EmployeeNote n => n.text,
    AttendanceEntry a => a.checkOut != null
        ? 'من ${a.checkIn != null ? clockTime(a.checkIn!) : '—'} إلى ${clockTime(a.checkOut!)}'
        : (a.checkIn != null ? 'دخول ${clockTime(a.checkIn!)}' : 'الوقت غير متوفر'),
    _ => '',
  };
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.x2),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Icon(icon, size: 15, color: color),
      ),
      const SizedBox(width: AppSpace.x3),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(
                ev.kind == 'attendance'
                    ? 'حضور'
                    : (ev.amount > 0 ? '${ev.label} — ${money(ev.amount)}' : ev.label),
                style: AppText.body.copyWith(fontSize: 14),
              ),
            ),
            Text(friendlyDateTime(ev.date), style: AppText.caption),
          ]),
          if (detail.isNotEmpty && detail != 'false')
            Text(detail, style: AppText.caption),
        ]),
      ),
    ]),
  );
}
