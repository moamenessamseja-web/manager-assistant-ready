part of '../assistant_controller.dart';

// أوامر الموردين: إضافة، توريد، استلام، دفعات.
// نقل حرفي من assistant_controller.dart (المرحلة 9) — بدون أي تغيير في المنطق.

Future<String> _addSupplier(Map<String, dynamic> d) async {
  final name = d['person'] ?? 'مورد';
  if (StorageService.suppliersMatching(name).isNotEmpty) {
    return 'ℹ️ عندي مورد بنفس الاسم مسجل بالفعل.';
  }
  final s = Supplier(
    id: const Uuid().v4(),
    name: name,
    itemType: d['supplier_item'] ?? '',
    phone: d['supplier_phone'] ?? '',
  );
  // لو المستخدم ذكر قيمة بضاعة ابتدائية، تُسجَّل كسجل توريد بقيمة —
  // وليست "دين" مقتضب. لو ذكر مبلغ مدفوع فقط، لا تُسجَّل بضاعة.
  _appendPurchase(s, d);
  await StorageService.saveSupplier(s);
  return '✅ سجلت المورد ${s.name}${s.itemType.isEmpty ? '' : ' (${s.itemType})'}.';
}

SupplierPurchase? _appendPurchase(Supplier s, Map<String, dynamic> d) {
  final qty = (d['purchase_quantity'] as num?)?.toDouble() ??
      (d['delivery_quantity'] as num?)?.toDouble();
  var unitPrice = (d['purchase_unit_price'] as num?)?.toDouble() ?? 0;
  final total = AssistantController.resolvePurchaseTotal(d);
  if (total <= 0) return null;
  if (unitPrice <= 0 && qty != null && qty > 0) unitPrice = total / qty;
  final p = SupplierPurchase(
    id: const Uuid().v4(),
    item: d['purchase_item'] ?? d['delivery_item'] ?? s.itemType,
    quantity: qty,
    unit: d['purchase_unit'] ?? d['delivery_unit'] ?? '',
    unitPrice: unitPrice,
    total: total,
    date: DateTime.now(),
    note: d['text_original'] ?? '',
  );
  s.purchases.add(p);
  return p;
}

/// تسجيل توريد/مشتريات بقيمة (بضاعة مستلمة) — منفصل تمامًا عن الدفعات.
Future<String> _recordPurchaseIntent(Map<String, dynamic> d) async {
  final name = d['person'] ?? '';
  if (name.trim().isEmpty) return '❓ محتاج اسم المورد.';
  final resolved = _resolveSupplier(name, d['person_id'] as String?);
  Supplier s;
  if (!resolved.ok) {
    final matches = StorageService.suppliersMatching(name);
    if (matches.length > 1) return resolved.message!;
    // اسم لمورد مؤرشف: ما ننشئش مورد مكرر بنفس الاسم.
    if (matches.isEmpty &&
        StorageService.suppliersMatching(name, includeArchived: true)
            .isNotEmpty) {
      return resolved.message!;
    }
    s = Supplier(
        id: const Uuid().v4(),
        name: name,
        itemType: d['supplier_item'] ?? '');
  } else {
    s = resolved.value!;
  }
  final added = _appendPurchase(s, d);
  if (added == null) {
    return '❓ محتاج قيمة التوريد، أو الكمية وسعر الوحدة، عشان أسجّلها صح.';
  }
  await StorageService.saveSupplier(s);
  final qty = added.quantityLabel.isEmpty ? '' : ' (${added.quantityLabel})';
  return '✅ سجلت توريد ${added.item}$qty بقيمة ${added.total.toStringAsFixed(0)} ج '
      'على حساب ${s.name}. إجمالي البضاعة ${s.goodsTotal.toStringAsFixed(0)} ج، '
      'المتبقي ${s.balanceDue.toStringAsFixed(0)} ج.';
}

