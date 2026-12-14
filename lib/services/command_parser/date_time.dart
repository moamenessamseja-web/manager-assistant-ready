part of '../local_command_parser.dart';

// التاريخ والساعة (بدون أي افتراض).
// نقل حرفي من local_command_parser.dart (المرحلة 9) — بدون أي تغيير في المنطق.

/// يستخرج اليوم والساعة بدون أي افتراض. لو الساعة من غير تحديد صباح/مساء
/// بنرجّع [hourRaw] ونسأل، بدل ما نخمّن.
_DT _dateTimeOf(String n, List<String> w, List<_Num> nums,
    {bool wantTime = true, int? hourHint, bool pastBias = false}) {
  final r = _DT();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  DateTime addDays(int k) => DateTime(today.year, today.month, today.day + k);
  String ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  DateTime? day;
  // مبيعات/دفعات العملاء بتحصل في الماضي أو النهارده: «امبارح» و«٢٠ نوفمبر»
  // بيتفسّروا لأقرب تاريخ فات (مش السنة الجاية).
  if (pastBias) {
    if (n.contains('اول امس') || n.contains('اول امبارح')) {
      day = addDays(-2);
    } else if (w.contains('امبارح') || w.contains('امس')) {
      day = addDays(-1);
    }
  }
  if (day != null) {
    // اتحدد بالفعل (امبارح/أول امبارح)
  } else if (n.contains('بعد بكره')) {
    day = addDays(2);
  } else if (w.contains('بكره') || w.contains('غدا')) {
    day = addDays(1);
  } else if (w.contains('النهارده') ||
      w.contains('اليوم') ||
      w.contains('الليله')) {
    day = today;
  }
  if (day == null) {
    for (final x in nums) {
      final before = x.start > 0 ? w[x.start - 1] : '';
      final after = x.end + 1 < w.length ? w[x.end + 1] : '';
      if (before == 'بعد' &&
          (after == 'يوم' || after == 'ايام') &&
          _isInt(x.value) &&
          x.value > 0 &&
          x.value <= 365) {
        day = addDays(x.value.toInt());
        r.used.addAll([x.start, x.end]);
        break;
      }
    }
  }
  if (day == null && n.contains('بعد يومين')) day = addDays(2);
  if (day == null && n.contains('بعد اسبوع')) day = addDays(7);
  if (day == null) {
    for (final x in nums) {
      final after = x.end + 1 < w.length ? w[x.end + 1] : '';
      final m = _months[after];
      if (m != null && _isInt(x.value) && x.value >= 1 && x.value <= 31) {
        var cand = DateTime(today.year, m, x.value.toInt());
        if (pastBias) {
          if (cand.isAfter(today)) cand = DateTime(today.year - 1, m, x.value.toInt());
        } else if (cand.isBefore(today)) {
          cand = DateTime(today.year + 1, m, x.value.toInt());
        }
        day = cand;
        r.used.addAll([x.start, x.end]);
        break;
      }
    }
  }
  if (day == null) {
    for (var i = 0; i < w.length; i++) {
      final m = RegExp(r'^(\d{1,2})/(\d{1,2})$').firstMatch(w[i]);
      if (m == null) continue;
      final dd = int.parse(m.group(1)!);
      final mm = int.parse(m.group(2)!);
      if (mm < 1 || mm > 12 || dd < 1 || dd > 31) continue;
      var cand = DateTime(today.year, mm, dd);
      if (pastBias) {
        if (cand.isAfter(today)) cand = DateTime(today.year - 1, mm, dd);
      } else if (cand.isBefore(today)) {
        cand = DateTime(today.year + 1, mm, dd);
      }
      day = cand;
      r.used.add(i);
      break;
    }
  }
  if (day == null) {
    for (final t in w) {
      final wd = _weekdays[t];
      if (wd == null) continue;
      if (pastBias) {
        day = addDays(-((today.weekday - wd + 7) % 7));
      } else {
        var diff = (wd - today.weekday + 7) % 7;
        if (diff == 0) diff = 7;
        day = addDays(diff);
      }
      break;
    }
  }
  if (day != null) r.date = ymd(day);

  if (!wantTime) return r;

  String? pcat;
  for (final t in w) {
    if (_amWords.contains(t)) {
      pcat = 'am';
    } else if (_pmWords.contains(t)) {
      pcat = 'pm';
    } else if (_nightWords.contains(t)) {
      pcat = 'night';
    } else if (_noonWords.contains(t)) {
      pcat = 'noon';
    }
    if (pcat != null) break;
  }
  bool isPeriod(String t) =>
      _amWords.contains(t) ||
      _pmWords.contains(t) ||
      _nightWords.contains(t) ||
      _noonWords.contains(t);

  int? hour;
  var minute = 0;
  for (var i = 0; i < w.length; i++) {
    if (w[i] != 'الساعه' && w[i] != 'ساعه') continue;
    final x = nums.where((e) => e.start == i + 1).toList();
    if (x.isNotEmpty && _isInt(x.first.value)) {
      hour = x.first.value.toInt();
      r.used.addAll([x.first.start, x.first.end]);
      final ni = x.first.end + 1;
      if (ni < w.length) {
        if (w[ni] == 'ونص' || w[ni] == 'ونصف') {
          minute = 30;
        } else if (w[ni] == 'وربع') {
          minute = 15;
        } else if (w[ni] == 'وثلث') {
          minute = 20;
        }
      }
    }
    break;
  }
  if (hour == null) {
    for (final x in nums) {
      final after = x.end + 1 < w.length ? w[x.end + 1] : '';
      if (isPeriod(after) && _isInt(x.value) && x.value >= 0 && x.value <= 24) {
        hour = x.value.toInt();
        r.used.addAll([x.start, x.end]);
        break;
      }
    }
  }
  if (hour == null && pcat != null && hourHint != null) hour = hourHint;
  if (hour == null || hour > 24) return r;

  var h = hour;
  if (h == 24) h = 0;
  if (h == 0 || h >= 13) {
    // 24 ساعة صريحة — مفيش لبس.
  } else if (pcat == null) {
    r.hourRaw = h; // 1..12 من غير صباح/مساء → نسأل.
    return r;
  } else if (pcat == 'am') {
    if (h == 12) h = 0;
  } else if (pcat == 'pm') {
    if (h != 12) h += 12;
  } else if (pcat == 'noon') {
    if (h >= 1 && h <= 5) h += 12;
  } else if (pcat == 'night') {
    if (h == 12) {
      h = 0;
    } else if (h >= 6) {
      h += 12;
    }
  }
  r.time =
      '${h.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  return r;
}

/// رقم مع موضعه في قائمة الكلمات.
class _DT {
  String? date; // YYYY-MM-DD
  String? time; // HH:mm (24h)
  int? hourRaw; // ساعة 1..12 من غير صباح/مساء
  final Set<int> used = <int>{};
}
