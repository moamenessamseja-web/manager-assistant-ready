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
    {required String title, required String summary}) async {
  final ctrl = TextEditingController();
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(summary),
              const SizedBox(height: 8),
              const Text(
                'الحركة مش هتتمسح من التاريخ: هتتحفظ في «سجل التصحيحات» مع السبب '
                'والوقت، والأرصدة هتتحسب من غيرها.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: ctrl,
                autofocus: true,
                onChanged: (_) => setS(() {}),
                decoration: const InputDecoration(labelText: 'سبب الإلغاء (مطلوب)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('تراجع')),
          TextButton(
            onPressed: ctrl.text.trim().length >= 2 ? () => Navigator.pop(ctx, ctrl.text.trim()) : null,
            child: const Text('إلغاء الحركة', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    ),
  );
  ctrl.dispose();
  return r;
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
}) async {
  final reason = await askCorrectionReason(context, title: title, summary: summary);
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
        const SnackBar(content: Text('تعذّر إلغاء الحركة. مفيش حاجة اتغيّرت.')),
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
}) async {
  final amountCtrl = TextEditingController(
      text: current == current.truncateToDouble()
          ? current.toInt().toString()
          : current.toString());
  final reasonCtrl = TextEditingController();
  final r = await showDialog<({double amount, String reason})>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) {
        final v = parseMoney(amountCtrl.text);
        final reason = reasonCtrl.text.trim();
        final changed = v != null && v > 0 && (v - current).abs() > 0.004;
        final ok = changed && reason.length >= 2;
        return AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(summary),
                const SizedBox(height: 8),
                const Text(
                  'المبلغ القديم هيفضل محفوظ في «سجل التصحيحات» مع المبلغ الجديد '
                  'والسبب والوقت. الأرصدة هتتحسب بالمبلغ الجديد.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: amountCtrl,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setS(() {}),
                  decoration: const InputDecoration(labelText: 'المبلغ الصح (ج)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: reasonCtrl,
                  onChanged: (_) => setS(() {}),
                  decoration: const InputDecoration(
                      labelText: 'سبب التعديل (مطلوب)',
                      hintText: 'مثال: اتسجل 500 بالغلط بدل 50'),
                ),
                if (v != null && changed) ...[
                  const SizedBox(height: 8),
                  Text('قبل: ${money(current)}  ←  بعد: ${money(v)}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('تراجع')),
            TextButton(
              onPressed: ok ? () => Navigator.pop(ctx, (amount: v!, reason: reason)) : null,
              child: const Text('حفظ التعديل'),
            ),
          ],
        );
      },
    ),
  );
  amountCtrl.dispose();
  reasonCtrl.dispose();
  return r;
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
