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
import '../services/shift_handover.dart';
import '../services/storage_service.dart';
import '../services/cafe_profile_service.dart';
import '../services/closing_receipt.dart';
import 'closing_receipt_screen.dart';
import 'form_sheet.dart';
import 'shift_definitions_form.dart';
import 'void_dialog.dart';
import 'receivables_screen.dart' show parseMoney;

String _m(double v) => money(v);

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
                'الأرقام فوق هي اللقطة وقت الإقفال. الأرقام الحالية: داخل ${_m(drift.cashIn)} · خارج ${_m(drift.cashOut)}.',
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
              'إقفال ${s.name} (${s.businessDate}) — صافي حركة الكاش ${_m(t.netCashMovement)}'
              '${before.countedCash == null ? '' : ' · معدود ${_m(before.countedCash!)}'}'),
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
              'إقفال يومي ${d.businessDate} — صافي حركة الكاش ${_m(before.totals.netCashMovement)}'),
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
                    ? '${_m(s.snapshot?.netCashMovement ?? 0)} صافي حركة الكاش · مقفول'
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
                'داخل ${_m(out.cashIn)} · خارج ${_m(out.cashOut)} · بيع آجل ${_m(out.creditSales)} · توريد بالأجل ${_m(out.supplierPurchases)}.',
                style: AppText.caption,
              ),
            ),
          ],
        ]),
      ),
    );
  }

  // ───────────────────────── نماذج ─────────────────────────

  Future<void> _startShift() => showFormSheet<void>(context, _StartForm(dayStart: _dayStart));

  Future<void> _editDefinitions() async {
    await showFormSheet<bool>(context, const ShiftDefinitionsForm());
    if (mounted) setState(() {});
  }

  Future<void> _closeShift(Shift s) =>
      showFormSheet<void>(context, _CloseForm(shift: s, live: _live(s)));

  Future<void> _addEntry(Shift s, String kind) =>
      showFormSheet<void>(context, _EntryForm(shift: s, kind: kind));

  Future<void> _editCashSales(Shift s) =>
      showFormSheet<void>(context, _CashSalesForm(shift: s));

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
                  ? 'صافي حركة الكاش ${_m(s.snapshot?.netCashMovement ?? 0)}${s.variance(s.snapshot ?? const ShiftTotals()) == null ? '' : ' · الفرق ${_m(s.variance(s.snapshot ?? const ShiftTotals())!)}'}'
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

/// عرض أرقام فترة: حركة الكاش (داخل/خارج) منفصلة عن الأرصدة (مش كاش).
class TotalsView extends StatelessWidget {
  final ShiftTotals totals;
  final Shift? shift;
  const TotalsView({super.key, required this.totals, this.shift});

  Widget _line(String label, double v, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(label, style: bold ? AppText.label : AppText.body.copyWith(fontSize: 14))),
          Text(_m(v),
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

class _StartForm extends StatefulWidget {
  final DayStart dayStart;
  const _StartForm({required this.dayStart});
  @override
  State<_StartForm> createState() => _StartFormState();
}

class _StartFormState extends State<_StartForm> {
  late final List<ShiftDefinition> _defs = ShiftDefinitions.read();
  late final TextEditingController _name;
  late final TextEditingController _cash;
  final String _id = const Uuid().v4();
  late final _people = StorageService.employees().where((e) => !e.archived).toList();
  final Set<String> _staff = {};
  String? _custodian;
  late int? _plannedStart = _defs.first.startMinute;
  late int? _plannedEnd = _defs.first.endMinute;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: _defs.first.name);
    final s = ClosingService.suggestedOpeningCash(StorageService.shifts());
    _cash = TextEditingController(text: s == 0 ? '' : s.toStringAsFixed(s == s.roundToDouble() ? 0 : 2));
  }

  @override
  void dispose() {
    _name.dispose();
    _cash.dispose();
    super.dispose();
  }

  String _fmt(int minutes) => formatDayStart(minutes ~/ 60, minutes % 60);

  /// «اتقفل على X وبتفتح بـ Y (فرق Z)» — بيتحدّث مع الكتابة. null لو مفيش شيفت
  /// سابق أو الرقم مش صالح (الخطأ بيظهر عند الحفظ).
  String? _handoverLine() {
    final txt = _cash.text.trim();
    final v = txt.isEmpty ? 0.0 : parseMoney(txt);
    if (v == null) return null;
    return ClosingService.openingHandoverLine(StorageService.shifts(), v, fmt: _m);
  }

