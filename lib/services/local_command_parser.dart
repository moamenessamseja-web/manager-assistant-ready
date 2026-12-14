import '../models/command_result.dart';
part 'command_parser/numbers.dart';
part 'command_parser/names.dart';
part 'command_parser/date_time.dart';
part 'command_parser/intent_detection.dart';
part 'command_parser/lexicon.dart';

// المرحلة 9: الجزء الأكبر من الكود اتنقل حرفيًا لملفات `part` في command_parser/
// (نفس المكتبة، فالأسماء الخاصة والاستخدام زي ما هو): lexicon (القواميس) ·
// numbers (أرقام/كميات) · names (أسماء/أدوار) · date_time (تاريخ/ساعة) ·
// intent_detection (اكتشاف النية). هنا: normalize / parse / extractSlots / الثقة والتوضيح.

/// محلل أوامر محلي — يفهم العامي المصري **بدون إنترنت وبدون أي مفتاح API**.
///
/// المسؤوليات:
/// 1. تطبيع النص العربي والأرقام (عربية/هندية/إنجليزية).
/// 2. تحديد النية محليًا.
/// 3. استخراج الأشخاص والمبالغ والكميات والتواريخ.
/// 4. إرجاع نتيجة منظمة بنفس مفاتيح مخطط Gemini عشان نفس مسار التنفيذ يشتغل.
///
/// مبدأ التصميم: **لا تخمين**. لو النية واضحة والبيانات المطلوبة موجودة،
/// [CommandResult.confident] = true. لو ناقص بيانات، النية تفضل معروفة
/// (isKnown) والتنفيذ نفسه هو اللي يطلب التوضيح. لو النية نفسها مش واضحة،
/// نرجّع 'other' عشان Gemini الاختياري (لو متاح) يحاول، وإلا نسأل المستخدم.
class LocalCommandParser {
  LocalCommandParser._();

  // ═══════════════════════════ تطبيع ═══════════════════════════

