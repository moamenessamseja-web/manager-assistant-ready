import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../design/tokens.dart';
import '../models/audit_entry.dart';
import '../services/app_error_service.dart';
import '../design/format.dart';
import '../services/storage_service.dart';
import 'receivables_screen.dart' show parseMoney;

/// بيسأل عن سبب إلغاء حركة مالية (إجباري). الحركة مش بتتمسح من التاريخ:
/// بتتحفظ كاملة في «سجل التصحيحات» مع السبب والوقت.
Future<String?> askCorrectionReason(BuildContext context,
        {required String title,
        required String summary,
        String? note,
        String reasonLabel = 'سبب الإلغاء (مطلوب)',
        String confirmLabel = 'إلغاء الحركة'}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _ReasonDialog(
          title: title,
          summary: summary,
          note: note,
          reasonLabel: reasonLabel,
          confirmLabel: confirmLabel),
    );

/// الحوار هو اللي بيملك الـ controller وبيعمل له dispose في State.dispose —
/// يعني بعد ما الـ route يتشال فعلًا (مش بعد await مباشرة، لأن أنيميشن الإغلاق
/// كان لسه بيعيد بناء الحقل بـ controller متقفل).
class _ReasonDialog extends StatefulWidget {
  final String title;
  final String summary;
  final String? note;
  final String reasonLabel;
  final String confirmLabel;
  const _ReasonDialog(
      {required this.title,
      required this.summary,
      this.note,
      this.reasonLabel = 'سبب الإلغاء (مطلوب)',
      this.confirmLabel = 'إلغاء الحركة'});

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.summary),
            const SizedBox(height: 8),
            Text(
              widget.note ??
                  'الحركة مش هتتمسح من التاريخ: هتتحفظ في «سجل التصحيحات» مع السبب '
                      'والوقت، والأرصدة هتتحسب من غيرها.',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _ctrl,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: widget.reasonLabel),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('تراجع')),
        TextButton(
          onPressed: _ctrl.text.trim().length >= 2
              ? () => Navigator.pop(context, _ctrl.text.trim())
              : null,
          child: Text(widget.confirmLabel, style: const TextStyle(color: AppColors.danger)),
        ),
      ],
    );
  }
}

/// ينفّذ إلغاء حركة بتتبّع كامل: (١) يسأل عن السبب (٢) يسجّل التصحيح الأول
/// (٣) ينفّذ الإلغاء الفعلي. لو التنفيذ فشل بنشيل التصحيح (مفيش أثر وهمي) وبنعرض
/// رسالة صريحة. بترجّع true لو اتنفّذ فعلًا.
Future<bool> voidWithAudit(
  BuildContext context, {
  required String title,
  required String summary,
  required AuditEntry Function(String id, String reason, DateTime at) entry,
  required Future<void> Function() apply,
  String? note,
  String reasonLabel = 'سبب الإلغاء (مطلوب)',
  String confirmLabel = 'إلغاء الحركة',
  String failMessage = 'تعذّر إلغاء الحركة. مفيش حاجة اتغيّرت.',
}) async {
  final reason = await askCorrectionReason(context,
      title: title,
      summary: summary,
      note: note,
      reasonLabel: reasonLabel,
      confirmLabel: confirmLabel);
  if (reason == null) return false;
  final e = entry(const Uuid().v4(), reason, DateTime.now());
  await StorageService.addAudit(e);
  try {
    await apply();
    return true;
  } catch (err, st) {
    AppErrorService.log('audit.apply', err, st);
    await StorageService.removeAudit(e.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failMessage)),
      );
    }
    return false;
  }
}


/// بيسأل عن **المبلغ الصح** + سبب التعديل (إجباري). مفيش تعديل من غير سبب،
/// ومفيش تعديل لنفس المبلغ. الحركة الأصلية بتتحفظ في «سجل التصحيحات».
Future<({double amount, String reason})?> askAmountCorrection(
  BuildContext context, {
  required String title,
  required String summary,
  required double current,
}) =>
    showDialog<({double amount, String reason})>(
      context: context,
      builder: (_) =>
          _AmountDialog(title: title, summary: summary, current: current),
    );

/// نفس فكرة _ReasonDialog: الحوار بيملك الـ controllers وبيقفلهم في dispose.
class _AmountDialog extends StatefulWidget {
  final String title;
  final String summary;
  final double current;
  const _AmountDialog(
      {required this.title, required this.summary, required this.current});

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  late final TextEditingController _amountCtrl;
  final _reasonCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final c = widget.current;
    _amountCtrl = TextEditingController(
        text: c == c.truncateToDouble() ? c.toInt().toString() : c.toString());
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = parseMoney(_amountCtrl.text);
    final reason = _reasonCtrl.text.trim();
    final changed = v != null && v > 0 && (v - widget.current).abs() > 0.004;
    final ok = changed && reason.length >= 2;
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.summary),
            const SizedBox(height: 8),
            const Text(
              'المبلغ القديم هيفضل محفوظ في «سجل التصحيحات» مع المبلغ الجديد '
              'والسبب والوقت. الأرصدة هتتحسب بالمبلغ الجديد.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _amountCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'المبلغ الصح (ج)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _reasonCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  labelText: 'سبب التعديل (مطلوب)',
                  hintText: 'مثال: اتسجل 500 بالغلط بدل 50'),
            ),
            if (v != null && changed) ...[
              const SizedBox(height: 8),
              Text('قبل: ${money(widget.current)}  ←  بعد: ${money(v)}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('تراجع')),
        TextButton(
          onPressed: ok
              ? () => Navigator.pop(context, (amount: v, reason: reason))
              : null,
          child: const Text('حفظ التعديل'),
        ),
      ],
    );
  }
}

/// تعديل مبلغ حركة بتتبّع كامل: (١) المبلغ الجديد + السبب (٢) تسجيل التصحيح
/// (الأصل + الجديد) (٣) تنفيذ التعديل. لو التنفيذ فشل بنشيل التصحيح ومفيش أثر وهمي.
Future<bool> editAmountWithAudit(
  BuildContext context, {
  required String title,
  required String summary,
  required double current,
  required AuditEntry Function(String id, String reason, DateTime at, double newAmount) entry,
  required Future<void> Function(double newAmount) apply,
}) async {
  final r = await askAmountCorrection(context,
      title: title, summary: summary, current: current);
  if (r == null) return false;
  final e = entry(const Uuid().v4(), r.reason, DateTime.now(), r.amount);
  await StorageService.addAudit(e);
  try {
    await apply(r.amount);
    return true;
  } catch (err, st) {
    AppErrorService.log('audit.edit', err, st);
    await StorageService.removeAudit(e.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر تعديل الحركة. مفيش حاجة اتغيّرت.')),
      );
    }
    return false;
  }
}