  Future<void> _pickPlanned(bool isStart) async {
    final cur = (isStart ? _plannedStart : _plannedEnd) ?? (isStart ? 8 * 60 : 16 * 60);
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60),
      helpText: isStart ? 'ميعاد بداية الشيفت (مخطط)' : 'ميعاد نهاية الشيفت (مخطط)',
      initialEntryMode: TimePickerEntryMode.input,
    );
    if (t == null || !mounted) return;
    setState(() {
      if (isStart) {
        _plannedStart = t.hour * 60 + t.minute;
      } else {
        _plannedEnd = t.hour * 60 + t.minute;
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final cash = _cash.text.trim().isEmpty ? 0.0 : parseMoney(_cash.text);
    if (cash == null || cash < 0) {
      setState(() => _error = 'اكتب الكاش الافتتاحي أرقام فقط (أو سيبه فاضي = صفر).');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final s = ClosingService.startShift(StorageService.shifts(),
          id: _id,
          name: _name.text,
          openingCash: cash,
          now: DateTime.now(),
          startHour: widget.dayStart.hour,
          startMinute: widget.dayStart.minute,
          participantIds: _staff.toList(),
          custodianId: _custodian,
          plannedStartMinute: _plannedStart,
          plannedEndMinute: _plannedEnd);
      await StorageService.saveShift(s);
      if (mounted) Navigator.pop(context);
    } on ClosingException catch (e) {
      setState(() {
        _error = e.message;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => FormSheet(
        title: 'ابدأ شيفت',
        error: _error,
        saving: _saving,
        onSave: _save,
        saveLabel: 'ابدأ',
        children: [
          Wrap(spacing: AppSpace.x2, children: [
            for (final d in _defs)
              ActionChip(
                label: Text(d.name),
                // الاختصار بيحط الاسم ومواعيد التعريف (ولو التعريف من غير مواعيد بيفضّيها).
                onPressed: () => setState(() {
                  _name.text = d.name;
                  _plannedStart = d.startMinute;
                  _plannedEnd = d.endMinute;
                }),
              ),
          ]),
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'اسم الشيفت')),
          TextField(
              controller: _cash,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'الكاش الافتتاحي في الدرج (جنيه)')),
          if (_handoverLine() != null) Text(_handoverLine()!, style: AppText.caption),
          if (_people.isNotEmpty) ...[
            Text('الموظفين المشاركين (اختياري)', style: AppText.label),
            Wrap(spacing: AppSpace.x2, children: [
              for (final e in _people)
                FilterChip(
                  label: Text(e.name),
                  selected: _staff.contains(e.id),
                  onSelected: (v) => setState(() {
                    if (v) {
                      _staff.add(e.id);
                    } else {
                      _staff.remove(e.id);
                      if (_custodian == e.id) _custodian = null;
                    }
                  }),
                ),
            ]),
            Text('مسؤول العهدة (اختياري)', style: AppText.label),
            Wrap(spacing: AppSpace.x2, children: [
              for (final e in _people)
                ChoiceChip(
                  label: Text(e.name),
                  selected: _custodian == e.id,
                  onSelected: (v) => setState(() {
                    if (v) {
                      _custodian = e.id;
                      _staff.add(e.id);
                    } else {
                      _custodian = null;
                    }
                  }),
                ),
            ]),
          ],
          Text('مواعيد الشيفت المخططة (اختياري)', style: AppText.label),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _pickPlanned(true),
                child: Text(_plannedStart == null ? 'بداية مخططة' : 'من ${_fmt(_plannedStart!)}'),
              ),
            ),
            const SizedBox(width: AppSpace.x2),
            Expanded(
              child: OutlinedButton(
                onPressed: () => _pickPlanned(false),
                child: Text(_plannedEnd == null ? 'نهاية مخططة' : 'إلى ${_fmt(_plannedEnd!)}'),
              ),
            ),
          ]),
          if (_plannedStart != null || _plannedEnd != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => setState(() {
                  _plannedStart = null;
                  _plannedEnd = null;
                }),
                child: const Text('مسح المواعيد'),
              ),
            ),
        ],
      );
}

class _CloseForm extends StatefulWidget {
  final Shift shift;
  final ShiftTotals live;
  const _CloseForm({required this.shift, required this.live});
  @override
  State<_CloseForm> createState() => _CloseFormState();
}

