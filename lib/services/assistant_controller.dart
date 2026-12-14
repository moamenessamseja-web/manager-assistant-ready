import 'package:uuid/uuid.dart';
import '../models/commitment.dart';
import '../models/customer.dart';
import '../models/employee.dart';
import '../models/supplier.dart';
import '../models/rule.dart';
import 'attendance_rules.dart';
import 'storage_service.dart';
import 'reminder_service.dart';
import 'local_command_parser.dart';
import 'conversation_context_service.dart';
import 'app_error_service.dart';
import '../design/format.dart';
import 'choice_builder.dart';
import 'idempotency_service.dart';
part 'assistant/entity_resolution.dart';
part 'assistant/clarification.dart';
part 'assistant/customer_commands.dart';
part 'assistant/staff_commands.dart';
part 'assistant/supplier_commands.dart';
part 'assistant/rule_commitment_commands.dart';
part 'assistant/business_queries.dart';

class AssistantController {
  /// نقطة الدخول الموحّدة. التسلسل (بريف §3 و§4):
  /// 1) استكمال عملية معلّقة من السياق.
  /// 2) المحلل المحلي — بدون إنترنت وبدون أي مفتاح.
  /// 3) رسالة واضحة + أمثلة لو ما فهمناش.
  ///
  /// المحرك محلي بالكامل: مفيش أي خدمة ذكاء اصطناعي خارجية ولا مفتاح API.
  static String? _lastKey;
  static DateTime? _lastAt;
  static String _lastReply = '';

  /// للاختبارات فقط: يصفّر حارس «نفس الأمر خلال ٨ ثواني» (حالة في الذاكرة).
  static void resetGuardForTest() {
    _lastKey = null;
    _lastAt = null;
    _lastReply = '';
  }

