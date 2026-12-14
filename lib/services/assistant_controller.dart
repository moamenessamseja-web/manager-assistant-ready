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
part 'assistant/pending_choices.dart';
part 'assistant/entity_resolution.dart';
part 'assistant/clarification.dart';
part 'assistant/customer_commands.dart';
part 'assistant/staff_commands.dart';
part 'assistant/supplier_commands.dart';
part 'assistant/rule_commitment_commands.dart';
part 'assistant/business_queries.dart';

// المرحلة 9: المنفّذون اتنقلوا حرفيًا لملفات `part` في assistant/ (نفس المكتبة):
// entity_resolution · clarification · pending_choices (معلّق + التباس + _dispatch) ·
// customer/staff/supplier/rule_commitment commands · business_queries.
// هنا: الواجهة العامة (handle / handleChoice / receiveExpectedDelivery / resolvePurchaseTotal) والحارس.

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
