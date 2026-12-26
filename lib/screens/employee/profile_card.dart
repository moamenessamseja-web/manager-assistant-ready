/// كارت هوية العامل: الصورة، الحالة اليوم، والأرقام السريعة.
library;

import 'dart:io';
import 'package:flutter/material.dart';
import '../../design/app_theme.dart';
import '../../design/format.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import '../../models/employee.dart';

class EmployeeProfileCard extends StatelessWidget {
  final Employee employee;
  final VoidCallback onPickPhoto;
  final VoidCallback onRemovePhoto;
  final VoidCallback onCopyPhone;
  const EmployeeProfileCard({super.key, required this.employee, required this.onPickPhoto, required this.onRemovePhoto, required this.onCopyPhone});

  Employee get e => employee;

  @override
  Widget build(BuildContext context) {
    final today = e.todayEntry;
    final present = e.isPresentToday;
    return AppCard(
      elevated: true,
      padding: const EdgeInsets.all(AppSpace.x5),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _photoSlot(),
              const SizedBox(width: AppSpace.x4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.name, style: AppText.titleMedium),
                    const SizedBox(height: 2),
                    Text(e.role.isEmpty ? 'بدون وظيفة' : e.role, style: AppText.bodyMuted),
                    const SizedBox(height: AppSpace.x2),
                    Row(children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: present ? AppColors.success : AppColors.danger,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        present
                            ? 'حاضر اليوم${today?.checkIn != null ? ' · ${clockTime(today!.checkIn!)}' : ''}'
                            : 'غائب اليوم',
                        style: AppText.caption.copyWith(
                          color: present ? AppColors.success : AppColors.danger,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (today?.checkOut != null) ...[
                        const SizedBox(width: AppSpace.x2),
                        Text('· انصرف ${clockTime(today!.checkOut!)}',
                            style: AppText.caption.copyWith(color: AppColors.info)),
                      ],
                    ]),
                    if (e.phone.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.x2),
                      InkWell(
                        onTap: onCopyPhone,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.phone_outlined,
                              size: AppIconSize.sm, color: AppColors.primary),
                          const SizedBox(width: 4),
                          Text(e.phone, style: AppText.caption.copyWith(color: AppColors.primary)),
                          const SizedBox(width: 4),
                          const Icon(Icons.copy, size: 11, color: AppColors.textDisabled),
                        ]),
                      ),
                    ],
                  ],
                ),
              ),
              if (e.archived)
                const AppBadge(label: 'مؤرشف', kind: BadgeKind.neutral, compact: true),
            ],
          ),
          const SizedBox(height: AppSpace.x4),
          Row(children: [
            _stat(e.isMonthly ? 'المرتب' : e.payTypeLabel, money(e.isMonthly ? e.salaryMonthly : e.payRate, suffix: ''), AppColors.primary),
            _stat('حضور', '${e.attendance.length} يوم', AppColors.success),
            _stat('السلف', money(e.totalAdvances, suffix: ''), AppColors.warning),
          ]),
        ],
      ),
    );
  }

  Widget _photoSlot() {
    final has = e.photoPath.isNotEmpty && File(e.photoPath).existsSync();
    return InkWell(
      onTap: onPickPhoto,
      onLongPress: has ? onRemovePhoto : null,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: AppColors.primaryTint,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          image: has
              ? DecorationImage(image: FileImage(File(e.photoPath)), fit: BoxFit.cover)
              : null,
        ),
        child: has
            ? null
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    e.name.isNotEmpty ? Icons.person_outline : Icons.add_a_photo_outlined,
                    size: AppIconSize.md,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 2),
                  Text('لا توجد صورة',
                      style: AppText.caption.copyWith(fontSize: 9),
                      textAlign: TextAlign.center),
                ],
              ),
      ),
    );
  }

  Widget _stat(String label, String value, Color color) => Expanded(
        child: Column(children: [
          Text(value,
              style: AppText.titleMedium
                  .copyWith(fontSize: 16, fontWeight: FontWeight.w700, color: color)),
          Text(label, style: AppText.caption),
        ]),
      );
}
