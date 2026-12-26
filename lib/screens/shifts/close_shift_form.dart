/// نموذج «إقفال الشيفت» + ورقة التسليم.
library;

import 'package:flutter/material.dart';
import '../../design/app_theme.dart';
import '../../design/format.dart';
import '../../design/tokens.dart';
import '../../models/shift.dart';
import '../../services/cafe_profile_service.dart';
import '../../services/closing_receipt.dart';
import '../../services/closing_service.dart';
import '../../services/shift_handover.dart';
import '../../services/storage_service.dart';
import '../closing_receipt_screen.dart';
import '../form_sheet.dart';

class CloseShiftForm extends StatefulWidget {
  final Shift shift;
  final ShiftTotals live;
  const CloseShiftForm({super.key, required this.shift, required this.live});
  @override
  State<CloseShiftForm> createState() => _CloseFormState();
}

class _CloseFormState extends State<CloseShiftForm> {
  final _counted = TextEditingController();
  final _note = TextEditingController();
  String? _error;
  bool _saving = false;
  ShiftHandover? _handover;
  Shift? _closed;

  @override
  void dispose() {
    _counted.dispose();
    _note.dispose();
    super.dispose();
  }

  /// القيمة المعدودة لو الخانة فيها رقم صالح، وإلا null (للعرض الحي بس).
  double? get _countedValue {
    final t = _counted.text.trim();
    if (t.isEmpty) return null;
    final v = parseMoney(t);
    return (v == null || v < 0) ? null : v;
  }

