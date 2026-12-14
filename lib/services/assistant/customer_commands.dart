part of '../assistant_controller.dart';

// أوامر العملاء: إضافة، قيد بيع/دفعة، وعد بالدفع.
// نقل حرفي من assistant_controller.dart (المرحلة 9) — بدون أي تغيير في المنطق.

Future<String> _addCustomer(Map<String, dynamic> d) async {
  final name =
      (d['customer_name'] ?? d['person'] ?? '').toString().trim();
  if (name.isEmpty) return '❓ محتاج اسم العميل.';
  final norm = normalizeArabic(name);
  final exact = StorageService.customers()
      .where((c) => normalizeArabic(c.name) == norm)
      .toList();
  if (exact.isNotEmpty) {
    return 'ℹ️ فيه عميل مسجّل بالفعل باسم ${exact.first.name}. '
        'مش هكرر السجل — تقدر تسجّل عليه عمليات مباشرة.';
  }
  final opId = (d['op_id'] ?? const Uuid().v4()).toString();
  final opening = (d['opening_balance'] as num?)?.toDouble() ?? 0;
  final dir = (d['opening_direction'] ?? '').toString();
  if (opening > 0 && dir != 'owes' && dir != 'credit') {
    return _askFor(['opening_direction'], d);
  }
  final now = DateTime.now();
  final c = Customer(id: 'cust_$opId', name: name);
  if (opening > 0 && dir == 'owes') {
    c.addSale(CreditSale(
        id: 'open_$opId',
        item: 'رصيد سابق',
        total: opening,
        date: now,
        note: 'رصيد سابق عند إضافة العميل',
        opening: true));
  } else if (opening > 0 && dir == 'credit') {
    c.addPayment(CustomerPayment(
        id: 'open_$opId',
        amount: opening,
        date: now,
        note: 'رصيد افتتاحي لصالح العميل',
        opening: true));
  }
  await StorageService.saveCustomer(c);
  final bal = c.balanceDue;
  final balTxt = bal > 0.005
      ? 'رصيده: عليه ${_m(bal)} ج'
      : bal < -0.005
          ? 'رصيده: له ${_m(-bal)} ج عندنا'
          : 'رصيده صفر';
  return '✅ سجلت العميل ${c.name}. $balTxt.';
}

/// بيع آجل / زيادة (يزوّد المستحق) أو دفعة (تقلّله) — حركة مستقلة لكل أمر.
Future<String> _customerEntry(Map<String, dynamic> d, String text,
    {required bool isPayment}) async {
  final r = _resolveCustomer(
      (d['person'] ?? '').toString(), d['person_id'] as String?);
  if (!r.ok) return r.message!;
  final amount = (d['amount'] as num?)?.toDouble() ?? 0;
  if (amount <= 0) return '❓ محتاج المبلغ.';
  final when = _entryDate(d);
  if (when == null) {
    return '⚠️ التاريخ ده لسه ما جاش. ${isPayment ? 'الدفعات' : 'المبيعات الآجلة'} '
        'بتتسجل بتاريخ النهارده أو قبله. لو قصدك تفكّره بميعاد قول: "فكرني ${r.value!.name} هيدفع ...".';
  }
  final cust = r.value!;

  // دفعة أكبر من المتبقي = غالبًا غلطة رقم: نطلب تأكيد صريح قبل التسجيل.
  if (isPayment &&
      d['confirm_overpay'] != true &&
      amount > cust.balanceDue + 0.005) {
    await ConversationContextService.setPending(PendingOperation(
      intent: 'customer_payment',
      fields: Map<String, dynamic>.from(d)
        ..remove('intent')
        ..['person_id'] = cust.id
        ..['person'] = cust.name
        ..['balance_due'] = cust.balanceDue,
      missing: const ['confirm_overpay'],
      createdAt: DateTime.now(),
    ));
    return _askFor(['confirm_overpay'], {'balance_due': cust.balanceDue});
  }

  final opId = (d['op_id'] ?? const Uuid().v4()).toString();
  final note = (d['text_original'] ?? text).toString();
  var applied = false;
  await StorageService.mutateCustomer(cust.id, (x) {
    if (isPayment) {
      applied = x.addPayment(CustomerPayment(
          id: 'pay_$opId', amount: amount, date: when, note: note));
    } else {
      final qty = (d['sale_quantity'] as num?)?.toDouble();
      applied = x.addSale(CreditSale(
          id: 'sale_$opId',
          item: (d['sale_item'] ?? '').toString(),
          quantity: qty,
          unit: (d['sale_unit'] ?? '').toString(),
          total: amount,
          date: when,
          note: note));
    }
    return applied;
  });
  if (!applied) {
    return 'ℹ️ العملية دي اتسجلت قبل كده، فمش هكررها.';
  }
  final after = StorageService.customers().firstWhere((c) => c.id == cust.id);
  final bal = after.balanceDue;
  final balTxt = bal > 0.005
      ? 'المتبقي عليه ${_m(bal)} ج'
      : bal < -0.005
          ? 'بقى له ${_m(-bal)} ج رصيد عندنا'
          : 'حسابه اتسوّى (صفر)';
  final dateTxt = when.difference(DateTime.now()).inHours.abs() < 12
      ? ''
      : ' بتاريخ ${arabicDate(when)}';
  return isPayment
      ? '✅ سجلت دفعة ${_m(amount)} ج من ${after.name}$dateTxt. $balTxt.'
      : '✅ سجلت ${_m(amount)} ج على ${after.name}$dateTxt. $balTxt.';
}

/// وعد بالدفع = التزام + تذكير. **ما بيغيّرش رصيد العميل أبدًا**؛ الرصيد
/// بيتغيّر بس لما تتسجل دفعة فعلية («جمال دفع ...»).
Future<String> _customerPromise(
    Map<String, dynamic> d, String text) async {
  final r = _resolveCustomer(
      (d['person'] ?? '').toString(), d['person_id'] as String?);
  if (!r.ok) return r.message!;
  final due = _dueFrom(d);
  if (due == null) return '❓ محتاج اليوم والساعة بالظبط عشان أضبط التذكير.';
  final cust = r.value!;
  final opId = (d['op_id'] ?? const Uuid().v4()).toString();
  final cid = 'promise_$opId';
  if (StorageService.commitments().any((x) => x.id == cid)) {
    return 'ℹ️ الوعد ده اتسجل قبل كده، فمش هكرره.';
  }
  final amount = (d['amount'] as num?)?.toDouble();
  final c = Commitment(
    id: cid,
    textOriginal: (d['text_original'] ?? text).toString(),
    person: cust.name,
    type: 'customer_promise',
    amount: amount,
    dueDate: due,
    remindAt: due,
    customerId: cust.id,
  );
  await StorageService.saveCommitment(c);
  final outcome = await ReminderService.createAndSchedule(
    title: 'وعد دفع: ${cust.name}',
    body: c.textOriginal,
    dueAt: c.remindAt,
    relatedEntityId: c.id,
    relatedEntityType: 'commitment',
  );
  final bal = cust.balanceDue;
  return '✅ سجلت وعد ${cust.name} بالدفع'
      '${amount == null ? '' : ' (${_m(amount)} ج)'}، والتذكير ${arabicDateTime(c.remindAt)}. '
      'ده وعد بس — حسابه لسه ${bal > 0.005 ? 'عليه ${_m(bal)} ج' : 'زي ما هو'} '
      'لحد ما تسجّل دفعة فعلية.${outcome.warningSuffix}';
}
