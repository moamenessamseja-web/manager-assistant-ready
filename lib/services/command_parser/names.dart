part of '../local_command_parser.dart';

// الأسماء والأدوار وكلمات الوقف.
// نقل حرفي من local_command_parser.dart (المرحلة 9) — بدون أي تغيير في المنطق.

/// أسماء الأشخاص: أي كلمة عربية متبقية بعد استبعاد الكلمات الوظيفية
/// والأرقام والوحدات والوظائف.
///
/// **مهم (إصلاح بَق تعدد الأسماء الوهمي):** بنرجّع أول مرشح دايمًا كاسم
/// أساسي، لكن ما بنضيفش مرشح تاني لقائمة «الأسماء المتعددة» إلا لو كان
/// متصل بالمرشح اللي قبله بواو عطف واحدة بالظبط («محمود و خالد و حسن»).
/// أي كلمة عربية فاضلة تانية في الجملة (زي اسم صنف «سكر» في «جاب 20 كيلو
/// سكر») بتتجاهل كاسم تاني بدل ما تتحوّل لشخص وهمي يتنفذ عليه نفس الأمر.
List<String> _names(
    List<String> w, List<_Num> nums, Set<int> extraUsed) {
  final used = <int>{...extraUsed};
  for (final num in nums) {
    used.add(num.start);
    used.add(num.end);
  }
  final candidates = <int, String>{};
  final attached = <int>{}; // مرشحين اتفصلت منهم «و» العطف الملتصقة
  for (var i = 0; i < w.length; i++) {
    if (used.contains(i)) continue;
    var tok = w[i];
    if (tok.length < 2) continue;
    // «محمود وخالد»: الواو ملتصقة بالاسم التاني — بنفصلها لو اللي قبله اسم
    // مرشح متجاور، إلا لو الكلمة اسم معروف يبدأ بواو (وليد/وائل...).
    if (tok.length >= 4 &&
        tok.startsWith('و') &&
        candidates.containsKey(i - 1) &&
        !_waNames.contains(tok)) {
      final rest = tok.substring(1);
      if (!_isStopToken(rest) &&
          !_units.contains(rest) &&
          !_roles.contains(rest) &&
          RegExp(r'^[\u0621-\u064A]{3,}$').hasMatch(rest)) {
        candidates[i] = rest;
        attached.add(i);
        continue;
      }
    }
    if (_isStopToken(tok)) continue;
    // بادئة شائعة ملتصقة: «لسالم» → «سالم»، «بأحمد» → «أحمد».
    tok = _stripClitic(tok);
    if (_isStopToken(tok)) continue;
    if (_units.contains(tok)) continue;
    if (_roles.contains(tok)) continue;
    if (!RegExp(r'^[\u0621-\u064A]{2,}$').hasMatch(tok)) continue;
    candidates[i] = tok;
  }
  if (candidates.isEmpty) {
    // «علي» كلمة وظيفية (على) واسم شخص شائع في نفس الوقت — لو مفيش أي
    // مرشح تاني، نعتبرها اسمًا بدل ما نتجاهل الأمر.
    return w.contains('علي') ? const ['علي'] : const [];
  }
  final indices = candidates.keys.toList()..sort();
  final out = <String>[candidates[indices.first]!];
  var last = indices.first;
  for (final i in indices.skip(1)) {
    if ((i == last + 2 && w[last + 1] == 'و') ||
        (i == last + 1 && attached.contains(i))) {
      out.add(candidates[i]!);
      last = i;
    } else {
      // مش متصلة بواو عطف مباشرة — كلمة فاضلة (غالبًا اسم صنف)، مش شخص
      // إضافي. نوقف هنا ونسيب الباقي.
      break;
    }
  }
  return out;
}

/// هل الكلمة كلمة وظيفية (تُستبعد من استخراج الأسماء)؟ بيراعي أل التعريف
/// الملتصقة بكلمة وظيفية معروفة أصلاً — زي «المورد» (= «مورد» + «ال»)،
/// «الموظف»، إلخ. مُطبَّق فقط لو الباقي بعد شطب «ال» كلمة وظيفية معروفة
/// بالفعل، عشان ما نتلفش أسماء أشخاص حقيقية بتبدأ بـ«ال» زي «الحسيني».
bool _isStopToken(String tok) {
  if (_stop.contains(tok) || _dateWords.contains(tok)) return true;
  if (tok.length > 4 && tok.startsWith('ال')) {
    final rest = tok.substring(2);
    if (_stop.contains(rest)) return true;
  }
  return false;
}

/// تقصّ اللاصقة الأمامية (ل/ب) من الكلمة الملتصقة (زي «لسالم» → «سالم»)
/// بشرط ألا تكون الكلمة نفسها كلمة معروفة، وأن يبقى منها اسم معقول.
String _stripClitic(String tok) {
  if (tok.length >= 5 && (tok.startsWith('ل') || tok.startsWith('ب'))) {
    final rest = tok.substring(1);
    if (rest.length >= 3 && RegExp(r'^[\u0621-\u064A]+$').hasMatch(rest))
      return rest;
  }
  return tok;
}

String? _roleIn(List<String> w) {
  for (final t in w) {
    if (_roles.contains(t)) return t;
  }
  return null;
}