  Future<void> _save() async {
    if (_saving) return;
    double? counted;
    if (_counted.text.trim().isNotEmpty) {
      counted = parseMoney(_counted.text);
      if (counted == null || counted < 0) {
        setState(() => _error = 'الكاش المعدود أرقام فقط.');
        return;
      }
    }
    final expected = widget.shift.expectedCash(widget.live);
    if (ClosingService.varianceNeedsNote(counted: counted, expected: expected) &&
        _note.text.trim().isEmpty) {
      setState(() => _error = 'فيه فرق بين المعدود والمتوقع — اكتب سبب الفرق.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final s = StorageService.shifts().firstWhere((x) => x.id == widget.shift.id);
      ClosingService.closeShift(s,
          now: DateTime.now(),
          countedCash: counted,
          note: _note.text,
          employees: StorageService.employees(),
          suppliers: StorageService.suppliers(),
          customers: StorageService.customers());
      await StorageService.saveShift(s);
      final handover = ShiftHandover.of(s,
          totals: s.snapshot ?? widget.live,
          customers: StorageService.customers(),
          suppliers: StorageService.suppliers(),
          commitments: StorageService.commitments(),
          shortages: StorageService.shortages(),
          now: DateTime.now());
      if (!mounted) return;
      // بعد الحفظ الفعلي بس: الشيت نفسه بيتحوّل لورقة التسليم.
      setState(() {
        _closed = s;
        _handover = handover;
        _saving = false;
      });
    } on ClosingException catch (e) {
      setState(() {
        _error = e.message;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final closed = _closed;
    final handover = _handover;
    if (closed != null && handover != null) {
      return _HandoverSheet(shift: closed, handover: handover);
    }
    final expected = widget.shift.expectedCash(widget.live);
    final counted = _countedValue;
    final needsNote = ClosingService.varianceNeedsNote(counted: counted, expected: expected);
    final diff = counted == null ? null : counted - expected;
    return FormSheet(
      title: 'إقفال الشيفت',
      error: _error,
      saving: _saving,
      onSave: _save,
      saveLabel: 'اقفل الشيفت',
      children: [
        Text('الكاش المتوقع في الدرج: ${money(expected)}'),
        TextField(
            controller: _counted,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'الكاش المعدود فعليًا')),
        if (diff != null)
          Text(
            needsNote
                ? '${diff > 0 ? 'زيادة' : 'عجز'} ${money(diff.abs())} — اكتب السبب تحت'
                : 'مفيش فرق ✓',
            style: TextStyle(
                fontWeight: FontWeight.w700,
                color: needsNote ? AppColors.warning : AppColors.success),
          ),
        TextField(
            controller: _note,
            decoration: InputDecoration(
                labelText: needsNote ? 'سبب الفرق (إجباري)' : 'ملاحظة التسليم (اختياري)')),
        const Text('بعد الإقفال أرقام الشيفت بتتثبّت (لقطة). أي تعديل بعد كده بيظهر كتنبيه.',
            style: TextStyle(fontSize: 12)),
      ],
    );
  }
}

/// ورقة التسليم: بتظهر في نفس الشيت بعد ما القفل يتحفظ فعلًا. أرقام للعرض فقط.
class _HandoverSheet extends StatelessWidget {
  final Shift shift;
  final ShiftHandover handover;
  const _HandoverSheet({required this.shift, required this.handover});

  Widget _row(String label, String value, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: bold ? AppText.label : AppText.body.copyWith(fontSize: 14))),
          Text(value,
              style: (bold ? AppText.label : AppText.body.copyWith(fontSize: 14))
                  .copyWith(color: color, fontWeight: bold ? FontWeight.w700 : null)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final h = handover;
    final v = h.variance;
    final custodian = shift.custodianId;
    String? custodianName;
    if (custodian != null) {
      for (final e in StorageService.employees()) {
        if (e.id == custodian) custodianName = e.name;
      }
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(
          AppSpace.x4, AppSpace.x4, AppSpace.x4, MediaQuery.of(context).padding.bottom + AppSpace.x4),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('ورقة التسليم — ${shift.name}', style: Theme.of(context).textTheme.titleLarge),
          Text('اتقفل ${friendlyDateTime(shift.closedAt ?? DateTime.now())}', style: AppText.caption),
          const SizedBox(height: AppSpace.x3),
          Flexible(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('الدرج', style: AppText.caption),
                _row('كاش داخل', money(h.cashIn), color: AppColors.success),
                _row('كاش خارج', money(h.cashOut), color: AppColors.danger),
                _row('المتوقع في الدرج', money(h.expected), bold: true),
                if (h.counted != null) _row('المعدود فعليًا', money(h.counted!)),
                if (v != null)
                  _row(
                      h.balanced ? 'الفرق' : (v > 0 ? 'الفرق (زيادة)' : 'الفرق (عجز)'),
                      h.balanced ? 'مفيش فرق ✓' : money(v.abs()),
                      bold: true,
                      color: h.balanced ? AppColors.success : AppColors.warning),
                const Divider(),
                Text('الحسابات', style: AppText.caption),
                _row('لك برّه (عملاء)', money(h.receivables)),
                _row('عليك (موردين)', money(h.suppliersDue)),
                const Divider(),
                Text('اللي ورا الشيفت', style: AppText.caption),
                _row('التزامات النهارده', '${h.commitmentsToday}'),
                if (h.commitmentsOverdue > 0) _row('التزامات متأخرة', '${h.commitmentsOverdue}'),
                _row('نواقص', '${h.shortages}'),
                if (custodianName != null) ...[const Divider(), _row('مسؤول العهدة', custodianName)],
                if (shift.note.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.x2),
                  Text('ملاحظة: ${shift.note}'),
                ],
                const SizedBox(height: AppSpace.x2),
                Text('أرقام للعرض فقط — مش حركة مالية ومش داخلة في أي حساب.', style: AppText.caption),
              ]),
            ),
          ),
          const SizedBox(height: AppSpace.x3),
          OutlinedButton.icon(
            key: const ValueKey('open-closing-receipt'),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => ClosingReceiptScreen(
                receipt: ClosingReceipt.forShift(shift, handover,
                    businessName: CafeProfileService.displayName, custodianName: custodianName),
              ),
            )),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('إيصال القفل (نص / صورة)'),
          ),
          const SizedBox(height: AppSpace.x2),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('تم')),
        ]),
      ),
    );
  }
}
