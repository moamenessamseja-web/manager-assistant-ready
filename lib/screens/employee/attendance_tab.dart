/// تبويب الحضور والغياب.
library;

import 'package:flutter/material.dart';
import '../../design/app_theme.dart';
import '../../design/format.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import '../../models/employee.dart';
import 'attendance_rows.dart';
import 'void_record.dart';

// ── تبويب الحضور ──
List<Widget> employeeAttendanceTab(Employee e, EmployeeVoidRecord voidRecord) {
  final rows = attendanceRows(e);
  if (rows.isEmpty) {
    return [
      const AppEmptyState(
        icon: Icons.event_available_outlined,
        title: 'لا يوجد سجل حضور',
        subtitle: 'سجّل الحضور من الأزرار فوق.',
      ),
    ];
  }
  return [
    AppSectionHeader(title: 'سجل الحضور والغياب', trailing: Text('${rows.length} يوم', style: AppText.caption)),
    const SizedBox(height: AppSpace.x2),
    AppCard(
      padding: EdgeInsets.zero,
      child: Column(children: [
        for (final r in rows) _attendanceRow(e, r, voidRecord),
      ]),
    ),
  ];
}

Widget _attendanceRow(Employee e, AttendanceRow r, EmployeeVoidRecord voidRecord) {
  final parsed = DateTime.tryParse(r.day);
  final timeLabel = r.absent
      ? 'غياب مسجّل${r.note.isEmpty ? '' : ' · ${r.note}'}'
      : (r.checkIn == null && r.checkOut == null)
          ? 'الوقت غير متوفر'
          : 'دخول ${r.checkIn != null ? clockTime(r.checkIn!) : '—'}'
              '${r.checkOut != null ? ' · خروج ${clockTime(r.checkOut!)}' : ''}';
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: AppSpace.x4, vertical: AppSpace.x3),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: AppColors.border, width: 0.5)),
    ),
    child: Row(children: [
      Icon(r.absent ? Icons.event_busy_outlined : Icons.check_circle_outline,
          size: AppIconSize.md, color: r.absent ? AppColors.danger : AppColors.success),
      const SizedBox(width: AppSpace.x3),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(parsed != null ? relativeDay(parsed) : r.day,
              style: AppText.body.copyWith(fontSize: 14)),
          Text(timeLabel,
              style: AppText.caption.copyWith(
                  color: (r.hasTime || r.absent) ? AppColors.textSecondary : AppColors.textDisabled)),
        ]),
      ),
      IconButton(
        icon: const Icon(Icons.delete_outline, size: 18),
        color: AppColors.danger,
        visualDensity: VisualDensity.compact,
        onPressed: () => r.absent
            ? voidRecord(
                'absence',
                'سجل غياب',
                null,
                r.day,
                e.absenceOn(r.day)?.toJson() ?? {'day': r.day},
                r.day,
                () => e.absences.removeWhere((a) => a.day == r.day),
              )
            : voidRecord(
          'attendance',
          'سجل حضور',
          null,
          r.day,
          {'day': r.day, 'log': e.attendanceLog.where((a) => a.day == r.day).map((a) => a.toJson()).toList()},
          r.day,
          () {
            e.attendance.remove(r.day);
            e.attendanceLog.removeWhere((a) => a.day == r.day);
          },
        ),
      ),
    ]),
  );
}
