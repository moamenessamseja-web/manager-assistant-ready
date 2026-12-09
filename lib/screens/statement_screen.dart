import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../design/app_theme.dart';
import '../design/format.dart';
import '../design/tokens.dart';
import '../design/semantic.dart';
import '../design/widgets.dart';
import '../services/app_error_service.dart';
import '../services/cafe_profile_service.dart';
import '../services/statement_service.dart';

enum _Preset { month, lastMonth, last30, all, custom }

/// كشف حساب مورد أو عميل: اختيار الفترة ← معاينة ← مشاركة (واتساب من قائمة المشاركة).
/// النص اللي بيتبعت هو نفس النص المعروض في «نص الرسالة» تحت — مفيش حاجة بتتبعت
/// من غير ما تتشاف الأول.
class StatementScreen extends StatefulWidget {
  final String title;
  final AccountStatement Function(DateTime from, DateTime to) build;

  const StatementScreen({super.key, required this.title, required this.build});

  @override
  State<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<StatementScreen> {
  _Preset _preset = _Preset.month;
  late DateTime _from;
  late DateTime _to;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final r = StatementService.thisMonth(DateTime.now());
    _from = r.from;
    _to = r.to;
  }

  void _choose(_Preset p) {
    final now = DateTime.now();
    final r = switch (p) {
      _Preset.month => StatementService.thisMonth(now),
      _Preset.lastMonth => StatementService.lastMonth(now),
      _Preset.last30 => StatementService.last30Days(now),
      _Preset.all => StatementService.allTime(now),
      _Preset.custom => (from: _from, to: _to),
    };
    setState(() {
      _preset = p;
      _from = r.from;
      _to = r.to;
    });
  }

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: DateTimeRange(start: _from, end: _to),
    );
    if (r == null) return;
    setState(() {
      _preset = _Preset.custom;
      _from = r.start;
      _to = r.end;
    });
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _share(AccountStatement st) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await SharePlus.instance.share(ShareParams(
        text: StatementService.renderText(st, businessName: CafeProfileService.name),
        subject: 'كشف حساب ${st.partyName}',
      ));
    } catch (e, stack) {
      AppErrorService.log('statement.share', e, stack);
      _snack('تعذّرت المشاركة. جرّب «نسخ النص».');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy(AccountStatement st) async {
    await Clipboard.setData(ClipboardData(
        text: StatementService.renderText(st, businessName: CafeProfileService.name)));
    _snack('اتنسخ النص. تقدر تلصقه في واتساب.');
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.build(_from, _to);
    final text = StatementService.renderText(st, businessName: CafeProfileService.name);
    final settled = st.isSettled;
    final positive = st.closing > 0;
    // رصيد موجب = على العميل لنا (لك برّه) / على المورد علينا (عليك).
    final sem = settled
        ? AppSemantic.of(AppMeaning.settled)
        : AppSemantic.of(positive == st.isSupplier
            ? AppMeaning.weOwe
            : AppMeaning.owedToUs);
    final color = sem.color;
    final icon = sem.icon;
    final desc = _closingDescription(st);

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.x4),
        children: [
          Text('الفترة', style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.x2),
          Wrap(
            spacing: AppSpace.x2,
            runSpacing: AppSpace.x2,
            children: [
              _chip('هذا الشهر', _Preset.month),
              _chip('الشهر الماضي', _Preset.lastMonth),
              _chip('آخر 30 يوم', _Preset.last30),
              _chip('كل الفترة', _Preset.all),
              ChoiceChip(
                label: const Text('فترة محددة…'),
                selected: _preset == _Preset.custom,
                onSelected: (_) => _pickCustom(),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x2),
          Text(
            'من ${StatementService.shortDate(_from)} إلى ${StatementService.shortDate(_to)}',
            style: AppText.caption,
          ),
          const SizedBox(height: AppSpace.x4),
          Text('معاينة قبل المشاركة',
              style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.x2),
          AppCard(
            elevated: true,
            padding: const EdgeInsets.all(AppSpace.x4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (CafeProfileService.hasCustomName)
                  Text(CafeProfileService.name,
                      style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
                Text(st.isSupplier ? 'كشف حساب مورد' : 'كشف حساب عميل',
                    style: AppText.h2.copyWith(fontSize: 20)),
                const SizedBox(height: AppSpace.x2),
                _kv(st.isSupplier ? 'المورد' : 'العميل', st.partyName),
                _kv('الفترة',
                    'من ${StatementService.shortDate(st.from)} إلى ${StatementService.shortDate(st.to)}'),
                _kv('تاريخ إصدار الكشف', StatementService.shortDate(st.issuedAt)),
                const Divider(height: AppSpace.x6),
                if (st.opening.abs() >= 0.005)
                  _kv(StatementService.openingLabel(st), money(st.opening.abs())),
                _kv(st.isSupplier ? 'إجمالي التوريدات' : 'إجمالي المبيعات الآجلة',
                    money(st.totalCharges)),
                _kv('إجمالي المدفوعات', money(st.totalPayments)),
                const SizedBox(height: AppSpace.x3),
                AppNetCard(
                  title: 'الرصيد المتبقي',
                  value: money(st.closing.abs()),
                  description: desc,
                  icon: icon,
                  color: color,
                ),
                if (st.rows.isNotEmpty) ...[
                  const Divider(height: AppSpace.x6),
                  Text('الحركات (${st.rows.length})',
                      style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: AppSpace.x2),
                  for (final r in st.rows)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.label, style: AppText.body.copyWith(fontSize: 14)),
                                Text(StatementService.shortDate(r.date),
                                    style: AppText.caption),
                              ],
                            ),
                          ),
                          Text(
                            r.charge > 0 ? '+ ${money(r.charge)}' : '− ${money(r.payment)}',
                            style: AppText.body.copyWith(
                                fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                ] else ...[
                  const Divider(height: AppSpace.x6),
                  Text('مفيش حركات في الفترة دي.', style: AppText.bodyMuted),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpace.x3),
          ExpansionTile(
            title: const Text('نص الرسالة اللي هيتبعت'),
            childrenPadding: const EdgeInsets.all(AppSpace.x3),
            children: [Align(alignment: AlignmentDirectional.centerStart, child: SelectableText(text))],
          ),
          const SizedBox(height: AppSpace.x3),
          FilledButton.icon(
            onPressed: _busy ? null : () => _share(st),
            icon: const Icon(Icons.share_outlined),
            label: const Text('مشاركة (واتساب من القائمة)'),
          ),
          const SizedBox(height: AppSpace.x2),
          OutlinedButton.icon(
            onPressed: () => _copy(st),
            icon: const Icon(Icons.copy_outlined),
            label: const Text('نسخ النص'),
          ),
          const SizedBox(height: AppSpace.x8),
        ],
      ),
    );
  }

  /// وصف الرصيد بالكلمات من وجهة نظر صاحب التطبيق (مش المستلم).
  static String _closingDescription(AccountStatement st) {
    if (st.isSettled) return 'الحساب مسدّد — مفيش رصيد متبقي';
    if (st.isSupplier) {
      return st.closing > 0 ? 'ده اللي علينا للمورد' : 'دفعنا زيادة — رصيد لنا عند المورد';
    }
    return st.closing > 0 ? 'ده اللي على العميل لنا' : 'العميل دفع زيادة — رصيد لصالحه';
  }

  Widget _chip(String label, _Preset p) => ChoiceChip(
        label: Text(label),
        selected: _preset == p,
        onSelected: (_) => _choose(p),
      );

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(k, style: AppText.bodyMuted)),
            const SizedBox(width: AppSpace.x3),
            Flexible(
              child: Text(v,
                  textAlign: TextAlign.end,
                  style: AppText.body.copyWith(fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}
