/// كارت «الموقف المالي».
library;

import 'package:flutter/material.dart';
import '../../design/app_theme.dart';
import '../../design/format.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import '../../models/employee.dart';

class EmployeeFinancialCard extends StatelessWidget {
  final Employee employee;
  const EmployeeFinancialCard({super.key, required this.employee});

  Employee get e => employee;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.x4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('الموقف المالي', style: AppText.titleMedium.copyWith(fontSize: 15)),
          const SizedBox(height: AppSpace.x3),
          Row(children: [
            _finTile('المستحق حسب الحضور', money(e.attendancePay), Icons.event_available_outlined,
                AppColors.info),
            const SizedBox(width: AppSpace.x3),
            _finTile('المدفوعات', money(e.totalPayments), Icons.payments_outlined,
                AppColors.success),
          ]),
          const SizedBox(height: AppSpace.x3),
          Row(children: [
            _finTile('الخصومات', money(e.totalDeductions), Icons.remove_circle_outline,
                AppColors.danger),
            const SizedBox(width: AppSpace.x3),
            _finTile('المكافآت', money(e.totalBonuses), Icons.card_giftcard_outlined,
                AppColors.accentStrong),
          ]),
          const SizedBox(height: AppSpace.x3),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpace.x3),
            decoration: BoxDecoration(
              color: e.netPayable > 0 ? AppColors.accentTint : AppColors.successTint,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(children: [
              Icon(e.netPayable > 0 ? Icons.savings_outlined : Icons.check_circle_outline,
                  color: e.netPayable > 0 ? AppColors.accentStrong : AppColors.success),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('الصافي المستحق (حضور + مكافآت − خصومات − سلف − مدفوعات)',
                      style: AppText.caption),
                  Text(money(e.netPayable),
                      style: AppText.titleMedium.copyWith(
                          fontWeight: FontWeight.w700,
                          color: e.netPayable > 0 ? AppColors.accentStrong : AppColors.success)),
                ]),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _finTile(String label, String value, IconData icon, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(AppSpace.x3),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: AppIconSize.md, color: color),
            const SizedBox(height: AppSpace.x1),
            Text(value,
                style: AppText.titleMedium
                    .copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: color)),
            Text(label, style: AppText.caption),
          ]),
        ),
      );
}
