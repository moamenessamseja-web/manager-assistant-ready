import 'package:flutter/material.dart';
import '../services/attendance_rules.dart';
import '../services/storage_service.dart';
import '../services/app_nav.dart';
import '../services/app_state.dart';
import '../services/commitment_groups.dart';
import '../design/tokens.dart';
import '../design/app_theme.dart';
import '../design/widgets.dart';
import '../design/format.dart';
import '../design/semantic.dart';
import 'notification_debug_screen.dart';
import 'ask_assistant.dart';
import 'commitment_tile.dart';
import 'memory_lists.dart';
import 'quick_actions.dart';
import 'shift_card.dart';
import 'staff_screen.dart';
import 'shortages_screen.dart';

/// اليوم — Premium Operational Dashboard
/// يجيب أسئلة التشغيل الأربعة فورًا:
///   1. إيه اللي محتاج انتباهي؟
///   2. إيه أهم التزاماتي؟
///   3. إيه النشاط المالي؟
///   4. مين محتاج متابعة؟
///
/// يستمع لـ AppState عشان يتحديث تلقائيًا.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _S();
}

class _S extends State<TodayScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListenableBuilder(
        listenable: AppState.instance,
        builder: (context, _) => _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayStr = today.toIso8601String().substring(0, 10);

    final groups = CommitmentGroups.of(StorageService.commitments(), now: now);
    final overdue = groups.overdue;
    final dueToday = groups.today;
    final upcoming = groups.upcoming;

    final brokenReminders = StorageService.reminders()
        .where((r) => r.status != 'scheduled' && r.status != 'cancelled')
        .toList();

    final activeEmployees =
        StorageService.employees().where((e) => !e.archived).toList();
    final attendedToday =
        activeEmployees.where((e) => e.attendance.contains(todayStr)).length;
    // قاعدة موحّدة: الغياب = المسجّل صراحةً بس. «مفيش حضور» = لسه ما اتسجلش.
    final absentToday = activeEmployees
        .where((e) => AttendanceRules.statusOn(e, todayStr) == AttendanceStatus.absent)
        .length;
    final unrecordedToday = activeEmployees.length - attendedToday - absentToday;
    final activeSuppliers =
        StorageService.suppliers().where((s) => !s.archived).toList();
    final suppliersDue =
        activeSuppliers.fold<double>(0, (sum, s) => sum + s.balanceDue);
    final customersOwed = StorageService.customers()
        .fold<double>(0, (sum, customer) =>
            sum + (customer.balanceDue > 0 ? customer.balanceDue : 0));
    final shortagesCount =
        StorageService.shortages().where((item) => item.isOutstanding).length;

    // Date formatting
    final dayNames = [
      'السبت',
      'الجمعة',
      'الخميس',
      'الأربعاء',
      'الثلاثاء',
      'الإثنين',
      'الأحد'
    ];
    final monthNames = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر'
    ];
    final dayName = dayNames[now.weekday % 7];
    final monthName = monthNames[now.month - 1];
    final dateStr = '$dayName ${now.day} $monthName ${now.year}';

    return CustomScrollView(
      slivers: [
        // ── Premium Header ──────────────────────────────────
        SliverToBoxAdapter(
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(
                bottom: BorderSide(color: AppColors.border, width: 0.5),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.x4,
                  AppSpace.x4,
                  AppSpace.x4,
                  AppSpace.x3,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Date + notification row
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            dateStr,
                            style: AppText.bodyMuted.copyWith(fontSize: 13),
                          ),
                        ),
                        if (brokenReminders.isNotEmpty)
                          _NotificationBadge(count: brokenReminders.length),
                      ],
                    ),
                    const SizedBox(height: AppSpace.x1),
                    // Greeting
                    Text(
                      'إيه اللي عليك النهارده؟',
                      style: AppText.h1.copyWith(fontSize: 22),
                    ),
                    const SizedBox(height: AppSpace.x1),
                    // Status pills row
                    if (activeEmployees.isNotEmpty || overdue.isNotEmpty)
                      Wrap(
                        spacing: AppSpace.x2,
                        runSpacing: AppSpace.x1,
                        children: [
                          if (activeEmployees.isNotEmpty)
                            AppBadge(
                              label: absentToday > 0
                                  ? '$absentToday غياب مسجّل'
                                  : (unrecordedToday > 0
                                      ? '$unrecordedToday لسه ما سجلوش حضور'
                                      : 'الحضور كامل'),
                              kind: (absentToday + unrecordedToday) > 0
                                  ? BadgeKind.warning
                                  : BadgeKind.success,
                            ),
                          if (overdue.isNotEmpty)
                            AppBadge(
                              label: '${overdue.length} متأخر',
                              kind: BadgeKind.danger,
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // ── Priority Alert (if overdue) ────────────────────
        if (overdue.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.x4,
                AppSpace.x4,
                AppSpace.x4,
                0,
              ),
              child: _PriorityAlert(
                onTap: () => _open(context, const CommitmentsListScreen()),
                count: overdue.length,
                total: overdue
                    .where((c) => c.type == 'debt_to_collect')
                    .fold<double>(0, (s, c) => s + (c.amount ?? 0)),
              ),
            ),
          ),

        // ── كارت الشيفت (حسب الحالة) ───────────────────────────
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(AppSpace.x4, AppSpace.x4, AppSpace.x4, 0),
            child: ShiftStatusCard(),
          ),
        ),

        // ── اسأل المساعد ─────────────────────────────────────
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(AppSpace.x4, AppSpace.x4, AppSpace.x4, 0),
            child: AskAssistantBar(),
          ),
        ),

        // ── Key Metrics Grid ─────────────────────────────────
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.x4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'الخلاصة',
                  style: AppText.titleMedium
                      .copyWith(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpace.x3),
                // الفلوس الأول: لك برّه / عليك بنفس الحجم. المعنى = كلمة + أيقونة + لون.
                Row(
                  children: [
                    Expanded(
                      child: _MiniMetric(
                        label: AppSemantic.of(AppMeaning.owedToUs).word,
                        onTap: () => AppNav.instance.openAccounts(AccountsTab.owedToUs),
                        value: money(customersOwed),
                        icon: customersOwed > 0.005
                            ? AppSemantic.of(AppMeaning.owedToUs).icon
                            : AppSemantic.of(AppMeaning.settled).icon,
                        color: customersOwed > 0.005
                            ? AppSemantic.of(AppMeaning.owedToUs).color
                            : AppSemantic.of(AppMeaning.settled).color,
                      ),
                    ),
                    const SizedBox(width: AppSpace.x3),
                    Expanded(
                      child: _MiniMetric(
                        label: AppSemantic.of(AppMeaning.weOwe).word,
                        onTap: () => AppNav.instance.openAccounts(AccountsTab.weOwe),
                        value: money(suppliersDue),
                        icon: suppliersDue > 0.005
                            ? AppSemantic.of(AppMeaning.weOwe).icon
                            : AppSemantic.of(AppMeaning.settled).icon,
                        color: suppliersDue > 0.005
                            ? AppSemantic.of(AppMeaning.weOwe).color
                            : AppSemantic.of(AppMeaning.settled).color,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.x3),
                Row(
                  children: [
                    const Expanded(child: QuickActionCard()),
                    const SizedBox(width: AppSpace.x3),
                    Expanded(
                      child: _MiniMetric(
                        label: 'الحضور',
                        onTap: () => _open(context, const StaffScreen()),
                        value: '$attendedToday/${activeEmployees.length}',
                        icon: Icons.people_outline,
                        color: (absentToday + unrecordedToday) > 0
                            ? AppSemantic.of(AppMeaning.attention).color
                            : AppSemantic.of(AppMeaning.settled).color,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.x3),
                _MiniMetric(
                  label: 'النواقص',
                  onTap: () => _open(context, const ShortagesScreen()),
                  value: '$shortagesCount',
                  icon: Icons.shopping_basket_outlined,
                  color: shortagesCount > 0
                      ? AppSemantic.of(AppMeaning.attention).color
                      : AppSemantic.of(AppMeaning.settled).color,
                ),
              ],
            ),
          ),
        ),

        // ── Due Today Section ───────────────────────────────
        if (dueToday.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.x4,
                0,
                AppSpace.x4,
                AppSpace.x2,
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.warning,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpace.x2),
                  Expanded(
                    child: Text(
                      'اللي عليك النهارده',
                      style: AppText.titleMedium.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${dueToday.length}',
                    style: AppText.label.copyWith(
                      color: AppColors.warning,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.x4),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) => CommitmentTile(
                  commitment: dueToday[i],
                  accent: AppColors.warning,
                ),
                childCount: dueToday.length,
              ),
            ),
          ),
        ],

        // ── Overdue Section ─────────────────────────────────
        if (overdue.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.x4,
                AppSpace.x4,
                AppSpace.x4,
                AppSpace.x2,
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.danger,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpace.x2),
                  Expanded(
                    child: Text(
                      'متأخر',
                      style: AppText.titleMedium.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.danger,
                      ),
                    ),
                  ),
                  AppBadge(
                    label: '${overdue.length}',
                    kind: BadgeKind.danger,
                    compact: true,
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.x4),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) => CommitmentTile(
                  commitment: overdue[i],
                  accent: AppColors.danger,
                ),
                childCount: overdue.length,
              ),
            ),
          ),
        ],

        // ── Upcoming Section ─────────────────────────────────
        if (upcoming.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.x4,
                AppSpace.x4,
                AppSpace.x4,
                AppSpace.x2,
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpace.x2),
                  Expanded(
                    child: Text(
                      'قادم',
                      style: AppText.titleMedium.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${upcoming.length} القادمة',
                    style: AppText.bodyMuted.copyWith(fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.x4,
              0,
              AppSpace.x4,
              AppSpace.x4,
            ),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) => CommitmentTile(
                  commitment: upcoming[i],
                  accent: AppColors.success,
                ),
                childCount: upcoming.length > 3 ? 3 : upcoming.length,
              ),
            ),
          ),
          if (upcoming.length > 3)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.x4,
                  0,
                  AppSpace.x4,
                  AppSpace.x8,
                ),
                child: Center(
                  child: Text(
                    '+ ${upcoming.length - 3} أخرى',
                    style: AppText.bodyMuted,
                  ),
                ),
              ),
            ),
        ],

        // ── Empty State ──────────────────────────────────────
        if (overdue.isEmpty && dueToday.isEmpty && upcoming.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.x8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppColors.primaryTint,
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                    ),
                    child: const Icon(
                      Icons.check_circle_outline,
                      size: 36,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.x4),
                  Text(
                    'مفيش حاجة عليك النهارده',
                    style: AppText.titleMedium,
                  ),
                  const SizedBox(height: AppSpace.x2),
                  Text(
                    'كل شيء منظم 🎉',
                    style: AppText.bodyMuted,
                  ),
                ],
              ),
            ),
          ),

        // Bottom padding
        const SliverToBoxAdapter(
          child: SizedBox(height: AppSpace.x8),
        ),
      ],
    );
  }
}