Future<String> _supplierDelivery(Map<String, dynamic> d) async {
  final name = d['person'] ?? '';
  var resolved = _resolveSupplier(name, d['person_id'] as String?);
  Supplier s;
  if (!resolved.ok) {
    // لو مفيش مورد بهذا الاسم خالص (مش التباس)، ننشئه تلقائيًا بدل الرفض —
    // لكن لو فيه التباس (أكتر من واحد) نوقف ونطلب توضيح.
    final matches = StorageService.suppliersMatching(name);
    if (matches.length > 1) return resolved.message!;
    // اسم لمورد مؤرشف: ما ننشئش مورد مكرر بنفس الاسم.
    if (matches.isEmpty &&
        StorageService.suppliersMatching(name, includeArchived: true)
            .isNotEmpty) {
      return resolved.message!;
    }
    s = Supplier(
        id: const Uuid().v4(),
        name: name.isEmpty ? 'مورد' : name,
        itemType: d['supplier_item'] ?? '');
  } else {
    s = resolved.value!;
  }
  final due = _dueFrom(d);
  if (due == null) return '❓ محتاج اليوم والساعة بالظبط عشان أسجّل التوريد المتوقع.';
  final del = Delivery(
    id: const Uuid().v4(),
    item: d['delivery_item'] ?? s.itemType,
    quantity: (d['delivery_quantity'] as num?)?.toDouble(),
    unit: d['delivery_unit'] ?? '',
    expectedDate: due,
  );
  s.deliveries.add(del);
  await StorageService.saveSupplier(s);
  // التنبيه في وقت التوريد المتوقع نفسه — لنسأل «اتسلّم؟»؛ مش بنسجّل مشتريات.
  final rem = due;
  final c = Commitment(
    id: const Uuid().v4(),
    textOriginal: d['text_original'] ?? '',
    person: s.name,
    type: 'supplier',
    amount: (d['amount'] as num?)?.toDouble(),
    dueDate: del.expectedDate,
    remindAt: rem,
  );
  await StorageService.saveCommitment(c);
  final outcome = await ReminderService.createAndSchedule(
    category: 'suppliers',
    title: 'توريد متوقع: ${s.name}',
    body: c.textOriginal.isEmpty
        ? 'توريد ${del.item} من ${s.name}'
        : c.textOriginal,
    dueAt: rem,
    relatedEntityId: c.id,
    relatedEntityType: 'commitment',
  );
  return '✅ متوقع توريد ${del.item.isEmpty ? '' : '${del.item} '}من ${s.name} يوم ${arabicDateTime(del.expectedDate)}.${outcome.warningSuffix}';
}

Future<String> _markDeliveryReceived(Map<String, dynamic> d) async {
  final resolved =
      _resolveSupplier(d['person'] ?? '', d['person_id'] as String?);
  if (!resolved.ok) return resolved.message!;
  final s = resolved.value!;
  final pending = s.pendingDeliveries;
  if (pending.isEmpty) return '❓ مفيش توريدات متوقعة من ${s.name} حالياً.';
  var del = pending.first;
  // تأكيد من كارت «اليوم»: نختار التوريد صاحب نفس الموعد مش «أول واحد».
  final dueIso = DateTime.tryParse((d['delivery_due'] ?? '').toString());
  if (dueIso != null) {
    final m = pending.where((x) => x.expectedDate == dueIso);
    if (m.isNotEmpty) del = m.first;
  }
  del.received = true;
  del.receivedDate = DateTime.now();
  // لو ذُكرت قيمة (أو كمية × سعر) تُسجَّل كتوريد بقيمة مرتبط بهذا التوريد المتوقع.
  // مبلغ البضاعة لا يُسجَّل كدفعة — الدفعات لها مسارها المستقل.
  final merged = Map<String, dynamic>.from(d);
  merged['purchase_item'] ??= del.item;
  merged['purchase_quantity'] ??= del.quantity;
  merged['purchase_unit'] ??= del.unit;
  final added = _appendPurchase(s, merged);
  if (added != null) added.deliveryId = del.id;
  await StorageService.saveSupplier(s);
  // الالتزام المرتبط بهذا التوريد المتوقع يتقفل (ويتلغي تنبيهه) — مش بيفضل
  // «قائم» بعد ما البضاعة وصلت.
  for (final c in StorageService.commitments()) {
    if (c.status == 'pending' &&
        c.type == 'supplier' &&
        c.person == s.name &&
        c.dueDate == del.expectedDate) {
      c.status = 'done';
      await StorageService.saveCommitment(c);
      for (final r in StorageService.remindersForEntity(c.id)) {
        await ReminderService.cancel(r.id);
      }
    }
  }
  return '✅ تم تأكيد استلام ${del.item} من ${s.name}.'
      '${added != null ? ' أُضيف توريد بقيمة ${added.total.toStringAsFixed(0)} ج (المتبقي الآن ${s.balanceDue.toStringAsFixed(0)} ج).' : ' (من غير قيمة مسجّلة — سجّل القيمة لو عايز تتبّع الحساب.)'}';
}

Future<String> _addSupplierPayment(Map<String, dynamic> d) async {
  final resolved =
      _resolveSupplier(d['person'] ?? '', d['person_id'] as String?);
  if (!resolved.ok) return resolved.message!;
  final s = resolved.value!;
  final amt = (d['amount'] as num?)?.toDouble() ?? 0;
  if (amt <= 0) return '❓ محتاج مبلغ الدفعة اللي اتدفعت فعلاً.';
  s.payments.add(SupplierPayment(
    id: const Uuid().v4(),
    amount: amt,
    date: DateTime.now(),
    note: d['text_original'] ?? '',
  ));
  await StorageService.saveSupplier(s);
  return '✅ سجلت دفعة ${amt.toStringAsFixed(0)} ج لـ ${s.name} (نقد مدفوع). '
      'إجمالي البضاعة ${s.goodsTotal.toStringAsFixed(0)} ج، المتبقي ${s.balanceDue.toStringAsFixed(0)} ج.';
}
