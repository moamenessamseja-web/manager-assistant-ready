part of '../assistant_controller.dart';

// العمليات المعلّقة والالتباس وتوجيه النية للمنفّذ.
// نقل حرفي من assistant_controller.dart (المرحلة 9) — بدون أي تغيير في المنطق.

/// هل النص إشارة جماعية لآخر أشخاص أعادهم استعلام؟
final RegExp _themRe = RegExp(
  r'(سجلهم|سجللهم|سجلوا|لهم|كلهم|دول|هما|الغياب|الغايبين|المذكورين|هؤلاء)',
);

Map<String, dynamic> _applyPronounContext(
    String text, Map<String, dynamic> fields) {
  final n = LocalCommandParser.normalize(text);
  final hasPerson = (fields['person'] as String?)?.isNotEmpty == true;
  if (hasPerson || !_themRe.hasMatch(n)) return fields;
  final people = ConversationContextService.lastPeople();
  if (people.isEmpty) return fields;
  return Map<String, dynamic>.from(fields)
    ..['person'] = people.first.name
    ..['people'] = people.map((e) => e.name).toList()
    ..['person_ids'] = people.map((e) => e.id).toList();
}

/// استكمال عملية معلّقة من رد المستخدم (مبلغ/اسم ناقص، تأكيد، أو إلغاء).
/// يرجع null لو الرد مش متعلق بالعملية المعلّقة (أمر جديد مستقل).
/// يكمّل العملية المعلّقة بعد اختيار شخص (بالكلام أو بزر) — نفس المسار، وكل
/// الحقول المجمّعة بتتراجع في `_safeDispatch` قبل أي كتابة.
Future<String> _resumeWithPick(
    PendingOperation p, ContextPerson pick, String text) async {
  final merged = Map<String, dynamic>.from(p.fields)
    ..['person'] = pick.name
    ..['person_id'] = pick.id;
  final still = p.missing.where((k) => !_hasVal(merged[k])).toList();
  if (still.isEmpty) {
    await ConversationContextService.clearPending();
    return _safeDispatch(p.intent, {'intent': p.intent, ...merged}, text);
  }
  await ConversationContextService.setPending(
      p.copyWith(fields: merged, missing: still, options: const []));
  return _askFor(still, merged);
}

Future<String?> _tryResumePending(String text) async {
  final p = ConversationContextService.pending();
  if (p == null) return null;
  final n = LocalCommandParser.normalize(text);

  // إلغاء صريح.
  if (RegExp(r'^(لا|الغي|الغاء|بلاش|سيبها|مش عايز)').hasMatch(n)) {
    await ConversationContextService.clearPending();
    return 'تمام، ألغيت العملية. 👍';
  }
  // اختيار من قائمة ملتبسة: «التاني» / «الثاني» / «الأول» / «رقم ٢».
  if (p.options.isNotEmpty) {
    final pick = _pickOption(n, p.options);
    if (pick != null) return _resumeWithPick(p, pick, text);
  }

  final parsed = LocalCommandParser.parse(text);
  final earlySlots = LocalCommandParser.extractSlots(text,
      expect: p.missing.toSet(),
      hourHint: (p.fields['time_hour_raw'] as num?)?.toInt());
  // رد على سؤال اتجاه الرصيد/تأكيد الزيادة («عليه فلوس» ممكن تتفهم كاستعلام
  // «مين عليه فلوس؟») — الإجابة المتوقعة بتتقدّم على اعتباره أمر جديد.
  final answeredSlot = earlySlots.containsKey('opening_direction') ||
      earlySlots.containsKey('confirm_overpay');

  // أمر جديد واضح ومختلف تمامًا → نلغي المعلّق ونسيب المسار العادي يكمّل.
  if (!answeredSlot &&
      parsed.isKnown &&
      parsed.confident &&
      parsed.intent != p.intent) {
    await ConversationContextService.clearPending();
    return null;
  }

  final merged = Map<String, dynamic>.from(p.fields);
  // رد قصير («٣٠٠» / «بكرة الساعة ٥ العصر» / «مساء») مش أمر كامل، فبنستخرج
  // منه الخانات الناقصة مباشرة.
  final slots = earlySlots;
  for (final e in slots.entries) {
    if (e.key == 'time_hour_raw' && _hasVal(merged['time'])) continue;
    if (!_hasVal(merged[e.key]) || p.missing.contains(e.key)) {
      merged[e.key] = e.value;
    }
  }
  if (_hasVal(merged['time'])) merged.remove('time_hour_raw');
  for (final e in (answeredSlot ? const <String, dynamic>{} : parsed.fields).entries) {
    if (e.key == 'text_original' || e.key == 'intent') continue;
    if (!_hasVal(merged[e.key]) || p.missing.contains(e.key))
      merged[e.key] = e.value;
  }

  final still = p.missing.where((k) => !_hasVal(merged[k])).toList();
  if (still.isEmpty) {
    await ConversationContextService.clearPending();
    return _safeDispatch(p.intent, {'intent': p.intent, ...merged}, text);
  }
  await ConversationContextService.setPending(
      p.copyWith(fields: merged, missing: still));
  return _askFor(still, merged);
}

