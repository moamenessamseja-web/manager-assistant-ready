part of '../local_command_parser.dart';

// الأرقام والمبالغ والكميات والوحدات.
// نقل حرفي من local_command_parser.dart (المرحلة 9) — بدون أي تغيير في المنطق.

/// كل الأرقام في النص (أرقام فعلية + كلمات أعداد) مع موضعها.
/// يُرجّع قائمة [Num] مرتبة حسب الظهور.
List<_Num> _numbersIn(List<String> w) {
  final out = <_Num>[];
  for (var i = 0; i < w.length; i++) {
    final tok = w[i];
    // رقم صريح (مع احتمال بادئة «ب»)
    final dm = RegExp(r'^ب?(\d+(?:\.\d+)?)$').firstMatch(tok);
    if (dm != null) {
      out.add(_Num(double.parse(dm.group(1)!), i, i));
      continue;
    }
    // كلمة عدد (مع احتمال بادئة «ب»)
    final word =
        tok.startsWith('ب') && tok.length > 2 && !_numWords.containsKey(tok)
            ? tok.substring(1)
            : tok;
    if (_numDirect.containsKey(word)) {
      out.add(_Num(_numDirect[word]!, i, i));
      continue;
    }
    final base = _numWords[word];
    if (base != null) {
      if (i + 1 < w.length && _numMult.containsKey(w[i + 1])) {
        out.add(_Num(base * _numMult[w[i + 1]]!, i, i + 1));
        i++;
      } else {
        out.add(_Num(base, i, i));
      }
      continue;
    }
    if (_numMult.containsKey(word)) {
      out.add(_Num(_numMult[word]!, i, i));
    }
  }
  return out;
}

/// اختيار المبلغ المالي: الأوضح أولاً، ومن غير تخمين.
/// 1) رقم متبوع بـ «جنيه/ج/قرش/ريال/دولار».
/// 2) رقم ببادئة «ب» (زي «ب2000»).
/// 3) رقم واحد فقط في الجملة.
/// 4) أكبر عدد من كلمات الأعداد (زي «خمسة آلاف» = 5000).
double? _pickAmount(String n, List<String> w, List<_Num> nums) {
  if (nums.isEmpty) return null;
  const markers = {
    'جنيه',
    'ج',
    'قرش',
    'ريال',
    'دولار',
    'بقيمه',
    'بمبلغ',
    'مبلغ'
  };
  for (final num in nums) {
    final after = num.end + 1 < w.length ? w[num.end + 1] : '';
    final before = num.start - 1 >= 0 ? w[num.start - 1] : '';
    if (markers.contains(after) || markers.contains(before)) return num.value;
    final raw = w[num.start];
    if (RegExp(r'^ب\d').hasMatch(raw)) return num.value;
  }
  if (nums.length == 1) return nums.first.value;
  // كلمات أعداد فقط (مفيش أرقام صريحة) → الأكبر هو المبلغ عادةً
  final hasDigits = nums.any((x) => RegExp(r'\d').hasMatch(w[x.start]));
  if (!hasDigits) {
    return nums.map((e) => e.value).reduce((a, b) => a > b ? a : b);
  }
  return null;
}

/// كمية + وحدة (زي «20 كيلو»).
_QuantityUnit? _quantityUnit(List<String> w) {
  for (var i = 1; i < w.length; i++) {
    if (_units.contains(w[i])) {
      final prev = w[i - 1];
      final m = RegExp(r'^ب?(\d+(?:\.\d+)?)$').firstMatch(prev);
      if (m != null) {
        return _QuantityUnit(double.parse(m.group(1)!), w[i], {i - 1, i});
      }
      final base = _numWords[prev];
      if (base != null) return _QuantityUnit(base, w[i], {i - 1, i});
    }
  }
  return null;
}

bool _isInt(double v) => v == v.roundToDouble();

/// فهرس كلمة الصنف: أول كلمة عربية بعد «كمية + وحدة» ولا تكون «من/ل/رقم».
int? _itemIndex(List<String> w, _QuantityUnit qu) {
  final idx = qu.indices.reduce((a, b) => a > b ? a : b) + 1;
  if (idx >= w.length) return null;
  final tok = w[idx];
  if (tok.length < 2 ||
      _isStopToken(tok) ||
      _units.contains(tok) ||
      _roles.contains(tok) ||
      _numWords.containsKey(tok) ||
      !RegExp(r'^[\u0621-\u064A]{2,}$').hasMatch(tok)) {
    return null;
  }
  return idx;
}

class _Num {
  final double value;
  final int start;
  final int end;
  const _Num(this.value, this.start, this.end);
}

/// كمية + وحدة + مواضعها.
class _QuantityUnit {
  final double quantity;
  final String unit;
  final Set<int> indices;
  const _QuantityUnit(this.quantity, this.unit, this.indices);
}
