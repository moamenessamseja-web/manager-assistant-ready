import '../models/shortage.dart';
import '../models/supplier.dart';

/// نواقص قائمة (مطلوب / تم الطلب) تخص مورد واحد، أو مجموعة «بدون مورد».
class SupplierOrderGroup {
  /// مفتاح ثابت للمجموعة: معرّف المورد، أو `name:<الاسم>` لو الاسم متسجّل من
  /// غير معرّف، أو فاضي لمجموعة «بدون مورد».
  final String key;
  final String supplierName;
  final List<ShortageItem> items;

  const SupplierOrderGroup({
    required this.key,
    required this.supplierName,
    required this.items,
  });

  bool get hasSupplier => key.isNotEmpty;

  /// الأصناف اللي لسه ما اتطلبتش (دي اللي بتدخل الرسالة افتراضيًا).
  List<ShortageItem> get pendingItems =>
      items.where((x) => x.status == ShortageItem.pending).toList();

  /// الأصناف اللي اتعلّم عليها «تم الطلب» قبل كده.
  List<ShortageItem> get orderedItems =>
      items.where((x) => x.status == ShortageItem.ordered).toList();
}

/// «وصّي الموردين» — تجميع النواقص القائمة حسب المورد، ورسالة طلب جاهزة،
/// وتعليم «تم الطلب». منطق بحت: مفيش تخزين ولا واجهة هنا، ومفيش أي أثر على
/// حسابات الموردين أو الفلوس (الحالة بس بتتغيّر من مطلوب إلى تم الطلب).
class SupplierOrders {
  SupplierOrders._();

  /// بيجمّع النواقص القائمة فقط (مطلوب + تم الطلب). المورد المربوط بمعرّف بيتعرض
  /// باسمه الحالي، ولو المورد اتمسح بيتعرض بالاسم المحفوظ مع النقص.
  /// المجموعات مرتبة بالاسم، و«بدون مورد» آخر واحدة (ومش بتظهر لو فاضية).
  static List<SupplierOrderGroup> group(
    List<ShortageItem> shortages, {
    List<Supplier> suppliers = const [],
  }) {
    final currentName = <String, String>{
      for (final s in suppliers) s.id: s.name,
    };
    final names = <String, String>{};
    final buckets = <String, List<ShortageItem>>{};
    for (final x in shortages) {
      if (!x.isOutstanding) continue;
      final storedName = x.supplierName.trim();
      String key;
      String name;
      if (x.supplierId.isNotEmpty) {
        key = x.supplierId;
        final live = currentName[x.supplierId];
        name = (live != null && live.trim().isNotEmpty) ? live.trim() : storedName;
      } else if (storedName.isNotEmpty) {
        key = 'name:$storedName';
        name = storedName;
      } else {
        key = '';
        name = '';
      }
      names[key] = name;
      buckets.putIfAbsent(key, () => <ShortageItem>[]).add(x);
    }
    final withSupplier = buckets.keys.where((k) => k.isNotEmpty).toList()
      ..sort((a, b) => (names[a] ?? '').compareTo(names[b] ?? ''));
    final keys = [...withSupplier, if (buckets.containsKey('')) ''];
    return [
      for (final k in keys)
        SupplierOrderGroup(
          key: k,
          supplierName: names[k] ?? '',
          items: (buckets[k]!..sort((a, b) => a.createdAt.compareTo(b.createdAt))),
        ),
    ];
  }

  static String _date(DateTime d) => '${d.day}/${d.month}/${d.year}';

  /// سطر الصنف في الرسالة: «بن — 5 كيلو (ملاحظة)».
  static String itemLine(ShortageItem x) {
    final b = StringBuffer(x.item.trim());
    final q = x.quantityLabel;
    if (q.isNotEmpty) b.write(' — $q');
    final n = x.note.trim();
    if (n.isNotEmpty) b.write(' ($n)');
    return b.toString();
  }

  /// نص الرسالة اللي بيتعرض في المعاينة وبيتشارك هو هو بالظبط.
  static String renderText({
    required String supplierName,
    required List<ShortageItem> items,
    required DateTime now,
    String businessName = '',
  }) {
    final b = StringBuffer();
    b.writeln('السلام عليكم يا $supplierName');
    b.writeln('محتاجين من حضرتك الأصناف دي:');
    b.writeln();
    for (var i = 0; i < items.length; i++) {
      b.writeln('${i + 1}. ${itemLine(items[i])}');
    }
    b.writeln();
    b.writeln('التاريخ: ${_date(now)}');
    if (businessName.trim().isNotEmpty) b.writeln('من: ${businessName.trim()}');
    b.write('شكرًا');
    return b.toString();
  }

  /// بيعلّم الأصناف «مطلوب» فقط بـ«تم الطلب» (مع سطر في التاريخ) وبيرجّع
  /// اللي اتغيّر عشان الشاشة تحفظه. الأصناف في أي حالة تانية بتتساب زي ما هي.
  /// مفيش أي لمس لحسابات الموردين.
  static List<ShortageItem> markOrdered(
    List<ShortageItem> items,
    DateTime now, {
    String supplierName = '',
  }) {
    final changed = <ShortageItem>[];
    for (final x in items) {
      if (x.status != ShortageItem.pending) continue;
      final note = supplierName.trim().isEmpty ? '' : 'طلب لـ ${supplierName.trim()}';
      x.setStatus(ShortageItem.ordered, now, note: note);
      changed.add(x);
    }
    return changed;
  }
}
