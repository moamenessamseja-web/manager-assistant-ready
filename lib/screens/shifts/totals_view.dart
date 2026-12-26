/// ملخص حركة الكاش والأرصدة لشيفت أو يوم.
library;

import 'package:flutter/material.dart';
import '../../design/app_theme.dart';
import '../../design/format.dart';
import '../../design/tokens.dart';
import '../../models/shift.dart';

/// عرض أرقام فترة: حركة الكاش (داخل/خارج) منفصلة عن الأرصدة (مش كاش).
class TotalsView extends StatelessWidget {
  final ShiftTotals totals;
  final Shift? shift;
  const TotalsView({super.key, required this.totals, this.shift});

  Widget _line(String label, double v, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(label, style: bold ? AppText.label : AppText.body.copyWith(fontSize: 14))),
          Text(money(v),
              style: (bold ? AppText.label : AppText.body.copyWith(fontSize: 14))
                  .copyWith(color: color, fontWeight: bold ? FontWeight.w700 : null)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final t = totals;
    final s = shift;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('كاش داخل', style: AppText.caption),
      _line('مبيعات كاش', t.cashSales),
      _line('دخل نقدي آخر', t.otherIncome),
      _line('تحصيل ديون عملاء قدامى', t.collections),
      _line('إجمالي الداخل', t.cashIn, bold: true, color: AppColors.success),
      const SizedBox(height: AppSpace.x2),
      Text('كاش خارج', style: AppText.caption),
      _line('سداد موردين', t.supplierPayments),
      _line('سلف عاملين', t.advances),
      _line('مرتبات مدفوعة', t.salaries),
      _line('مصروفات تشغيل', t.expenses),
      _line('إجمالي الخارج', t.cashOut, bold: true, color: AppColors.danger),
      const Divider(),
      _line('صافي حركة الكاش المسجّلة', t.netCashMovement, bold: true),
      if (s != null) ...[
        _line('كاش افتتاحي', s.openingCash),
        _line('المتوقع في الدرج', s.expectedCash(t), bold: true),
        if (s.countedCash != null) _line('المعدود فعليًا', s.countedCash!),
        if (s.variance(t) != null)
          _line('الفرق (المعدود − المتوقع)', s.variance(t)!,
              bold: true, color: s.variance(t)!.abs() < 0.005 ? AppColors.success : AppColors.warning),
      ],
      const Divider(),
      Text('أرصدة (مش كاش)', style: AppText.caption),
      _line('بيع آجل للعملاء (زوّد الحسابات)', t.creditSales),
      _line('توريد بالأجل (زوّد المستحق للموردين)', t.supplierPurchases),
    ]);
  }
}