  static Future<String> handle(String text, {String? messageId}) async {
    // (أ) منع تكرار دائم: نفس معرّف الرسالة اتنفّذ قبل كده (حتى لو التطبيق اتقفل
    // واتفتح) → نرجّع الرد المسجّل من غير أي كتابة جديدة.
    await IdempotencyService.init();
    final idemKey = messageId == null ? null : 'msg:$messageId';
    if (idemKey != null) {
      final prev = IdempotencyService.lookup(idemKey);
      if (prev != null) return prev;
    }
    // (ب) حماية من تكرار الإرسال (ضغطتين/إعادة محاولة): نفس النص خلال ٨ ثواني
    // بعد تنفيذ ناجح ما يتنفّذش تاني — عشان ما تتسجلش سلفة/دفعة مرتين.
    final key = LocalCommandParser.normalize(text.trim());
    final last = _lastAt;
    if (key.isNotEmpty &&
        key == _lastKey &&
        last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 8) &&
        _lastReply.contains('✅')) {
      return '⚠️ نفس الأمر اتنفّذ من ثواني ومش هكرره عشان ما يتسجلش مرتين. '
          'لو عايزه فعلًا تاني ابعته بعد شوية.';
    }
    final reply = await _handleInner(text);
    if (idemKey != null && reply.contains('✅')) {
      await IdempotencyService.remember(idemKey, reply);
    }
    _lastKey = key;
    _lastAt = DateTime.now();
    _lastReply = reply;
    return reply;
  }

  static Future<String> _handleInner(String text) async {
    final t = text.trim();
    if (t.isEmpty) return 'اكتب أو قولّي عايز تعمل إيه.';

    await ConversationContextService.init();

    // (1) استكمال عملية معلّقة (رد على استيضاح سابق).
    final resumed = await _tryResumePending(t);
    if (resumed != null) return resumed;

    // (2) المحلل المحلي أولاً.
    final local = LocalCommandParser.parse(t);
    if (local.isKnown) {
      final fields = _applyPronounContext(t, local.toFields());
      return _runLocal(fields, t, local.clarification);
    }

    // (3) لم نفهم.
    return 'لم أفهم المطلوب بدقة. تقدر تقول مثلًا: "سجل حضور أحمد"، أو '
        '"خصم 500 من أحمد"، أو "مين محضرش النهارده؟".';
  }

  /// ينفّذ نتيجة المحلل المحلي — ويحفظ العملية المعلّقة لو ناقصها بيانات.
  static Future<String> _runLocal(
    Map<String, dynamic> fields,
    String text,
    String? clarification,
  ) async {
    fields = Map<String, dynamic>.from(fields);
    final intent = fields['intent'] as String;

    if (intent == 'add_deduction' || intent == 'add_bonus') {
      fields['op_id'] ??= const Uuid().v4();
    }
    if (_customerIntents.contains(intent)) {
      // معرّف ثابت للعملية: بيتحفظ مع العملية المعلّقة، وبيبقى معرّف السجل
      // نفسه — فأي تنفيذ مكرر (حتى بعد إعادة تشغيل التطبيق) يترفض على مستوى السجل.
      fields['op_id'] ??= const Uuid().v4();
      fields['party'] = 'customer';
      final many = (fields['people'] as List? ?? const []).length > 1;
      if (many) {
        return '⚠️ لقيت أكتر من اسم في الأمر. اكتب كل عميل في أمر لوحده '
            'عشان الحسابات ما تتلخبطش.';
      }
    }

    // عدة أشخاص (بمعرّفات محفوظة أو بأسماء) — يُنفَّذ على كل سجل ثم تُجمَع النتائج.
    final ids = <String>[
      for (final e in (fields['person_ids'] as List? ?? [])) e.toString(),
    ];
    final people = <String>[
      for (final e in (fields['people'] as List? ?? []))
        if (e.toString().trim().isNotEmpty) e.toString().trim(),
    ];
    if (_multiPersonIntents.contains(intent) &&
        (ids.length > 1 || people.length > 1)) {
      final results = <String>[];
      if (ids.length > 1) {
        for (final id in ids) {
          final one = Map<String, dynamic>.from(fields)..['person_id'] = id;
          results.add(await _safeDispatch(intent, one, text));
        }
      } else {
        for (final name in people) {
          final one = Map<String, dynamic>.from(fields)
            ..['person'] = name
            ..['employee_name'] = name
            ..['people'] = <String>[];
          results.add(await _safeDispatch(intent, one, text));
        }
      }
      await ConversationContextService.clearPending();
      await ConversationContextService.clearLastPeople();
      return '📋 نُفِّذ الأمر على ${results.length} أسماء:\n'
          '${results.map((r) => '• $r').join('\n')}';
    }

    // اسم ملتبس؟ نحسمه قبل التنفيذ بدل تنفيذ العملية على سجل عشوائي.
    final amb = await _ambiguityFor(intent, fields);
    if (amb != null) return amb;

    final missing = _missingFor(intent, fields);
    if (missing.isNotEmpty) {
      final stored = Map<String, dynamic>.from(fields)..remove('intent');
      // موعد فات/ناقص: ما نحتفظش بقيمة قديمة تتسرّب للتنفيذ.
      if (missing.contains('due_date')) stored.remove('due_date');
      if (missing.contains('time')) stored.remove('time');
      await ConversationContextService.setPending(PendingOperation(
        intent: intent,
        fields: stored,
        missing: missing,
        createdAt: DateTime.now(),
      ));
      return clarification ?? _askFor(missing, fields);
    }
    await ConversationContextService.clearPending();
    return _safeDispatch(intent, fields, text);
  }

  // ---------------- إكمال السياق (§4) ----------------

  /// هل النص إشارة جماعية لآخر أشخاص أعادهم استعلام؟
  static final RegExp _themRe = RegExp(
    r'(سجلهم|سجللهم|سجلوا|لهم|كلهم|دول|هما|الغياب|الغايبين|المذكورين|هؤلاء)',
  );

  static Map<String, dynamic> _applyPronounContext(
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
  static Future<String> _resumeWithPick(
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

  /// تأكيد استلام توريد متوقع من كارت «اليوم» (بعد تأكيد المستخدم وقيمة فعلية
  /// اختيارية). نفس مسار `mark_delivery_received`، ومحمي من التكرار بمفتاح ثابت
  /// لكل التزام: ضغطتين/إعادة محاولة ما بيسجّلوش توريد مرتين.
  static Future<String> receiveExpectedDelivery(String commitmentId,
      {double? total}) async {
    await IdempotencyService.init();
    final key = 'receive:$commitmentId';
    final prev = IdempotencyService.lookup(key);
    if (prev != null) return prev;
    final matches =
        StorageService.commitments().where((x) => x.id == commitmentId);
    if (matches.isEmpty) return '⚠️ الالتزام ده مش موجود.';
    final c = matches.first;
    if (c.status != 'pending') return '⚠️ الالتزام ده اتقفل بالفعل.';
    if (c.type != 'supplier') return '⚠️ ده مش توريد متوقع.';
    if (total != null && total <= 0) return '❓ القيمة لازم تكون أكبر من صفر.';
    final d = <String, dynamic>{
      'intent': 'mark_delivery_received',
      'person': c.person,
      'delivery_due': c.dueDate.toIso8601String(),
      'text_original': 'تأكيد استلام من شاشة اليوم',
      if (total != null) 'amount': total,
      if (total != null) 'purchase_total': total,
    };
    final reply = await _safeDispatch(
        'mark_delivery_received', d, 'تأكيد استلام من ${c.person}');
    if (reply.contains('✅')) await IdempotencyService.remember(key, reply);
    return reply;
  }

  static bool _choiceBusy = false;

  /// ضغطة زر اختيار. بتتأكد إنها تخص **نفس** العملية المعلّقة الحالية، وبتمنع
  /// الضغط المزدوج، وبعدين بتمشي في نفس مسار الرد النصي (تحقق ثم تنفيذ).
  static Future<String> handleChoice(String pendingId, ChatChoice c) async {
    if (_choiceBusy) return '⏳ لحظة، الاختيار اللي قبله لسه بيتنفّذ.';
    _choiceBusy = true;
    try {
      final p = ConversationContextService.pending();
      if (p == null || p.id != pendingId) {
        return '⚠️ الاختيار ده بتاع عملية قديمة أو اتنفّذت/اتلغت بالفعل. '
            'ابعت الأمر من جديد لو لسه محتاجه.';
      }
      switch (c.kind) {
        case ChoiceKind.cancel:
          await ConversationContextService.clearPending();
          return 'تمام، ألغيت العملية. 👍';
        case ChoiceKind.person:
          final hit = p.options.where((o) => o.id == c.value).toList();
          if (hit.isEmpty) return '⚠️ الاختيار ده مش من الخيارات الحالية.';
          return await _resumeWithPick(p, hit.first, c.label);
        case ChoiceKind.text:
          return await _handleInner(c.value);
      }
    } finally {
      _choiceBusy = false;
    }
  }

  static Future<String?> _tryResumePending(String text) async {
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

  static ContextPerson? _pickOption(String n, List<ContextPerson> options) {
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

  /// النوايا اللي بتخص شخصًا واحدًا — لازم نحسم التباس الاسم قبل التنفيذ (§4).
  static const Set<String> _personIntents = {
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
  static const Set<String> _customerIntents = {
    'add_customer',
    'customer_charge',
    'customer_payment',
    'customer_promise',
  };

  static const Set<String> _customerEntityIntents = {
    'customer_charge',
    'customer_payment',
    'customer_promise',
  };

  static const Set<String> _supplierIntents = {
    'record_purchase',
    'add_supplier_payment',
    'mark_delivery_received',
    'supplier_delivery',
    'add_supplier',
  };

  /// لو الاسم ملتبس (أكتر من سجل)، نحفظ الخيارات بمعرّفاتها ونطلب التحديد
  /// بدل تنفيذ العملية على سجل عشوائي.
  static Future<String?> _ambiguityFor(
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

  /// الأنواع اللي معناها قد يخص أكتر من شخص واحد (§9).
  static const Set<String> _multiPersonIntents = {
    'mark_attendance',
    'add_advance',
    'add_supplier_payment',
    'record_purchase',
    'add_employee',
    'create_commitment',
  };

  /// تنفيذ آمن — أي استثناء (زي فشل الحفظ) يتحوّل لرسالة عربية واضحة،
  /// ومفيش نص استثناء خام ولا تفاصيل داخلية بتوصل للمستخدم (§8).
  static Future<String> _safeDispatch(
      String intent, Map<String, dynamic> d, String text) async {
    try {
      return await _dispatch(intent, d, text);
    } catch (e, st) {
      AppErrorService.log('dispatch.$intent', e, st);
      return AppErrorService.userMessage(e);
    }
  }

  static Future<String> _dispatch(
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

  // ---------------- Entity resolution (لا تخمين عند التباس) ----------------

  // ---------------- Customers (المستحقات) ----------------

  // ---------------- Employees ----------------

  // ---------------- Suppliers ----------------

  /// ينشئ سجل توريد بقيمة من بيانات الـAI (item/quantity/unitPrice/total).
  /// القاعدة: الإجمالي الصريح أولاً، ثم الكمية × سعر الوحدة.
  /// يرجع null لو مفيش قيمة ولا كمية وسعر → لا تُسجَّل بضاعة وهمية.
  /// قاعدة استنتاج إجمالي التوريد من بيانات الـAI — مكشوفة للاختبار الحقيقي.
  /// الأولوية: الإجمالي الصريح → المبلغ العام → الكمية × سعر الوحدة.
  /// (الموديل أحيانًا يرجّع سعر الوحدة بدل الإجمالي، فالقاعدة دي بتغطّي الحالتين.)
  static double resolvePurchaseTotal(Map<String, dynamic> d) {
    final qty = (d['purchase_quantity'] as num?)?.toDouble() ??
        (d['delivery_quantity'] as num?)?.toDouble();
    final unitPrice = (d['purchase_unit_price'] as num?)?.toDouble() ?? 0;
    var total = (d['purchase_total'] as num?)?.toDouble() ??
        (d['amount'] as num?)?.toDouble() ??
        0;
    if (total <= 0 && qty != null && unitPrice > 0) total = qty * unitPrice;
    return total;
  }

  // ---------------- Rules ----------------

  // ---------------- Commitments ----------------

  // ---------------- Live business queries (من قاعدة البيانات مباشرة، مش من ذاكرة المحادثة) ----------------

}
