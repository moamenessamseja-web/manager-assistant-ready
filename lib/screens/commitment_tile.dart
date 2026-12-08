import 'package:flutter/material.dart';
import '../design/app_theme.dart';
import '../design/format.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../models/commitment.dart';
import '../services/assistant_controller.dart';
import '../services/commitment_groups.dart';
import '../services/local_command_parser.dart';
import '../services/reminder_service.dart';
import '../services/storage_service.dart';
import 'ask_assistant.dart';

/// بطاقة التزام واحدة بأزرار فعل (اسأل / تأجيل / تم أو تأكيد الاستلام).
/// مستخدمة في «اليوم» وفي شاشة «اللي عليك» — منطق واحد للاتنين.
class CommitmentTile extends StatelessWidget {
  final Commitment commitment;
  final Color accent;

  const CommitmentTile({
    super.key,
    required this.commitment,
    required this.accent,
  });

  IconData get _icon {
    switch (commitment.type) {
      case 'debt_to_collect':
        return Icons.account_balance_wallet_outlined;
      case 'debt_to_pay':
        return Icons.payments_outlined;
      case 'task':
        return Icons.task_alt_outlined;
      default:
        return Icons.event_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = arabicDate(commitment.dueDate);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.x2),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpace.x3),
        child: Row(
          children: [
            // Left accent bar
            Container(
              width: 3,
              height: 40,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
            ),
            const SizedBox(width: AppSpace.x3),
            // Icon
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(_icon, size: AppIconSize.md, color: accent),
            ),
            const SizedBox(width: AppSpace.x3),
            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          commitment.person,
                          style: AppText.titleMedium.copyWith(fontSize: 15),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (commitment.amount != null)
                        Text(
                          '${commitment.amount!.toStringAsFixed(0)} ج',
                          style: AppText.label.copyWith(
                            color: accent,
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          commitment.textOriginal,
                          style: AppText.bodyMuted.copyWith(fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        dateStr,
                        style: AppText.caption,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Actions
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(Icons.chat_bubble_outline,
                      size: 20, color: AppColors.textSecondary),
                  onPressed: () => _ask(context),
                  tooltip: 'اسأل المساعد',
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  icon: Icon(Icons.snooze,
                      size: 20, color: AppColors.textSecondary),
                  onPressed: () => _postpone(context),
                  tooltip: 'تأجيل',
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  icon: Icon(Icons.check_circle_outline,
                      size: 20, color: AppColors.success),
                  onPressed: () => commitment.type == 'supplier'
                      ? _confirmReceipt(context)
                      : _markDone(context),
                  tooltip:
                      commitment.type == 'supplier' ? 'تأكيد الاستلام' : 'تم',
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// «اسأل المساعد» عن هذا الكارت. للتوريد: سؤال حساب المورد الجاهز (استعلام
  /// للقراءة فقط). لغيره: نفتح الورقة بسياق الكارت من غير ما نخترع سؤال.
  void _ask(BuildContext context) {
    final isSupplier = commitment.type == 'supplier';
    showAskAssistantSheet(
      context,
      initialText: isSupplier ? 'حساب المورد ${commitment.person}' : '',
      autoSend: isSupplier,
      contextNote: 'بخصوص: ${commitment.person} — ${commitment.textOriginal}',
    );
  }

  /// تأكيد استلام توريد متوقع: نسأل عن القيمة الفعلية (اختيارية) قبل ما نسجّل أي
  /// حاجة. التسجيل نفسه عبر `receiveExpectedDelivery` (مرة واحدة بس).
  Future<void> _confirmReceipt(BuildContext context) async {
    final ctrl = TextEditingController(
        text: commitment.amount == null
            ? ''
            : commitment.amount!.toStringAsFixed(0));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تأكيد استلام من ${commitment.person}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(commitment.textOriginal),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'القيمة الفعلية للتوريد (جنيه) — اختياري',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('تأكيد الاستلام')),
        ],
      ),
    );
    final raw = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || !context.mounted) return;
    double? total;
    if (raw.isNotEmpty) {
      total = double.tryParse(LocalCommandParser.normalize(raw));
      if (total == null || total <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('اكتب القيمة أرقام فقط وأكبر من صفر.')),
        );
        return;
      }
    }
    final reply = await AssistantController.receiveExpectedDelivery(
        commitment.id,
        total: total);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(reply)));
    }
  }

  Future<void> _markDone(BuildContext context) async {
    commitment.status = 'done';
    await StorageService.saveCommitment(commitment);
    for (final r in StorageService.remindersForEntity(commitment.id)) {
      await ReminderService.cancel(r.id);
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم ✅'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _postpone(BuildContext context) async {
    commitment.dueDate = CommitmentGroups.plusOneDay(commitment.dueDate);
    commitment.remindAt = CommitmentGroups.plusOneDay(commitment.remindAt);
    await StorageService.saveCommitment(commitment);
    final linked = StorageService.remindersForEntity(commitment.id);
    if (linked.isNotEmpty) {
      final r = linked.first;
      r.dueAt = commitment.remindAt;
      await ReminderService.retry(r);
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم التأجيل 📅'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }
}