  /// تطبيع كامل: أرقام عربية/هندية → إنجليزية، إزالة التشكيل والتطويل،
  /// توحيد الألف/التاء المربوطة/الياء، وتنظيف الترقيم.
  static String normalize(String input) {
    final b = StringBuffer();
    for (final ch in input.split('')) {
      final ai = _arDigits.indexOf(ch);
      final fi = _faDigits.indexOf(ch);
      if (ai >= 0) {
        b.write(ai);
      } else if (fi >= 0) {
        b.write(fi);
      } else {
        b.write(ch);
      }
    }
    var t = b.toString();
    t = t.replaceAll(RegExp(r'[\u064B-\u0652\u0640\u0670]'), '');
    t = t
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا');
    t = t
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ئ', 'ي')
        .replaceAll('ؤ', 'و');
    t = t.replaceAll(RegExp(r'''[.,،؟?!:;"'()\[\]{}]'''), ' ');
    t = t
        .replaceAll('\u200f', '')
        .replaceAll('\u200e', '')
        .replaceAll('\u200b', '');
    return t.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  // ═══════════════════════════ نقطة الدخول ═══════════════════════════

  static CommandResult parse(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return CommandResult.unknown;

    final n = normalize(text);
    final w = n.split(' ').where((e) => e.isNotEmpty).toList();
    final numbers = _numbersIn(w); // أرقام (إنجليزية بعد التطبيع + كلمات)

    // ── 1) الاستعلامات أولاً (لأن «محضرش» جوّه «حضور») ──
    final queryType = _detectQuery(n, w);
    if (queryType != null) {
      final f = <String, dynamic>{
        'text_original': text,
        'query_type': queryType
      };
      if (queryType == 'customer_payments_period') {
        final names = _names(w, numbers, const {});
        if (names.isNotEmpty) f['person'] = names.first;
        f['period'] = _periodOf(n, w);
        return CommandResult(
            intent: 'query_business_data', fields: f, confident: true);
      }
      if (queryType == 'supplier_balance' || queryType == 'account_lookup') {
        final names = _names(w, numbers, const {});
        if (names.isNotEmpty) f['person'] = names.first;
        return CommandResult(
          intent: 'query_business_data',
          fields: f,
          confident: names.isNotEmpty,
          clarification: names.isEmpty
              ? (queryType == 'account_lookup'
                  ? '❓ حساب مين؟ قولّي الاسم.'
                  : '❓ محتاج اسم المورد.')
              : null,
        );
      }
      return CommandResult(
          intent: 'query_business_data', fields: f, confident: true);
    }

    // ── 2) تحديد النية ──
    final intent = _detectIntent(n, w);
    if (intent == 'other') {
      return CommandResult(
        intent: 'other',
        source: ParseSource.none,
        fields: {'text_original': text},
      );
    }

    final f = <String, dynamic>{'text_original': text};
    final usedIndices = <int>{};

    // الأشياء العامة: كميات + وحدات + مبالغ + تواريخ
    final qu = _quantityUnit(w);
    if (qu != null) {
      usedIndices.addAll(qu.indices);
    }
    // التاريخ والساعة (للتوريد المتوقع والتذكيرات فقط نحسب الساعة). الأرقام
    // اللي اتستهلكت كتاريخ/ساعة ما تتحسبش مبلغ ولا اسم أبدًا.
    final wantTime = intent == 'supplier_delivery' ||
        intent == 'create_commitment' ||
        intent == 'customer_promise' ||
        intent == 'add_rule';
    final isCustEntry =
        intent == 'customer_charge' || intent == 'customer_payment';
    final dt =
        _dateTimeOf(n, w, numbers, wantTime: wantTime, pastBias: isCustEntry);
    usedIndices.addAll(dt.used);
    // اسم الصنف (الكلمة بعد «كمية + وحدة») — ما يتحوّلش لشخص.
    final itemIdx = (qu != null &&
            (intent == 'record_purchase' ||
                intent == 'customer_charge' ||
                intent == 'supplier_delivery' ||
                intent == 'mark_delivery_received'))
        ? _itemIndex(w, qu)
        : null;
    if (itemIdx != null) usedIndices.add(itemIdx);

    // المبلغ: من الأرقام أو من كلمات الأعداد.
    // مهم: الرقم اللي اتستخدم بالفعل ككمية (زي الـ«20» في «20 كيلو») لازم
    // يُستبعد من مرشحي المبلغ المالي — وإلا هيتفسّر غلط كقيمة بالجنيه لمجرد
    // إنه الرقم الوحيد في الجملة (البق اللي ظهر مع «جاب الآن ٢٠ كيلو سكر»:
    // كان بيسجل توريد بقيمة ٢٠ جنيه بدل ما يسأل عن القيمة الحقيقية).
    final qtyIndex = qu == null
        ? null
        : qu.indices.reduce((a, b) => a < b ? a : b); // فهرس رقم الكمية نفسه
    final numbersForAmount = numbers
        .where((x) => x.start != qtyIndex && !dt.used.contains(x.start))
        .toList();
    final amount = _pickAmount(n, w, numbersForAmount);
    if (amount != null) f['amount'] = amount;

    // الأسماء
    final names = _names(w, numbers, usedIndices);
    if (names.isNotEmpty) {
      f['person'] = names.first;
      if (names.length > 1) f['people'] = names;
    }

    // الوظيفة (لتمييز «أحمد سواق» عن «أحمد طباخ»)
    final role = _roleIn(w);
    if (role != null) f['person_role'] = role;
    if (dt.date != null) f[isCustEntry ? 'entry_date' : 'due_date'] = dt.date;
    if (dt.time != null) f['time'] = dt.time;
    if (dt.hourRaw != null) f['time_hour_raw'] = dt.hourRaw;

    switch (intent) {
      case 'add_customer':
        if (names.isNotEmpty) f['customer_name'] = names.first;
        if (amount != null) {
          f['opening_balance'] = amount;
          final dir = _balanceDirection(n, w);
          if (dir != null) f['opening_direction'] = dir;
        }
        break;

      case 'customer_charge':
        f['amount'] = amount;
        if (qu != null) {
          f['sale_quantity'] = qu.quantity;
          if (qu.unit.isNotEmpty) f['sale_unit'] = qu.unit;
          if (itemIdx != null) f['sale_item'] = w[itemIdx];
        }
        if (w.contains('طلبات') || w.contains('طلب')) f['sale_item'] = 'طلبات';
        break;

      case 'customer_payment':
        f['amount'] = amount;
        break;

      case 'customer_promise':
        if (amount != null) f['amount'] = amount;
        f['type'] = 'customer_promise';
        break;

      case 'mark_attendance':
        break;

      case 'add_advance':
      case 'add_deduction':
      case 'add_bonus':
        f['amount'] = amount;
        break;

      case 'add_employee':
        if (names.isNotEmpty) f['employee_name'] = names.first;
        if (role != null) f['employee_role'] = role;
        if (amount != null) f['salary'] = amount;
        break;

      case 'add_supplier':
      case 'supplier_delivery':
      case 'mark_delivery_received':
        if (names.isNotEmpty) f['person'] = names.first;
        if (intent != 'add_supplier' && qu != null) {
          f['delivery_quantity'] = qu.quantity;
          if (qu.unit.isNotEmpty) f['delivery_unit'] = qu.unit;
          if (itemIdx != null) f['delivery_item'] = w[itemIdx];
        }
        break;

      case 'record_purchase':
        if (qu != null) {
          f['purchase_quantity'] = qu.quantity;
          if (qu.unit.isNotEmpty) f['purchase_unit'] = qu.unit;
          if (itemIdx != null) f['purchase_item'] = w[itemIdx];
        }
        // الإجمالي = المبلغ المذكور صراحةً
        f['purchase_total'] = amount;
        break;

      case 'add_supplier_payment':
        f['amount'] = amount;
        break;

      case 'create_commitment':
        // «فكرني/افتكر/مهمة» = تذكير عام؛ أول كلمة متبقية فيه فعل/مفعول
        // («أدفع الإيجار») مش اسم شخص. الاسم بس في الالتزامات/الديون.
        final isReminder = w.contains('فكرني') ||
            w.contains('ذكرني') ||
            w.contains('افتكر') ||
            w.contains('مهمه');
        f['person'] = (!isReminder && names.isNotEmpty) ? names.first : 'عام';
        break;

      case 'add_rule':
        f['rule_text'] = text;
        f['rule_frequency'] = _ruleFrequency(n);
        f['rule_anchor'] = _ruleAnchor(n);
        break;
    }

    final confident = _isConfident(intent, f);
    return CommandResult(
      intent: intent,
      fields: f,
      confident: confident,
      clarification: confident ? null : _clarify(intent, f),
    );
  }

  // ═══════════════════════════ النوايا ═══════════════════════════

  // ═══════════════════════════ الاستخراج ═══════════════════════════

  // ───────────────────── التاريخ والساعة (بدون أي افتراض) ─────────────────────

  /// يستخرج حقول ناقصة من رد قصير على سؤال استيضاح («٣٠٠» / «بكرة الساعة ٥
  /// العصر» / «مساء»)، بدل ما نعتمد إن الرد نفسه يكون أمر كامل.
  /// [expect] = الحقول الناقصة في العملية المعلّقة.
  static Map<String, dynamic> extractSlots(String raw,
      {Set<String> expect = const {}, int? hourHint}) {
    final n = normalize(raw);
    final w = n.split(' ').where((e) => e.isNotEmpty).toList();
    final nums = _numbersIn(w);
    final qu = _quantityUnit(w);
    final dt = _dateTimeOf(n, w, nums, wantTime: true, hourHint: hourHint);
    final f = <String, dynamic>{};
    if (dt.date != null) f['due_date'] = dt.date;
    if (dt.time != null) f['time'] = dt.time;
    if (dt.hourRaw != null) f['time_hour_raw'] = dt.hourRaw;
    final used = <int>{...dt.used, if (qu != null) ...qu.indices};
    final rest = nums.where((x) => !used.contains(x.start)).toList();
    if (expect.contains('time') &&
        dt.time == null &&
        dt.hourRaw == null &&
        rest.length == 1 &&
        _isInt(rest.first.value) &&
        rest.first.value >= 1 &&
        rest.first.value <= 12) {
      f['time_hour_raw'] = rest.first.value.toInt();
    }
    if (expect.contains('confirm_overpay') &&
        RegExp(r'(^| )(ايوه|اه|اكيد|تمام|ماشي|نعم|اوكي|سجلها|اكد|اكدها)( |$)')
            .hasMatch(n)) {
      f['confirm_overpay'] = true;
    }
    if (expect.contains('opening_direction')) {
      final d = _balanceDirection(n, w);
      if (d != null) f['opening_direction'] = d;
    }
    if (expect.contains('amount') && rest.isNotEmpty) {
      final a = _pickAmount(n, w, rest);
      if (a != null) f['amount'] = a;
    }
    if (expect.contains('person') || expect.contains('employee_name')) {
      final names = _names(w, nums, used);
      if (names.isNotEmpty) {
        f['person'] = names.first;
        if (names.length > 1) f['people'] = names;
      }
    }
    return f;
  }

  // ═══════════════════════════ الثقة والتوضيح ═══════════════════════════

  static double _amt(Map<String, dynamic> f) =>
      (f['amount'] as num?)?.toDouble() ?? 0;

  static bool _isConfident(String intent, Map<String, dynamic> f) {
    final hasName = (f['person'] as String?)?.isNotEmpty == true;
    switch (intent) {
      case 'supplier_delivery':
        return hasName && f['due_date'] != null && f['time'] != null;
      case 'mark_attendance':
      case 'add_supplier':
      case 'mark_delivery_received':
        return hasName;
      case 'add_advance':
      case 'add_deduction':
      case 'add_bonus':
      case 'add_supplier_payment':
        return hasName && _amt(f) > 0;
      case 'record_purchase':
        return hasName && _amt(f) > 0;
      case 'add_employee':
        return hasName;
      case 'add_customer':
        return hasName;
      case 'customer_charge':
      case 'customer_payment':
        return hasName && _amt(f) > 0;
      case 'customer_promise':
        return hasName && f['due_date'] != null && f['time'] != null;
      case 'create_commitment':
        // لازم يوم + ساعة صريحين — مفيش افتراض «بكرة» ولا ساعة من عندنا.
        return f['due_date'] != null && f['time'] != null;
      case 'add_rule':
        return true;
      default:
        return false;
    }
  }

  static String? _clarify(String intent, Map<String, dynamic> f) {
    switch (intent) {
      case 'mark_attendance':
        return '❓ محتاج اسم الموظف.';
      case 'add_advance':
      case 'add_deduction':
      case 'add_bonus':
        return '❓ محتاج اسم الموظف والمبلغ.';
      case 'add_supplier_payment':
        return '❓ محتاج اسم المورد والمبلغ المدفوع.';
      case 'record_purchase':
        final who = (f['person'] as String?) ?? '';
        if (who.isEmpty) return '❓ محتاج اسم المورد وقيمة التوريد.';
        final q = f['purchase_quantity'] == null
            ? ''
            : ' (${f['purchase_quantity']} ${f['purchase_unit'] ?? ''} ${f['purchase_item'] ?? ''})'
                .replaceAll(RegExp(r'\s+'), ' ');
        return '❓ كام إجمالي قيمة التوريد من $who$q؟ (أو سعر الوحدة)';
      case 'add_customer':
        return '❓ محتاج اسم العميل.';
      case 'customer_charge':
        return '❓ محتاج اسم العميل والمبلغ اللي هيتضاف عليه.';
      case 'customer_payment':
        return '❓ محتاج اسم العميل والمبلغ اللي دفعه.';
      case 'customer_promise':
      case 'supplier_delivery':
      case 'create_commitment':
        return null; // المتحكّم بيسأل عن الناقص بالظبط (اسم/يوم/ساعة).
      case 'add_supplier':
      case 'mark_delivery_received':
        return '❓ محتاج اسم المورد.';
      default:
        return null;
    }
  }

  // ═══════════════════════════ قواميس ═══════════════════════════

}
