import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../design/app_theme.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../models/shortage.dart';
import '../services/app_error_service.dart';
import '../services/app_state.dart';
import '../services/cafe_profile_service.dart';
import '../services/storage_service.dart';
import '../services/supplier_orders.dart';

List<SupplierOrderGroup> _currentGroups() => SupplierOrders.group(
      StorageService.shortages(),
      suppliers: StorageService.suppliers(),
    );

/// «وصّي الموردين» — النواقص القائمة متجمّعة حسب المورد. من هنا تفتح معاينة
/// رسالة كل مورد. مفيش حاجة بتتبعت أو بتتغيّر من الشاشة دي.
class SupplierOrdersScreen extends StatelessWidget {
  const SupplierOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final groups = _currentGroups();
        return Scaffold(
          appBar: AppBar(title: const Text('وصّي الموردين')),
          body: ListView(
            padding: const EdgeInsets.all(AppSpace.x4),
            children: [
              Text(
                'رسالة جاهزة لكل مورد من النواقص اللي لسه مطلوبة. بتشوفها الأول، '
                'ومفيش حاجة بتتبعت لوحدها، ومبتلمسش حسابات الموردين أو الفلوس.',
                style: AppText.caption,
              ),
              const SizedBox(height: AppSpace.x3),
              if (groups.isEmpty)
                const AppEmptyState(
                  icon: Icons.local_shipping_outlined,
                  title: 'مفيش نواقص تتوصّى',
                  subtitle: 'كل النواقص اتشترت أو اتلغت، أو لسه ما سجلتش نواقص.',
                )
              else
                for (final g in groups) _groupCard(context, g),
            ],
          ),
        );
      },
    );
  }

  Widget _groupCard(BuildContext context, SupplierOrderGroup g) {
    final pending = g.pendingItems.length;
    final ordered = g.orderedItems.length;
    final counts = <String>[
      if (pending > 0) '$pending مطلوب',
      if (ordered > 0) '$ordered تم الطلب',
    ].join(' · ');
    if (!g.hasSupplier) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.x3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.help_outline, color: AppColors.warning),
                const SizedBox(width: AppSpace.x2),
                Expanded(
                    child: Text('بدون مورد',
                        style: AppText.body.copyWith(fontWeight: FontWeight.w700))),
              ]),
              const SizedBox(height: AppSpace.x2),
              Text(counts),
              Text(g.items.map((x) => x.item).join('، ')),
              const SizedBox(height: AppSpace.x1),
              Text('حدّد مورد من «تعديل» في النواقص عشان تجهّز رسالة ليه.',
                  style: AppText.caption),
            ],
          ),
        ),
      );
    }
    return Card(
      child: ListTile(
        key: ValueKey('order-group-${g.key}'),
        leading: const Icon(Icons.local_shipping_outlined, color: AppColors.warning),
        title: Text(g.supplierName),
        subtitle: Text('$counts\n${g.items.map((x) => x.item).join('، ')}',
            maxLines: 3, overflow: TextOverflow.ellipsis),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_left),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => SupplierOrderPreviewScreen(groupKey: g.key),
        )),
      ),
    );
  }
}

/// معاينة رسالة مورد واحد: اختيار الأصناف ← نص الرسالة ← مشاركة/نسخ ←
/// «تم الطلب» (بعد تأكيد).
class SupplierOrderPreviewScreen extends StatefulWidget {
  final String groupKey;
  const SupplierOrderPreviewScreen({super.key, required this.groupKey});

  @override
  State<SupplierOrderPreviewScreen> createState() => _SupplierOrderPreviewScreenState();
}

class _SupplierOrderPreviewScreenState extends State<SupplierOrderPreviewScreen> {
  /// الأصناف المختارة للرسالة. null = لسه ما اتحددش (الافتراضي: كل «مطلوب»).
  Set<String>? _selected;
  bool _busy = false;

  SupplierOrderGroup? _group() {
    for (final g in _currentGroups()) {
      if (g.key == widget.groupKey) return g;
    }
    return null;
  }

  Set<String> _selectionFor(SupplierOrderGroup g) {
    final ids = g.items.map((x) => x.id).toSet();
    final sel = _selected ?? g.pendingItems.map((x) => x.id).toSet();
    return sel.intersection(ids);
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  String _text(SupplierOrderGroup g, List<ShortageItem> chosen) => SupplierOrders.renderText(
        supplierName: g.supplierName,
        items: chosen,
        now: DateTime.now(),
        businessName: CafeProfileService.name,
      );

  Future<void> _share(String text, String supplier) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await SharePlus.instance.share(ShareParams(text: text, subject: 'طلب من $supplier'));
    } catch (e, stack) {
      AppErrorService.log('supplierOrder.share', e, stack);
      _snack('تعذّرت المشاركة. جرّب «نسخ النص».');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    _snack('اتنسخ النص. تقدر تلصقه في واتساب.');
  }