/// Premium mini metric for the metrics grid
class _MiniMetric extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const _MiniMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = AppCard(
      elevated: true,
      padding: const EdgeInsets.all(AppSpace.x3),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(icon, size: AppIconSize.md, color: color),
          ),
          const SizedBox(width: AppSpace.x3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: AppText.titleMedium.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  label,
                  style: AppText.caption,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: card,
    );
  }
}

/// فتح شاشة من رقم/كارت في «اليوم» (للقراءة والمتابعة — مفيش تعديل بيانات).
void _open(BuildContext context, Widget screen) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
}

/// Priority alert banner for overdue items
class _PriorityAlert extends StatelessWidget {
  final int count;
  final double total;
  final VoidCallback? onTap;

  const _PriorityAlert(
      {required this.count, required this.total, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
          colors: [
            AppColors.danger.withValues(alpha: 0.08),
            AppColors.danger.withValues(alpha: 0.03),
          ],
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: AppColors.danger.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.x4),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    size: 22,
                    color: AppColors.danger,
                  ),
                ),
                const SizedBox(width: AppSpace.x3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$count التزام متأخر',
                        style: AppText.titleMedium.copyWith(
                          fontSize: 15,
                          color: AppColors.danger,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (total > 0)
                        Text(
                          'إجمالي: ${total.toStringAsFixed(0)} ج',
                          style: AppText.bodyMuted.copyWith(
                            fontSize: 13,
                            color: AppColors.danger,
                          ),
                        ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_left,
                  size: AppIconSize.lg,
                  color: AppColors.danger,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Notification badge in header
class _NotificationBadge extends StatelessWidget {
  final int count;

  const _NotificationBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(AppRadius.full),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NotificationDebugScreen()),
        ),
        borderRadius: BorderRadius.circular(AppRadius.full),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.x3,
            vertical: AppSpace.x2,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.notifications_outlined,
                size: AppIconSize.md,
                color: AppColors.warning,
              ),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color: AppColors.warning,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
