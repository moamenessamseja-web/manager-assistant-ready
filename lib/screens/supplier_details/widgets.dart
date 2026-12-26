/// مكوّنات عرض شاشة المورد.
library;

import 'package:flutter/material.dart';
import '../../design/app_theme.dart';
import '../../design/format.dart';
import '../../design/tokens.dart';
import '../../models/supplier.dart';

/// Finance tile
class SupplierFinanceTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const SupplierFinanceTile({super.key, 
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.all(AppSpace.x3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: AppIconSize.md, color: color),
                  const Spacer(),
                  if (onTap != null)
                    const Icon(Icons.chevron_left,
                        size: AppIconSize.sm, color: AppColors.textDisabled),
                ],
              ),
              const SizedBox(height: AppSpace.x2),
              Text(value,
                  style: AppText.titleMedium.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: color,
                  )),
              Text(label, style: AppText.caption),
            ],
          ),
        ),
      ),
    );
  }
}

/// Action button
class SupplierActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const SupplierActionButton({
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final c = enabled ? color : AppColors.textDisabled;
    return Material(
      color: enabled ? c.withValues(alpha: 0.1) : AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.x2, vertical: AppSpace.x3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: enabled ? c.withValues(alpha: 0.3) : AppColors.border,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: AppIconSize.lg, color: c),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: c,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Delivery row
class SupplierDeliveryRow extends StatelessWidget {
  final Delivery delivery;
  final VoidCallback onMarkReceived;
  final VoidCallback onDelete;
  final bool isLast;

  const SupplierDeliveryRow({
    required this.delivery,
    required this.onMarkReceived,
    required this.onDelete,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    final dateStr = delivery.received
        ? 'استُلم: ${delivery.receivedDate == null ? '-' : friendlyDateTime(delivery.receivedDate!)}'
        : 'متوقع: ${friendlyDateTime(delivery.expectedDate)}';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x4,
        vertical: AppSpace.x3,
      ),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(
                bottom: BorderSide(color: AppColors.border, width: 0.5)),
      ),
      child: Row(
        children: [
          Icon(
            delivery.received ? Icons.check_circle : Icons.schedule,
            size: AppIconSize.md,
            color: delivery.received ? AppColors.success : AppColors.warning,
          ),
          const SizedBox(width: AppSpace.x3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(delivery.item, style: AppText.body.copyWith(fontSize: 14)),
                Text(dateStr, style: AppText.caption),
              ],
            ),
          ),
          if (!delivery.received)
            IconButton(
              icon: const Icon(Icons.check, size: 18),
              color: AppColors.success,
              onPressed: onMarkReceived,
              tooltip: 'تم الاستلام',
              visualDensity: VisualDensity.compact,
            ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 18),
            color: AppColors.danger,
            onPressed: () async {
              onDelete();
            },
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

/// Payment row
class SupplierPaymentRow extends StatelessWidget {
  final SupplierPayment payment;
  final VoidCallback onDelete;
  final bool isLast;

  const SupplierPaymentRow({
    required this.payment,
    required this.onDelete,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x4,
        vertical: AppSpace.x3,
      ),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(
                bottom: BorderSide(color: AppColors.border, width: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.payments_outlined,
              size: AppIconSize.md, color: AppColors.success),
          const SizedBox(width: AppSpace.x3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${payment.amount.toStringAsFixed(0)} ج',
                  style: AppText.body.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.success,
                  ),
                ),
                Text(friendlyDateTime(payment.date), style: AppText.caption),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 18),
            color: AppColors.danger,
            onPressed: () async {
              onDelete();
            },
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