ContextPerson? _pickOption(String n, List<ContextPerson> options) {
  const ordinals = {
    'الاول': 1,
    'اول': 1,
    'التاني': 2,
    'الثاني': 2,
    'تاني': 2,
    'التالت': 3,
    'الثالث': 3,
    'تالت': 3,
    'الرابع': 4,
    'رابع': 4,
  };
  for (final e in ordinals.entries) {
    if (RegExp('(^|\\s)${e.key}(\\s|\$)').hasMatch(n)) {
      final i = e.value - 1;
      if (i >= 0 && i < options.length) return options[i];
    }
  }
  // اختيار بالاسم: الاسم الكامل الأول (عشان «محمد حسن» ما يتحسبش «محمد علي»)،
  // وبعدين الاسم الأول بس لو بيطابق خيار واحد بالظبط — غير كده مفيش تخمين.
  final full = options
      .where((o) => LocalCommandParser.normalize(o.name).isNotEmpty &&
          n.contains(LocalCommandParser.normalize(o.name)))
      .toList();
  if (full.length == 1) return full.first;
  if (full.length > 1) {
    full.sort((a, b) => b.name.length.compareTo(a.name.length));
    if (full.first.name.length > full[1].name.length) return full.first;
    return null;
  }
  final byFirst = options.where((o) {
    final first = LocalCommandParser.normalize(o.name).split(' ').first;
    return first.isNotEmpty && n.contains(first);
  }).toList();
  if (byFirst.length == 1) return byFirst.first;
  return null;
}

/// لو الاسم ملتبس (أكتر من سجل)، نحفظ الخيارات بمعرّفاتها ونطلب التحديد
/// بدل تنفيذ العملية على سجل عشوائي.
Future<String?> _ambiguityFor(
    String intent, Map<String, dynamic> f) async {
  if (!_personIntents.contains(intent) &&
      !_customerEntityIntents.contains(intent)) {
    return null;
  }
  if ((f['person_id'] as String?)?.isNotEmpty == true) return null;
  final name = (f['person'] as String? ?? '').trim();
  if (name.isEmpty) return null;
  final isSupplier = _supplierIntents.contains(intent);
  final role = (f['person_role'] as String? ?? '').trim();

  String? ambMsg;
  List<ContextPerson> options = const [];

  if (_customerEntityIntents.contains(intent)) {
    final matches = StorageService.customersMatching(name);
    if (matches.length > 1) {
      options =
          matches.map((c) => ContextPerson(id: c.id, name: c.name)).toList();
      ambMsg = '🤔 عندي أكتر من عميل بالاسم ده: '
          '${matches.map((c) => c.name).join(' / ')}. قولّي مين بالظبط؟';
    }
  } else if (isSupplier) {
    final matches = StorageService.suppliersMatching(name);
    if (matches.length > 1) {
      options =
          matches.map((s) => ContextPerson(id: s.id, name: s.name)).toList();
      ambMsg = '🤔 عندي أكتر من مورد بالاسم ده: '
          '${matches.map((s) => s.itemType.isEmpty ? s.name : '${s.name} (${s.itemType})').join(' / ')}. '
          'قولّي مين بالظبط؟';
    }
  } else {
    var matches = StorageService.employeesMatching(name);
    if (role.isNotEmpty) {
      final narrowed = matches
          .where(
              (e) => normalizeArabic(e.role).contains(normalizeArabic(role)))
          .toList();
      if (narrowed.isNotEmpty) matches = narrowed;
    }
    if (matches.length > 1) {
      options =
          matches.map((e) => ContextPerson(id: e.id, name: e.name)).toList();
      ambMsg = '🤔 عندي أكتر من موظف بالاسم ده: '
          '${matches.map((e) => '${e.name} (${e.role})').join(' / ')}. '
          'قولّي مين بالظبط؟';
    }
  }

  if (ambMsg == null) return null;
  await ConversationContextService.setPending(PendingOperation(
    intent: intent,
    fields: Map<String, dynamic>.from(f)..remove('intent'),
    missing: const ['person'],
    options: options,
    createdAt: DateTime.now(),
  ));
  return ambMsg;
}

