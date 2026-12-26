/// تبويب بيانات العامل.
library;

import 'package:flutter/material.dart';
import '../../design/app_theme.dart';
import '../../design/format.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import '../../models/employee.dart';

// ── تبويب البيانات ──
List<Widget> employeeDataTab(Employee e,
        {required VoidCallback onEdit, required VoidCallback onArchive}) => [
      AppSectionHeader(title: 'بيانات العامل'),
      const SizedBox(height: AppSpace.x2),
      AppCard(
        padding: const EdgeInsets.all(AppSpace.x4),
        child: Column(children: [
          _infoRow('الاسم', e.name),
          _infoRow('الوظيفة', e.role.isEmpty ? '—' : e.role),
          _infoRow(e.isMonthly ? 'المرتب الشهري' : 'طريقة الأجر (${e.payTypeLabel})', money(e.isMonthly ? e.salaryMonthly : e.payRate)),
          _infoRow('تاريخ بداية العمل', arabicDate(e.startDate)),
          _infoRow('التليفون', e.phone.isEmpty ? '—' : e.phone),
          _infoRow('العنوان', e.address.isEmpty ? '—' : e.address),
          _infoRow('الرقم القومي', e.idNumber.isEmpty ? '—' : e.idNumber),
          _infoRow('أيام الحضور', '${e.attendance.length} يوم'),
          _infoRow('أيام الغياب المسجّلة', '${e.absences.length} يوم'),
          _infoRow('الحالة', e.archived ? 'مؤرشف' : 'نشط'),
        ]),
      ),
      const SizedBox(height: AppSpace.x4),
      FilledButton.icon(
        onPressed: onEdit,
        icon: const Icon(Icons.edit_outlined, size: AppIconSize.md),
        label: const Text('تعديل بيانات الملف'),
      ),
      const SizedBox(height: AppSpace.x2),
      OutlinedButton.icon(
        onPressed: onArchive,
        icon: Icon(e.archived ? Icons.unarchive_outlined : Icons.archive_outlined,
            size: AppIconSize.md),
        label: Text(e.archived ? 'إلغاء الأرشفة' : 'أرشفة العامل'),
      ),
    ];

Widget _infoRow(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 120, child: Text(label, style: AppText.caption)),
        Expanded(child: Text(value, style: AppText.body.copyWith(fontSize: 14))),
      ]),
    );
