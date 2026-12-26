import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../design/app_theme.dart';
import '../design/format.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../models/shift.dart';
import '../services/app_state.dart';
import '../services/attendance_rules.dart';
import '../services/closing_service.dart';
import '../services/day_start_prefs.dart';
import '../services/shift_definitions.dart';
import '../services/storage_service.dart';
import 'form_sheet.dart';
import 'shift_definitions_form.dart';
import 'void_dialog.dart';
import 'shifts/close_shift_form.dart';
import 'shifts/entry_forms.dart';
import 'shifts/start_shift_form.dart';
import 'shifts/totals_view.dart';

export 'shifts/shift_entry.dart';
export 'shifts/totals_view.dart';

/// إقفال الشيفت والإقفال اليومي. كل شيفت له إقفاله المستقل؛ «إقفال اليوم» اختياري
/// بيجمّع لقطات شيفتات نفس اليوم التشغيلي من غير ما يلغيها.
class ShiftsScreen extends StatefulWidget {
  const ShiftsScreen({super.key});
  @override
  State<ShiftsScreen> createState() => _ShiftsScreenState();
}

class _ShiftsScreenState extends State<ShiftsScreen> {
  DayStart get _dayStart => DayStartPrefs.read();

  // مصادر الحركات (كل السجلات بما فيها المؤرشفة)
  get _emps => StorageService.employees();
  get _sups => StorageService.suppliers();
  get _custs => StorageService.customers();