  Future<void> _confirmOrdered(SupplierOrderGroup g, List<ShortageItem> chosen) async {
    if (_busy) return;
    final toMark = chosen.where((x) => x.status == ShortageItem.pending).toList();
    if (toMark.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد «تم الطلب»'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('هتتعلّم الأصناف دي «تم الطلب» عند ${g.supplierName}:'),
              const SizedBox(height: AppSpace.x2),
              for (final x in toMark) Text('• ${SupplierOrders.itemLine(x)}'),
              const SizedBox(height: AppSpace.x2),
              Text('مبيتغيّرش أي رصيد أو حساب.', style: AppText.caption),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لأ')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('أيوه، تم الطلب')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final changed =
          SupplierOrders.markOrdered(toMark, DateTime.now(), supplierName: g.supplierName);
      for (final x in changed) {
        await StorageService.saveShortage(x);
      }
      _selected = _selectionFor(g)..removeAll(changed.map((x) => x.id));
      _snack('اتسجّل «تم الطلب» لـ ${changed.length} صنف.');
    } catch (e, stack) {
      AppErrorService.log('supplierOrder.markOrdered', e, stack);
      _snack('تعذّر حفظ «تم الطلب». حاول تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final g = _group();
        if (g == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('رسالة المورد')),
            body: const AppEmptyState(
              icon: Icons.local_shipping_outlined,
              title: 'مفيش نواقص قائمة للمورد ده',
              subtitle: 'كل أصنافه اتشترت أو اتلغت.',
            ),
          );
        }
        final sel = _selectionFor(g);
        final chosen = g.items.where((x) => sel.contains(x.id)).toList();
        final hasChosen = chosen.isNotEmpty;
        final canMark = chosen.any((x) => x.status == ShortageItem.pending);
        final text = hasChosen ? _text(g, chosen) : '';
        return Scaffold(
          appBar: AppBar(title: Text('رسالة ${g.supplierName}')),
          body: ListView(
            padding: const EdgeInsets.all(AppSpace.x4),
            children: [
              Text('الأصناف في الرسالة', style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: AppSpace.x2),
              for (final x in g.items)
                CheckboxListTile(
                  key: ValueKey('order-item-${x.id}'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: sel.contains(x.id),
                  onChanged: _busy
                      ? null
                      : (v) => setState(() {
                            final next = Set<String>.from(sel);
                            if (v == true) {
                              next.add(x.id);
                            } else {
                              next.remove(x.id);
                            }
                            _selected = next;
                          }),
                  title: Text(SupplierOrders.itemLine(x)),
                  subtitle: x.status == ShortageItem.ordered
                      ? const Text('اتطلب قبل كده — علّم عليه لو عايز تفكّره بيه')
                      : null,
                ),
              const SizedBox(height: AppSpace.x3),
              Text('نص الرسالة', style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: AppSpace.x2),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.x3),
                  child: hasChosen
                      ? SelectableText(text, key: const ValueKey('order-text'))
                      : Text('اختار صنف واحد على الأقل.', style: AppText.caption),
                ),
              ),
              const SizedBox(height: AppSpace.x3),
              FilledButton.icon(
                onPressed: (_busy || !hasChosen) ? null : () => _share(text, g.supplierName),
                icon: const Icon(Icons.share_outlined),
                label: const Text('مشاركة'),
              ),
              const SizedBox(height: AppSpace.x2),
              OutlinedButton.icon(
                onPressed: (_busy || !hasChosen) ? null : () => _copy(text),
                icon: const Icon(Icons.copy_outlined),
                label: const Text('نسخ النص'),
              ),
              const SizedBox(height: AppSpace.x4),
              Text(
                'بعد ما تبعت الرسالة اضغط «تم الطلب». مبيتغيّرش حاجة لوحده.',
                style: AppText.caption,
              ),
              const SizedBox(height: AppSpace.x2),
              FilledButton.tonalIcon(
                onPressed: (_busy || !canMark) ? null : () => _confirmOrdered(g, chosen),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('تم الطلب'),
              ),
            ],
          ),
        );
      },
    );
  }
}
