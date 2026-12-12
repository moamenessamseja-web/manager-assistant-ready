import 'package:flutter/material.dart';
import '../services/attendance_rules.dart';
import '../services/week_insights.dart';
import '../services/storage_service.dart';
import '../services/app_state.dart';
import '../design/tokens.dart';
import '../design/semantic.dart';
import '../design/app_theme.dart';
import '../design/widgets.dart';
import '../design/format.dart';
import 'staff_screen.dart';
import 'suppliers_screen.dart';
import 'receivables_screen.dart';
import '../services/closing_service.dart';
import '../services/day_start_prefs.dart';
import '../models/customer.dart';
import 'ask_assistant.dart';

/// تقرير الأسبوع — ملخص تشغيلي حي.
/// كل رقم مهم يفتح المصدر بتاعه مباشرة.
class BriefScreen extends StatefulWidget {
  const BriefScreen({super.key});

  @override
  State<BriefScreen> createState() => _BriefScreenState();
}

class _BriefScreenState extends State<BriefScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تقرير الأسبوع')),
      body: ListenableBuilder(
        listenable: AppState.instance,
        builder: (context, _) {
          final cs = StorageService.commitments();
          final allEmployees = StorageService.employees();
          final allSuppliers = StorageService.suppliers();
          final es = allEmployees.where((e) => !e.archived).toList();
          final ss = allSuppliers.where((s) => !s.archived).toList();

          final overdue = cs
              .where((x) =>
                  x.status == 'pending' &&
                  x.type == 'debt_to_collect' &&
                  x.dueDate.isBefore(DateTime.now()))
              .fold(0.0, (s, x) => s + (x.amount ?? 0));
          final adv = es.fold(0.0, (s, e) => s + e.totalAdvances);
          final suppliersDue = ss.fold(0.0, (s, e) => s + e.balanceDue);
          final pendingDeliveries =
              ss.fold<int>(0, (s, e) => s + e.pendingDeliveries.length);

          final archivedSuppliersWithBalance =
              allSuppliers.where((s) => s.archived && s.balanceDue > 0).toList();
          final archivedSuppliersBalance = archivedSuppliersWithBalance
              .fold(0.0, (s, x) => s + x.balanceDue);
          final archivedEmployeesWithBalance =
              allEmployees.where((e) => e.archived && e.remainingSalary > 0).toList();
          final archivedEmployeesBalance = archivedEmployeesWithBalance
              .fold(0.0, (s, x) => s + x.remainingSalary);

          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          // المستحقات: الرصيد الكلي (حالي) منفصل عن حركة الأسبوع (من السبت).
          // الأرصدة الافتتاحية مش بتتحسب مبيعات ولا تحصيل في الأسبوع.
          final recv = receivablesSummary(StorageService.customers(),
              weekStartSaturday(now), today.add(const Duration(days: 1)));
          // حركة الكاش المسجّلة من الشيفتات المقفولة هذا الأسبوع (من السبت) — لقطات
          // الإقفال، فمفيش عدّ مزدوج مع حركات العملاء/الموردين فوق.
          final dayStart = DayStartPrefs.read();
          final allShifts = StorageService.shifts();
          final weekFrom = ClosingService.businessDateOf(
              weekStartSaturday(now)
                  .add(Duration(hours: dayStart.hour, minutes: dayStart.minute)),
              startHour: dayStart.hour,
              startMinute: dayStart.minute);
          final weekTo = ClosingService.businessDateOf(now,
              startHour: dayStart.hour, startMinute: dayStart.minute);
          final cashWeek = ClosingService.sumClosedBetween(allShifts, weekFrom, weekTo);
          final closedShiftsThisWeek = allShifts
              .where((x) =>
                  x.isClosed &&
                  x.businessDate.compareTo(weekFrom) >= 0 &&
                  x.businessDate.compareTo(weekTo) <= 0)
              .length;
          final todayStr = today.toIso8601String().substring(0, 10);
          final bestDay = WeekInsights.bestSalesDay(allShifts, weekFrom, weekTo);
          final weekAbsences = WeekInsights.absences(allEmployees,
              AttendanceRules.dayKey(weekStartSaturday(now)), AttendanceRules.dayKey(today));
          // قاعدة موحّدة (AttendanceRules): «لسه ما سجلوش» ≠ «غياب مسجّل».
          final absent = es
              .where((e) => AttendanceRules.statusOn(e, todayStr) == AttendanceStatus.unrecorded)
              .toList();
          final recordedAbsent = es
              .where((e) => AttendanceRules.statusOn(e, todayStr) == AttendanceStatus.absent)
              .length;
          final pendingCommitments = cs.where((x) => x.status == 'pending').toList();
          final overdueCommitments =
              pendingCommitments.where((x) => x.dueDate.isBefore(today)).toList();

          return ListView(
            padding: const EdgeInsets.all(AppSpace.x4),
            children: [
              // اسأل المساعد — من التقرير مباشرة
              const AskAssistantBar(),
              const SizedBox(height: AppSpace.x3),
              // Summary cards row
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      '${pendingCommitments.length}',
                      'اللي عليك',
                      BadgeKind.info,
                    ),
                  ),
                  const SizedBox(width: AppSpace.x2),
                  Expanded(
                    child: _StatCard(
                      '${es.length}',
                      'عاملين',
                      BadgeKind.info,
                    ),
                  ),
                  const SizedBox(width: AppSpace.x2),
                  Expanded(
                    child: _StatCard(
                      '${ss.length}',
                      'موردين',
                      BadgeKind.info,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSpace.x4),

              // Financial situation
              // ملاحظة تدقيق: اتشال رقم «إجمالي» اللي كان بيجمع مستحقات + سلف + التزامات
              // للموردين (أصول مع التزامات = مجموع مالوش معنى). كل رقم بيتعرض لوحده.
              AppSectionHeader(title: 'الوضع المالي'),
              AppCard(
                padding: const EdgeInsets.all(AppSpace.x4),
                child: Column(
                  children: [
                    _Row(
                      label: 'التزامات تحصيل متأخرة (مسجّلة قديمًا)',
                      value: '${overdue.toStringAsFixed(0)} ج',
                      badgeKind: overdue > 0 ? BadgeKind.danger : BadgeKind.success,
                      onTap: overdue > 0
                          ? () => _showDebtorsDialog(context, overdueCommitments)
                          : null,
                    ),
                    const SizedBox(height: AppSpace.x3),
                    _Row(
                      label: 'سلف العاملين',
                      value: '${adv.toStringAsFixed(0)} ج',
                      badgeKind: BadgeKind.info,
                      onTap: es.isNotEmpty
                          ? () => _navigateTo(context, const StaffScreen())
                          : null,
                    ),
                    const SizedBox(height: AppSpace.x3),
                    _Row(
                      label: 'مستحق للموردين',
                      value: '${suppliersDue.toStringAsFixed(0)} ج',
                      badgeKind:
                          suppliersDue > 0 ? BadgeKind.warning : BadgeKind.success,
                      onTap: ss.isNotEmpty
                          ? () => _navigateTo(context, const SuppliersScreen())
                          : null,
                    ),
                    const SizedBox(height: AppSpace.x3),
                    _Row(
                      label: 'توريدات متوقعة',
                      value: '$pendingDeliveries',
                      badgeKind: BadgeKind.accent,
                    ),
                  ],
                ),
              ),

              // مستحقات العملاء (البيع الآجل)
              const SizedBox(height: AppSpace.x4),
              AppSectionHeader(title: 'مستحقات العملاء'),
              AppCard(
                padding: const EdgeInsets.all(AppSpace.x4),
                child: Column(
                  children: [
                    // أهم رقم في القسم: الرصيد الحالي منفصل عن حركة الأسبوع تحته.
                    AppNetCard(
                      title: 'إجمالي اللي لنا برّه (دلوقتي)',
                      value: money(recv.outstanding),
                      description: recv.outstanding > 0.005
                          ? 'فلوس العملاء عندنا — اضغط لفتح الحسابات'
                          : 'مفيش فلوس برّه — كل الحسابات مسدّدة',
                      icon: AppSemantic.ofBalance(recv.outstanding,
                              positive: AppMeaning.owedToUs,
                              negative: AppMeaning.owedToUs)
                          .icon,
                      color: AppSemantic.ofBalance(recv.outstanding,
                              positive: AppMeaning.owedToUs,
                              negative: AppMeaning.owedToUs)
                          .color,
                      onTap: () =>
                          _navigateTo(context, const ReceivablesScreen()),
                    ),
                    const SizedBox(height: AppSpace.x3),
                    _Row(
                      label: 'مبيعات آجلة وزيادات هذا الأسبوع (من السبت)',
                      value: '${recv.charges.toStringAsFixed(0)} ج',
                      badgeKind: BadgeKind.info,
                    ),
                    const SizedBox(height: AppSpace.x3),
                    _Row(
                      label: 'تحصيلات هذا الأسبوع (من السبت)',
                      value: '${recv.collected.toStringAsFixed(0)} ج',
                      badgeKind: BadgeKind.success,
                    ),
                  ],
                ),
              ),

              // حركة الكاش من الإقفالات (منفصلة عن الأرصدة)
              const SizedBox(height: AppSpace.x4),
              AppSectionHeader(title: 'حركة الكاش من الإقفالات (هذا الأسبوع)'),
              AppCard(
                padding: const EdgeInsets.all(AppSpace.x4),
                child: closedShiftsThisWeek == 0
                    ? Text('مفيش شيفتات مقفولة هذا الأسبوع. اقفل الشيفتات من «إقفال الشيفت».',
                        style: AppText.caption)
                    : Column(
                        children: [
                          _Row(
                            label: 'كاش داخل ($closedShiftsThisWeek شيفت مقفول)',
                            value: '${cashWeek.cashIn.toStringAsFixed(0)} ج',
                            badgeKind: BadgeKind.success,
                          ),
                          const SizedBox(height: AppSpace.x3),
                          _Row(
                            label: 'كاش خارج',
                            value: '${cashWeek.cashOut.toStringAsFixed(0)} ج',
                            badgeKind: BadgeKind.warning,
                          ),
                          const SizedBox(height: AppSpace.x3),
                          _Row(
                            label: 'صافي حركة الكاش المسجّلة (مش ربح)',
                            value: '${cashWeek.netCashMovement.toStringAsFixed(0)} ج',
                            badgeKind: BadgeKind.info,
                          ),
                        ],
                      ),
              ),

              // لمحات الأسبوع: سطرين (أكتر يوم مبيعات + غياب كل موظف).
              const SizedBox(height: AppSpace.x4),
              AppSectionHeader(title: 'لمحات الأسبوع (من السبت)'),
              AppCard(
                key: const ValueKey('week-insights'),
                padding: const EdgeInsets.all(AppSpace.x4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bestDay == null
                          ? 'أكتر يوم مبيعات: مفيش مبيعات في شيفتات مقفولة هذا الأسبوع.'
                          : 'أكتر يوم مبيعات: ${bestDay.weekdayName} ${bestDay.businessDate} — ${money(bestDay.amount)} (كاش + آجل)',
                      key: const ValueKey('best-sales-day'),
                      style: AppText.body.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: AppSpace.x2),
                    Text(
                      weekAbsences.isEmpty
                          ? 'غياب مسجّل: مفيش غياب مسجّل هذا الأسبوع.'
                          : 'غياب مسجّل (أيام): ${WeekInsights.absencesLine(weekAbsences)}',
                      key: const ValueKey('week-absences'),
                      style: AppText.body.copyWith(fontSize: 14),
                    ),
                  ],
                ),
              ),

              // Employees
              if (es.isNotEmpty) ...[
                const SizedBox(height: AppSpace.x4),
                AppSectionHeader(
                  title: 'العاملين',
                  trailing: TextButton(
                    onPressed: () => _navigateTo(context, const StaffScreen()),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'عرض الكل',
                          style: TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 13,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(Icons.arrow_forward, size: 14, color: AppColors.primary),
                      ],
                    ),
                  ),
                ),
                AppCard(
                  padding: const EdgeInsets.all(AppSpace.x3),
                  child: _InfoRow(
                    icon: (absent.isNotEmpty || recordedAbsent > 0)
                        ? Icons.warning_amber_rounded
                        : Icons.check_circle,
                    iconColor: (absent.isNotEmpty || recordedAbsent > 0)
                        ? AppColors.warning
                        : AppColors.success,
                    label: absent.isNotEmpty
                        ? '${absent.length} من ${es.length} لسه ما سجلوش حضور النهارده'
                            '${recordedAbsent > 0 ? ' · $recordedAbsent غياب مسجّل' : ''}'
                        : (recordedAbsent > 0
                            ? '$recordedAbsent غياب مسجّل · الباقي سجلوا حضورهم'
                            : 'كل العاملين سجلوا حضورهم ✅'),
                    onTap:
                        absent.isNotEmpty ? () => _showAbsentDialog(context, absent) : null,
                  ),
                ),
              ],

              // Archived
              if (archivedSuppliersWithBalance.isNotEmpty ||
                  archivedEmployeesWithBalance.isNotEmpty) ...[
                const SizedBox(height: AppSpace.x4),
                AppSectionHeader(title: 'مؤرشفين وعليهم مستحقات قديمة'),
                AppCard(
                  padding: const EdgeInsets.all(AppSpace.x4),
                  child: Column(
                    children: [
                      if (archivedSuppliersWithBalance.isNotEmpty) ...[
                        _Row(
                          label:
                              'موردين مؤرشفين (${archivedSuppliersWithBalance.length})',
                          value: '${archivedSuppliersBalance.toStringAsFixed(0)} ج',
                          badgeKind: BadgeKind.warning,
                          onTap: () =>
                              _navigateTo(context, const SuppliersScreen()),
                        ),
                        if (archivedEmployeesWithBalance.isNotEmpty)
                          const SizedBox(height: AppSpace.x3),
                      ],
                      if (archivedEmployeesWithBalance.isNotEmpty)
                        _Row(
                          label:
                              'عاملين مؤرشفين (${archivedEmployeesWithBalance.length})',
                          value: '${archivedEmployeesBalance.toStringAsFixed(0)} ج',
                          badgeKind: BadgeKind.warning,
                          onTap: () => _navigateTo(context, const StaffScreen()),
                        ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: AppSpace.x6),
              Text(
                'هذا ملخص من البيانات المحلية على جهازك.',
                style: AppText.bodyMuted,
              ),
              const SizedBox(height: AppSpace.x16),
            ],
          );
        },
      ),
    );
  }

  void _navigateTo(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  void _showDebtorsDialog(BuildContext context, List<dynamic> debtors) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('متأخرات العملاء'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: debtors
                .map<Widget>((c) => ListTile(
                      title: Text(
                          '${c.person}${c.amount == null ? '' : ' - ${(c.amount as double).toStringAsFixed(0)} ج'}'),
                      subtitle: Text('منذ ${arabicDate(c.dueDate)}'),
                      leading: const Icon(Icons.person_outline),
                    ))
                .toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  void _showAbsentDialog(BuildContext context, List<dynamic> absent) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('لم يسجلوا حضور'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: absent
                .map<Widget>((e) => ListTile(
                      title: Text('${e.name} — ${e.role}'),
                      leading: const Icon(Icons.person_outline),
                    ))
                .toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }
}

/// Row inside financial card
class _Row extends StatelessWidget {
  final String label;
  final String value;
  final BadgeKind badgeKind;
  final VoidCallback? onTap;

  const _Row({
    required this.label,
    required this.value,
    required this.badgeKind,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.x1),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppText.body.copyWith(fontSize: 14),
              ),
            ),
            if (onTap != null)
              const Icon(
                Icons.arrow_forward,
                size: 16,
                color: AppColors.textSecondary,
              ),
            const SizedBox(width: AppSpace.x2),
            AppBadge(label: value, kind: badgeKind, compact: true),
          ],
        ),
      ),
    );
  }
}