  ShiftTotals _live(Shift s) => ClosingService.totalsOfShift(s,
      now: DateTime.now(), employees: _emps, suppliers: _sups, customers: _custs);

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _pickDayStart() async {
    final cur = _dayStart;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur.hour, minute: cur.minute),
      helpText: 'بداية اليوم التشغيلي',
      initialEntryMode: TimePickerEntryMode.input,
    );
    if (t == null || !mounted) return;
    await DayStartPrefs.write(t.hour, t.minute);
    AppState.instance.notify();
  }

  Future<void> _consolidate(String date, DailyClosing? existing) async {
    try {
      final d = ClosingService.consolidate(
        StorageService.shifts(),
        date,
        existing: existing,
        newId: const Uuid().v4(),
        now: DateTime.now(),
        startHour: _dayStart.hour,
        startMinute: _dayStart.minute,
        employees: _emps,
        suppliers: _sups,
        customers: _custs,
      );
      await StorageService.saveDailyClosing(d);
      _snack(existing == null ? 'تم إقفال اليوم $date' : 'تم تحديث الإقفال اليومي');
    } on ClosingException catch (e) {
      _snack(e.message);
    }
  }

  // ───────────────────────── عرض تفاصيل ─────────────────────────

  /// سطر الموظفين/العهدة/المواعيد المخططة (لو متسجلين). null لو مفيش حاجة.
  String? _staffLine(Shift s) {
    final names = {for (final e in StorageService.employees()) e.id: e.name};
    final parts = <String>[];
    final picked = [
      for (final id in s.participantIds)
        if (names[id] != null) names[id]!
    ];
    if (picked.isNotEmpty) parts.add('الموظفين: ${picked.join('، ')}');
    final c = s.custodianId;
    if (c != null && names[c] != null) parts.add('مسؤول العهدة: ${names[c]}');
    final ps = s.plannedStartMinute;
    final pe = s.plannedEndMinute;
    if (ps != null || pe != null) {
      parts.add('المخطط: ${ps == null ? '—' : formatDayStart(ps ~/ 60, ps % 60)} ← '
          '${pe == null ? '—' : formatDayStart(pe ~/ 60, pe % 60)}');
    }
    return parts.isEmpty ? null : parts.join(' · ');
  }

  void _shiftDetail(Shift s) {
    final totals = s.isClosed ? (s.snapshot ?? _live(s)) : _live(s);
    final drift = s.isClosed
        ? ClosingService.driftOf(s,
            now: DateTime.now(), employees: _emps, suppliers: _sups, customers: _custs)
        : null;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.x4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${s.name} — ${s.businessDate}', style: Theme.of(context).textTheme.titleLarge),
          Text(
              '${friendlyDateTime(s.openedAt)}${s.closedAt == null ? ' (مفتوح)' : ' ← ${friendlyDateTime(s.closedAt!)}'}',
              style: AppText.caption),
          if (_staffLine(s) != null) Text(_staffLine(s)!, style: AppText.caption),
          const SizedBox(height: AppSpace.x3),
          TotalsView(totals: totals, shift: s),
          if (drift != null) ...[
            const SizedBox(height: AppSpace.x3),
            AppCard(
              backgroundColor: AppColors.warning.withValues(alpha: 0.12),
              child: Text(
                '⚠️ فيه حركات اتغيّرت بعد إقفال الشيفت ده (إلغاء أو تسجيل بتاريخ سابق). '
                'الأرقام فوق هي اللقطة وقت الإقفال. الأرقام الحالية: داخل ${money(drift.cashIn)} · خارج ${money(drift.cashOut)}.',
                style: AppText.caption,
              ),
            ),
          ],
          if (s.note.isNotEmpty) ...[const SizedBox(height: AppSpace.x2), Text('ملاحظة: ${s.note}')],
        ]),
      ),
    );
  }

  String _names(List<AttendanceRef> l) => l.isEmpty ? '—' : l.map((r) => r.name).join('، ');

  // ───────────────────────── إعادة الفتح ─────────────────────────

  Future<bool> _confirmReopen(String title, String body) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('تراجع')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('فاهم، كمّل', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _reopenShift(Shift s) async {
    final why = ClosingService.reopenShiftBlockedReason(StorageService.shifts(), s);
    if (why != null) {
      _snack(why);
      return;
    }
    final hasDaily = StorageService.dailyClosings().any((d) => d.businessDate == s.businessDate);
    final ok = await _confirmReopen(
      'إعادة فتح ${s.name}؟',
      'اللقطة المحفوظة وقت الإقفال هتتبطّل، والشيفت يرجع مفتوح. الحركات المسجّلة فيه '
      'بتفضل، والقفل الجديد هيتحسب من السجلات من الأول (من غير عدّ مزدوج). '
      'اللقطة القديمة كاملة هتتحفظ في «سجل التصحيحات».'
      '${hasDaily ? '\nالإقفال اليومي لليوم ده هيبقى «قديم» تلقائيًا.' : ''}',
    );
    if (!ok || !mounted) return;
    final all = StorageService.shifts();
    final fresh = all.firstWhere((x) => x.id == s.id);
    final before = Shift.fromJson(fresh.toJson());
    final t = before.snapshot ?? const ShiftTotals();
    final done = await voidWithAudit(
      context,
      title: 'سبب إعادة فتح الشيفت',
      summary: '${s.name} — ${s.businessDate}',
      note: 'الشيفت هيرجع مفتوح، واللقطة القديمة (الأرقام والكاش المعدود) هتتحفظ كاملة في '
          '«سجل التصحيحات» مع السبب والوقت.',
      reasonLabel: 'سبب إعادة الفتح (مطلوب)',
      confirmLabel: 'أعد الفتح',
      failMessage: 'تعذّرت إعادة الفتح. مفيش حاجة اتغيّرت.',
      entry: (id, reason, at) => ClosingService.reopenShiftAudit(before,
          id: id,
          reason: reason,
          at: at,
          summary:
              'إقفال ${s.name} (${s.businessDate}) — صافي حركة الكاش ${money(t.netCashMovement)}'
              '${before.countedCash == null ? '' : ' · معدود ${money(before.countedCash!)}'}'),
      apply: () async => StorageService.saveShift(ClosingService.reopenShift(all, fresh)),
    );
    if (done && mounted) _snack('اتفتح ${s.name} تاني. اقفله لما تخلّص.');
  }

  Future<void> _reopenDay(DailyClosing d) async {
    final why = ClosingService.reopenDayBlockedReason(StorageService.shifts(), d);
    if (why != null) {
      _snack(why);
      return;
    }
    final ok = await _confirmReopen(
      'إعادة فتح يوم ${d.businessDate}؟',
      'التجميع اليومي هيتبطّل (والنسخة الكاملة منه هتتحفظ في «سجل التصحيحات»). '
      'الشيفتات نفسها هتفضل مقفولة بلقطاتها. تقدر تجمّع اليوم من جديد، أو تعيد فتح آخر شيفت.',
    );
    if (!ok || !mounted) return;
    final before = DailyClosing.fromJson(d.toJson());
    final done = await voidWithAudit(
      context,
      title: 'سبب إعادة فتح اليوم',
      summary: 'يوم ${d.businessDate} — ${d.shiftIds.length} شيفت',
      note: 'التجميع اليومي هيتشال، والنسخة الكاملة هتتحفظ في «سجل التصحيحات» مع السبب والوقت.',
      reasonLabel: 'سبب إعادة الفتح (مطلوب)',
      confirmLabel: 'أعد فتح اليوم',
      failMessage: 'تعذّرت إعادة الفتح. مفيش حاجة اتغيّرت.',
      entry: (id, reason, at) => ClosingService.reopenDayAudit(before,
          id: id,
          reason: reason,
          at: at,
          summary:
              'إقفال يومي ${d.businessDate} — صافي حركة الكاش ${money(before.totals.netCashMovement)}'),
      apply: () => StorageService.removeDailyClosing(d.id),
    );
    if (done && mounted) _snack('اتفتح يوم ${d.businessDate}. جمّعه تاني لما تحب.');
  }

  void _dailyDetail(DailyClosing d) {
    final shifts = ClosingService.shiftsOfDay(StorageService.shifts(), d.businessDate);
    final out = d.outsideShifts;
    final hasOutside = out.cashIn != 0 ||
        out.cashOut != 0 ||
        out.creditSales != 0 ||
        out.supplierPurchases != 0;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.x4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('الإقفال اليومي — ${d.businessDate}', style: Theme.of(context).textTheme.titleLarge),
          Text(
              'اتقفل ${friendlyDateTime(d.closedAt)}${d.updatedAt == null ? '' : ' · اتحدّث ${friendlyDateTime(d.updatedAt!)}'}',
              style: AppText.caption),
          const SizedBox(height: AppSpace.x3),
          Text('الشيفتات (${shifts.length})', style: AppText.label),
          for (final s in shifts)
            Card(
              margin: const EdgeInsets.only(bottom: AppSpace.x2),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: AppSpace.x3),
                title: Text(s.name),
                subtitle: Text(s.isClosed
                    ? '${money(s.snapshot?.netCashMovement ?? 0)} صافي حركة الكاش · مقفول'
                    : 'مفتوح'),
                childrenPadding: const EdgeInsets.fromLTRB(
                    AppSpace.x3, 0, AppSpace.x3, AppSpace.x3),
                children: [
                  if (s.isClosed)
                    TotalsView(totals: s.snapshot ?? const ShiftTotals(), shift: s)
                  else
                    TotalsView(totals: _live(s), shift: s),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: () => _shiftDetail(s),
                      child: const Text('عرض تفاصيل الوردية'),
                    ),
                  ),
                ],
              ),
            ),
          if (d.attendance != null) ...[
            const Divider(),
            Text('الحضور والغياب (وقت التجميع)', style: AppText.label),
            const SizedBox(height: AppSpace.x1),
            Text('حاضر (${d.attendance!.present.length}): ${_names(d.attendance!.present)}'),
            Text('غايب — مسجّل (${d.attendance!.absent.length}): ${_names(d.attendance!.absent)}'),
            Text(
                'لسه ما اتسجلش (${d.attendance!.unrecorded.length}): ${_names(d.attendance!.unrecorded)} — مش معتبرين غياب.',
                style: AppText.caption),
          ],
          const Divider(),
          Text('إجمالي اليوم (مجموع لقطات الشيفتات)', style: AppText.label),
          const SizedBox(height: AppSpace.x2),
          TotalsView(totals: d.totals),
          if (hasOutside) ...[
            const SizedBox(height: AppSpace.x3),
            AppCard(
              backgroundColor: AppColors.warning.withValues(alpha: 0.12),
              child: Text(
                'حركات وقعت خارج أي شيفت في اليوم ده (مش داخلة في الإجمالي فوق): '
                'داخل ${money(out.cashIn)} · خارج ${money(out.cashOut)} · بيع آجل ${money(out.creditSales)} · توريد بالأجل ${money(out.supplierPurchases)}.',
                style: AppText.caption,
              ),
            ),
          ],
        ]),
      ),
    );
  }

  // ───────────────────────── نماذج ─────────────────────────

  Future<void> _startShift() => showFormSheet<void>(context, StartShiftForm(dayStart: _dayStart));

  Future<void> _editDefinitions() async {
    await showFormSheet<bool>(context, const ShiftDefinitionsForm());
    if (mounted) setState(() {});
  }

  Future<void> _closeShift(Shift s) =>
      showFormSheet<void>(context, CloseShiftForm(shift: s, live: _live(s)));

  Future<void> _addEntry(Shift s, String kind) =>
      showFormSheet<void>(context, CashEntryForm(shift: s, kind: kind));

  Future<void> _editCashSales(Shift s) =>
      showFormSheet<void>(context, CashSalesForm(shift: s));

  // ───────────────────────── بناء ─────────────────────────

  Widget _openCard(Shift s) {
    final t = _live(s);
    return AppCard(
      elevated: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('شيفت مفتوح: ${s.name}', style: AppText.titleMedium),
        Text('بدأ ${friendlyDateTime(s.openedAt)} · اليوم التشغيلي ${s.businessDate}', style: AppText.caption),
        const SizedBox(height: AppSpace.x3),
        TotalsView(totals: t, shift: s),
        const SizedBox(height: AppSpace.x3),
        Wrap(spacing: AppSpace.x2, runSpacing: AppSpace.x2, children: [
          OutlinedButton(onPressed: () => _editCashSales(s), child: const Text('مبيعات الكاش')),
          OutlinedButton(onPressed: () => _addEntry(s, 'income'), child: const Text('+ دخل نقدي آخر')),
          OutlinedButton(onPressed: () => _addEntry(s, 'expense'), child: const Text('− مصروف نقدي')),
        ]),
        const SizedBox(height: AppSpace.x3),
        FilledButton.icon(
          onPressed: () => _closeShift(s),
          icon: const Icon(Icons.lock_outline),
          label: const Text('إقفال الشيفت'),
        ),
      ]),
    );
  }

  Widget _dayCard(String date, List<Shift> all, List<DailyClosing> dailies) {
    final shifts = ClosingService.shiftsOfDay(all, date);
    final daily = dailies.where((d) => d.businessDate == date).toList();
    final d = daily.isEmpty ? null : daily.first;
    final anyOpen = shifts.any((s) => !s.isClosed);
    final stale = d != null && ClosingService.isDailyStale(d, all, employees: _emps);
    final status = d == null
        ? (anyOpen ? 'فيه شيفت مفتوح' : 'شيفتات مقفولة — لسه ما اتجمّعش')
        : (stale ? 'الإقفال اليومي قديم (اتغيّرت الشيفتات أو الحضور/الغياب)' : 'تم الإقفال اليومي');
    final reopenable = shifts.where((s) => ClosingService.canReopenShift(all, s)).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.x3),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('يوم $date', style: AppText.titleMedium),
          Text(status,
              style: AppText.caption.copyWith(color: stale || anyOpen ? AppColors.warning : AppColors.success)),
          const SizedBox(height: AppSpace.x2),
          for (final s in shifts)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(s.isClosed ? Icons.lock_outline : Icons.lock_open, size: 18),
              title: Text(s.name),
              subtitle: Text(s.isClosed
                  ? 'صافي حركة الكاش ${money(s.snapshot?.netCashMovement ?? 0)}${s.variance(s.snapshot ?? const ShiftTotals()) == null ? '' : ' · الفرق ${money(s.variance(s.snapshot ?? const ShiftTotals())!)}'}'
                  : 'مفتوح'),
              trailing: s.isClosed &&
                      ClosingService.driftOf(s,
                              now: DateTime.now(), employees: _emps, suppliers: _sups, customers: _custs) !=
                          null
                  ? const Icon(Icons.warning_amber, color: AppColors.warning, size: 18)
                  : null,
              onTap: () => _shiftDetail(s),
            ),
          Wrap(spacing: AppSpace.x2, runSpacing: AppSpace.x2, children: [
            if (d != null) OutlinedButton(onPressed: () => _dailyDetail(d), child: const Text('عرض الإقفال اليومي')),
            if (reopenable.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => _reopenShift(reopenable.first),
                icon: const Icon(Icons.lock_open, size: 18),
                label: Text('إعادة فتح ${reopenable.first.name}'),
              ),
            if (d != null && ClosingService.canReopenDay(all, d))
              OutlinedButton.icon(
                onPressed: () => _reopenDay(d),
                icon: const Icon(Icons.event_busy, size: 18),
                label: const Text('إعادة فتح اليوم'),
              ),
            if (!anyOpen && shifts.isNotEmpty && (d == null || stale))
              FilledButton(
                onPressed: () => _consolidate(date, d),
                child: Text(d == null ? 'إقفال اليوم (اختياري)' : 'تحديث الإقفال اليومي'),
              ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final shifts = StorageService.shifts();
        final dailies = StorageService.dailyClosings();
        final open = ClosingService.openShiftOf(shifts);
        final dates = shifts.map((s) => s.businessDate).toSet().toList()..sort((a, b) => b.compareTo(a));
        return Scaffold(
          appBar: AppBar(title: const Text('إقفال الشيفت')),
          body: ListView(
            padding: const EdgeInsets.all(AppSpace.x4),
            children: [
              Text(
                'كل شيفت بيتقفل لوحده. «إقفال اليوم» اختياري وبيجمّع شيفتات نفس اليوم من غير ما يلغيها. '
                'الأرقام دي حركة كاش مسجّلة وأرصدة — مش صافي ربح.',
                style: AppText.caption,
              ),
              const SizedBox(height: AppSpace.x3),
              if (open != null)
                _openCard(open)
              else
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Text('مفيش شيفت مفتوح'),
                    const SizedBox(height: AppSpace.x2),
                    FilledButton.icon(
                      onPressed: _startShift,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('ابدأ شيفت'),
                    ),
                  ]),
                ),
              const SizedBox(height: AppSpace.x4),
              AppSectionHeader(title: 'الأيام والشيفتات'),
              if (dates.isEmpty)
                const AppEmptyState(
                    icon: Icons.point_of_sale, title: 'لسه ما فيش شيفتات', subtitle: 'ابدأ أول شيفت من فوق.')
              else
                for (final d in dates.take(30)) _dayCard(d, shifts, dailies),
              const SizedBox(height: AppSpace.x4),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('بداية اليوم التشغيلي'),
                subtitle: const Text('الحركات قبل الساعة دي بتتبع اليوم اللي فات (للشيفتات اللي بتعدّي نص الليل)'),
                trailing: OutlinedButton(
                  onPressed: open != null ? null : _pickDayStart,
                  child: Text(_dayStart.label),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('تعريف الشيفتات'),
                subtitle: const Text('عدد الشيفتات وأسماءها ومواعيدها — بتظهر كاختصارات عند «ابدأ شيفت»'),
                trailing: OutlinedButton(
                  key: const Key('shift-definitions-button'),
                  onPressed: _editDefinitions,
                  child: Text('${ShiftDefinitions.read().length} شيفت'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