/// النوايا اللي بتخص شخصًا واحدًا — لازم نحسم التباس الاسم قبل التنفيذ (§4).
const Set<String> _personIntents = {
  'mark_attendance',
  'add_advance',
  'add_deduction',
  'add_bonus',
  'record_purchase',
  'add_supplier_payment',
  'mark_delivery_received',
  'supplier_delivery',
};

/// عمليات العملاء (المستحقات). مفيش «عدة أشخاص» فيها: كل عميل في أمر لوحده.
const Set<String> _customerIntents = {
  'add_customer',
  'customer_charge',
  'customer_payment',
  'customer_promise',
};

const Set<String> _customerEntityIntents = {
  'customer_charge',
  'customer_payment',
  'customer_promise',
};

const Set<String> _supplierIntents = {
  'record_purchase',
  'add_supplier_payment',
  'mark_delivery_received',
  'supplier_delivery',
  'add_supplier',
};

/// الأنواع اللي معناها قد يخص أكتر من شخص واحد (§9).
const Set<String> _multiPersonIntents = {
  'mark_attendance',
  'add_advance',
  'add_supplier_payment',
  'record_purchase',
  'add_employee',
  'create_commitment',
};

/// تنفيذ آمن — أي استثناء (زي فشل الحفظ) يتحوّل لرسالة عربية واضحة،
/// ومفيش نص استثناء خام ولا تفاصيل داخلية بتوصل للمستخدم (§8).
Future<String> _safeDispatch(
    String intent, Map<String, dynamic> d, String text) async {
  try {
    return await _dispatch(intent, d, text);
  } catch (e, st) {
    AppErrorService.log('dispatch.$intent', e, st);
    return AppErrorService.userMessage(e);
  }
}

Future<String> _dispatch(
    String intent, Map<String, dynamic> d, String text) async {
  switch (intent) {
    case 'add_employee':
      return _addEmployee(d);
    case 'add_advance':
      return _addAdvance(d, text);
    case 'add_deduction':
      return _addDeductionOrBonus(d, text, bonus: false);
    case 'add_bonus':
      return _addDeductionOrBonus(d, text, bonus: true);
    case 'mark_attendance':
      return _markAttendance(d);
    case 'add_supplier':
      return _addSupplier(d);
    case 'record_purchase':
      return _recordPurchaseIntent(d);
    case 'supplier_delivery':
      return _supplierDelivery(d);
    case 'mark_delivery_received':
      return _markDeliveryReceived(d);
    case 'add_supplier_payment':
      return _addSupplierPayment(d);
    case 'add_rule':
      return _addRule(d);
    case 'query_business_data':
      return _queryBusinessData(d);
    case 'create_commitment':
      return _createCommitment(d, text);
    case 'add_customer':
      return _addCustomer(d);
    case 'customer_charge':
      return _customerEntry(d, text, isPayment: false);
    case 'customer_payment':
      return _customerEntry(d, text, isPayment: true);
    case 'customer_promise':
      return _customerPromise(d, text);
    default:
      return 'لم أفهم العملية المطلوبة بوضوح. جرب تصيغها بشكل تاني.';
  }
}
