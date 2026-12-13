import 'package:flutter/material.dart';
import '../design/app_theme.dart';
import '../design/format.dart';
import '../design/semantic.dart';
import '../design/status_labels.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../models/commitment.dart';
import '../services/app_state.dart';
import '../services/commitment_groups.dart';
import '../services/storage_service.dart';
import 'commitment_tile.dart';

/// قائمة التذكيرات (للقراءة فقط) — بتتفتح من كارت «تذكيرات» في الذاكرة.
/// فتح الشاشة ما بيعدّلش ولا بيحذف ولا بيضيف أي سجل.
class RemindersListScreen extends StatelessWidget {
  const RemindersListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = StorageService.reminders()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    return Scaffold(
      appBar: AppBar(title: const Text('التذكيرات')),
      body: items.isEmpty
          ? const AppEmptyState(
              icon: Icons.notifications_none,
              title: 'لا توجد تذكيرات بعد',
              subtitle: 'مثال من الشات: «فكرني بكرة الساعة ٥ العصر أتصل بالعميل»',
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpace.x3),
              children: [
                for (final r in items)
                  Card(
                    child: ListTile(
                      leading: Icon(
                        r.dueAt.isBefore(DateTime.now()) && r.enabled
                            ? Icons.warning_amber_rounded
                            : Icons.notifications_outlined,
                      ),
                      title: Text(r.title),
                      subtitle: Text(
                          '${r.body}\n${friendlyDateTime(r.dueAt)} — ${reminderStatusAr(r.status, r.enabled)}'),
                      isThreeLine: true,
                    ),
                  ),
              ],
            ),
    );
  }
}

/// شاشة «اللي عليك»: المعلّق بس، بأقسام «اتأخر» ثم «النهارده» ثم «جاي»، وكل بند
/// بأزرار فعل (اسأل / تأجيل / تم). المنتهي («تم») مخفي ورا زر «السجل».
/// الأرقام من نفس دالة `CommitmentGroups` اللي بتستخدمها شاشة «اليوم».
class CommitmentsListScreen extends StatefulWidget {
  const CommitmentsListScreen({super.key});

  @override
  State<CommitmentsListScreen> createState() => _CommitmentsListScreenState();
}

class _CommitmentsListScreenState extends State<CommitmentsListScreen> {
  bool _showHistory = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_showHistory ? 'سجل اللي عليك' : 'اللي عليك'),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _showHistory = !_showHistory),
            icon: Icon(_showHistory ? Icons.schedule : Icons.history),
            label: Text(_showHistory ? 'المعلّق' : 'السجل'),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: AppState.instance,
        builder: (context, _) {
          final g = CommitmentGroups.of(StorageService.commitments());
          return _showHistory ? _history(g) : _pending(g);
        },
      ),
    );
  }

  Widget _pending(CommitmentGroups g) {
    if (g.pendingCount == 0) {
      return const AppEmptyState(
        icon: Icons.check_circle_outline,
        title: 'مفيش حاجة عليك النهارده',
        subtitle: 'مثال من الشات: «جمال هيجيب بكرة الساعة ٥ العصر ٥ كراتين لبن»',
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpace.x3),
      children: [
        _section('اتأخر', AppMeaning.overdue, g.overdue, AppColors.danger),
        _section('النهارده', AppMeaning.attention, g.today, AppColors.warning),
        _section('جاي', AppMeaning.settled, g.upcoming, AppColors.success),
      ],
    );
  }

  Widget _section(
      String label, AppMeaning meaning, List<Commitment> items, Color accent) {
    if (items.isEmpty) return const SizedBox.shrink();
    final sem = AppSemantic.of(meaning);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpace.x1, AppSpace.x3, AppSpace.x1, AppSpace.x2),
          child: Row(
            children: [
              Icon(sem.icon, size: AppIconSize.md, color: accent),
              const SizedBox(width: AppSpace.x2),
              Expanded(
                child: Text(label,
                    style: AppText.titleMedium
                        .copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              Text('${items.length}', style: AppText.label),
            ],
          ),
        ),
        for (final c in items)
          CommitmentTile(
              key: ValueKey('commitment-${c.id}'), commitment: c, accent: accent),
      ],
    );
  }

  Widget _history(CommitmentGroups g) {
    if (g.history.isEmpty) {
      return const AppEmptyState(
        icon: Icons.history,
        title: 'السجل فاضي',
        subtitle: 'اللي تخلّصه هيظهر هنا.',
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpace.x3),
      children: [
        for (final c in g.history)
          Card(
            child: ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: Text(c.person == 'عام' ? c.textOriginal : c.person),
              subtitle: Text(
                  '${c.person == 'عام' ? '' : '${c.textOriginal}\n'}${friendlyDateTime(c.dueDate)}${c.amount == null ? '' : ' — ${c.amount!.toStringAsFixed(0)} ج'}'),
              isThreeLine: c.person != 'عام',
              trailing: Text(commitmentStatusAr(c.status)),
            ),
          ),
      ],
    );
  }
}