class _CloseFormState extends State<_CloseForm> {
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
        Text('الكاش المتوقع في الدرج: ${_m(expected)}'),
        TextField(
            controller: _counted,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'الكاش المعدود فعليًا')),
        if (diff != null)
          Text(
            needsNote
                ? '${diff > 0 ? 'زيادة' : 'عجز'} ${_m(diff.abs())} — اكتب السبب تحت'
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
                _row('كاش داخل', _m(h.cashIn), color: AppColors.success),
                _row('كاش خارج', _m(h.cashOut), color: AppColors.danger),
                _row('المتوقع في الدرج', _m(h.expected), bold: true),
                if (h.counted != null) _row('المعدود فعليًا', _m(h.counted!)),
                if (v != null)
                  _row(
                      h.balanced ? 'الفرق' : (v > 0 ? 'الفرق (زيادة)' : 'الفرق (عجز)'),
                      h.balanced ? 'مفيش فرق ✓' : _m(v.abs()),
                      bold: true,
                      color: h.balanced ? AppColors.success : AppColors.warning),
                const Divider(),
                Text('الحسابات', style: AppText.caption),
                _row('لك برّه (عملاء)', _m(h.receivables)),
                _row('عليك (موردين)', _m(h.suppliersDue)),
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

class _EntryForm extends StatefulWidget {
  final Shift shift;
  final String kind;
  const _EntryForm({required this.shift, required this.kind});
  @override
  State<_EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<_EntryForm> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final String _id = const Uuid().v4();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final v = parseMoney(_amount.text);
    if (v == null || v <= 0) {
      setState(() => _error = 'اكتب المبلغ أرقام فقط وأكبر من صفر.');
      return;
    }
    setState(() => _saving = true);
    final s = StorageService.shifts().firstWhere((x) => x.id == widget.shift.id);
    if (s.isClosed) {
      setState(() {
        _error = 'الشيفت اتقفل.';
        _saving = false;
      });
      return;
    }
    if (!s.entries.any((e) => e.id == _id)) {
      s.entries.add(CashEntry(
          id: _id, kind: widget.kind, amount: v, note: _note.text.trim(), date: DateTime.now()));
      await StorageService.saveShift(s);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => FormSheet(
        title: widget.kind == 'income' ? 'دخل نقدي آخر' : 'مصروف نقدي (تشغيل)',
        error: _error,
        saving: _saving,
        onSave: _save,
        children: [
          TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'المبلغ (جنيه)')),
          TextField(controller: _note, decoration: const InputDecoration(labelText: 'بيان (مثلًا: ثلج)')),
        ],
      );
}

class _CashSalesForm extends StatefulWidget {
  final Shift shift;
  const _CashSalesForm({required this.shift});
  @override
  State<_CashSalesForm> createState() => _CashSalesFormState();
}

class _CashSalesFormState extends State<_CashSalesForm> {
  late final TextEditingController _v;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = widget.shift.cashSales;
    _v = TextEditingController(text: c == 0 ? '' : c.toStringAsFixed(c == c.roundToDouble() ? 0 : 2));
  }

  @override
  void dispose() {
    _v.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final v = _v.text.trim().isEmpty ? 0.0 : parseMoney(_v.text);
    if (v == null || v < 0) {
      setState(() => _error = 'اكتب المبلغ أرقام فقط.');
      return;
    }
    final s = StorageService.shifts().firstWhere((x) => x.id == widget.shift.id);
    if (s.isClosed) {
      setState(() => _error = 'الشيفت اتقفل.');
      return;
    }
    s.cashSales = v;
    await StorageService.saveShift(s);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => FormSheet(
        title: 'مبيعات الكاش للشيفت',
        error: _error,
        onSave: _save,
        children: [
          const Text('إجمالي اللي اتباع كاش في الشيفت ده (مفيش كاشير في التطبيق، فبتدخله إنت). بيتحدّث لحد الإقفال.',
              style: TextStyle(fontSize: 12)),
          TextField(
              controller: _v,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'إجمالي مبيعات الكاش (جنيه)')),
        ],
      );
}

/// أنواع الإدخال على الشيفت المفتوح اللي «الإجراء السريع» بيفتحها.
enum ShiftQuickEntry { cashSales, income, expense }

/// يفتح **نفس** نموذج الإدخال الموجود في شاشة الشيفت للشيفت المفتوح حاليًا.
/// يرجّع false من غير ما يفتح ولا يسجّل حاجة لو مفيش شيفت مفتوح (الحركات دي
/// بتتسجّل على شيفت بس؛ ماتغيّرش).
bool openShiftEntryForm(BuildContext context, ShiftQuickEntry kind) {
  final open = ClosingService.openShiftOf(StorageService.shifts());
  if (open == null) return false;
  final Widget form;
  switch (kind) {
    case ShiftQuickEntry.cashSales:
      form = _CashSalesForm(shift: open);
      break;
    case ShiftQuickEntry.income:
      form = _EntryForm(shift: open, kind: 'income');
      break;
    case ShiftQuickEntry.expense:
      form = _EntryForm(shift: open, kind: 'expense');
      break;
  }
  showFormSheet<void>(context, form);
  return true;
}

/// يفتح نموذج «فتح شيفت» الموجود (نفس اللي في شاشة الشيفتات).
void openStartShiftForm(BuildContext context) {
  showFormSheet<void>(context, _StartForm(dayStart: DayStartPrefs.read()));
}

/// يفتح نموذج «إقفال الشيفت» الموجود للشيفت المفتوح. false لو مفيش شيفت مفتوح.
bool openCloseShiftForm(BuildContext context) {
  final open = ClosingService.openShiftOf(StorageService.shifts());
  if (open == null) return false;
  final live = ClosingService.totalsOfShift(open,
      now: DateTime.now(),
      employees: StorageService.employees(),
      suppliers: StorageService.suppliers(),
      customers: StorageService.customers());
  showFormSheet<void>(context, _CloseForm(shift: open, live: live));
  return true;
}
