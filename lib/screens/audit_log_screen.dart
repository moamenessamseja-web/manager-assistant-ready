import 'package:flutter/material.dart';
import '../design/format.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../services/app_state.dart';
import '../services/storage_service.dart';

/// سجل التصحيحات: كل حركة اتلغت أو اتعدّلت (مع سببها ووقتها). الحركة الأصلية
/// محفوظة كاملة هنا (وفي التعديل: قبل ← بعد) — الرصيد بيتحسب من الحركات الفعالة بس.
class AuditLogScreen extends StatelessWidget {
  const AuditLogScreen({super.key});

  static const _owner = {
    'employee': 'موظف',
    'supplier': 'مورد',
    'customer': 'عميل',
    'shift': 'شيفت',
    'day': 'إقفال',
  };

  /// نوع التصحيح بالكلمات (مش بالأيقونة بس).
  static String _kind(String action) => switch (action) {
        'edit' => 'تعديل',
        'delete_account' => 'حذف حساب',
        'reopen' => 'إعادة فتح',
        _ => 'إلغاء',
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final list = StorageService.auditLog()..sort((a, b) => b.at.compareTo(a.at));
        return Scaffold(
          appBar: AppBar(title: const Text('سجل التصحيحات')),
          body: list.isEmpty
              ? const AppEmptyState(
                  icon: Icons.history,
                  title: 'مفيش تصحيحات',
                  subtitle: 'أي حركة تتعدّل أو تتلغي هتظهر هنا مع السبب.',
                )
              : ListView(
                  padding: const EdgeInsets.all(AppSpace.x4),
                  children: [
                    for (final a in list)
                      Card(
                        child: ListTile(
                          leading: Icon(
                              a.isEdit
                                  ? Icons.edit_note
                                  : (a.action == 'reopen' ? Icons.lock_open : Icons.undo),
                              color: AppColors.warning),
                          title: Text(
                              '${_kind(a.action)} — ${_owner[a.ownerType] ?? ''} ${a.ownerName}: ${a.summary}'),
                          subtitle: Text('السبب: ${a.reason}\n${arabicDateTime(a.at)}'),
                          isThreeLine: true,
                        ),
                      ),
                  ],
                ),
        );
      },
    );
  }
}
