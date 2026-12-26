/// شبكة أزرار إجراءات العامل.
library;

import 'package:flutter/material.dart';
import '../../design/app_theme.dart';
import '../../design/tokens.dart';
import '../../models/employee.dart';

class EmployeeActionGrid extends StatelessWidget {
  final Employee employee;
  final VoidCallback onAttendance;
  final VoidCallback onCheckout;
  final VoidCallback onAdvance;
  final VoidCallback onPayment;
  final VoidCallback onDeduction;
  final VoidCallback onBonus;
  final VoidCallback onNote;
  final VoidCallback onEdit;
  final VoidCallback onTip;
  final VoidCallback onAbsence;
  const EmployeeActionGrid({super.key, required this.employee, required this.onAttendance, required this.onCheckout, required this.onAdvance, required this.onPayment, required this.onDeduction, required this.onBonus, required this.onNote, required this.onEdit, required this.onTip, required this.onAbsence});

  Employee get e => employee;

  @override
  Widget build(BuildContext context) => Column(children: [
        Row(children: [
          _act(Icons.login, 'حضور', AppColors.success, e.isPresentToday ? null : onAttendance),
          _act(Icons.logout, 'انصراف', AppColors.info,
              (e.todayEntry?.checkOut != null) ? null : onCheckout),
          _act(Icons.account_balance_wallet_outlined, 'سلفة', AppColors.warning, onAdvance),
          _act(Icons.payments_outlined, 'دفعة', AppColors.success, onPayment),
        ]),
        const SizedBox(height: AppSpace.x3),
        Row(children: [
          _act(Icons.remove_circle_outline, 'خصم', AppColors.danger, onDeduction),
          _act(Icons.card_giftcard_outlined, 'مكافأة', AppColors.accentStrong, onBonus),
          _act(Icons.sticky_note_2_outlined, 'ملاحظة', AppColors.info, onNote),
          _act(Icons.edit_outlined, 'تعديل', AppColors.primary, onEdit),
        ]),
        const SizedBox(height: AppSpace.x3),
        Row(children: [
          _act(Icons.volunteer_activism_outlined, 'إكرامية', AppColors.success, onTip),
          _act(Icons.event_busy_outlined, 'غياب', AppColors.danger, onAbsence),
          const Expanded(child: SizedBox()),
          const Expanded(child: SizedBox()),
        ]),
      ]);

  Widget _act(IconData icon, String label, Color color, VoidCallback? onTap) {
    final enabled = onTap != null;
    final c = enabled ? color : AppColors.textDisabled;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(
          color: enabled ? c.withValues(alpha: 0.1) : AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.x3),
              child: Column(children: [
                Icon(icon, size: AppIconSize.md, color: c),
                const SizedBox(height: 4),
                Text(label,
                    style: AppText.caption.copyWith(fontSize: 10, color: c),
                    textAlign: TextAlign.center,
                    maxLines: 1),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