/// Stat card
class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  final BadgeKind kind;

  const _StatCard(this.value, this.label, this.kind);

  (Color, Color) get _colors {
    switch (kind) {
      case BadgeKind.success:
        return (AppColors.successTint, AppColors.success);
      case BadgeKind.warning:
        return (AppColors.warningTint, AppColors.warning);
      case BadgeKind.danger:
        return (AppColors.dangerTint, AppColors.danger);
      case BadgeKind.info:
        return (AppColors.infoTint, AppColors.info);
      case BadgeKind.accent:
        return (AppColors.accentTint, AppColors.accentStrong);
      case BadgeKind.neutral:
        return (AppColors.surfaceMuted, AppColors.textSecondary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _colors;
    return AppCard(
      elevated: true,
      padding: const EdgeInsets.all(AppSpace.x3),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppText.caption.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}

/// Info row with icon
class _InfoRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback? onTap;

  const _InfoRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpace.x2,
          horizontal: AppSpace.x1,
        ),
        child: Row(
          children: [
            Icon(icon, color: iconColor, size: AppIconSize.md),
            const SizedBox(width: AppSpace.x2),
            Expanded(
              child: Text(
                label,
                style: AppText.body.copyWith(fontSize: 14),
              ),
            ),
            if (onTap != null)
              const Icon(
                Icons.arrow_forward,
                size: 16,
                color: AppColors.textSecondary,
              ),
          ],
        ),
      ),
    );
  }
}
