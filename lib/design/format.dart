/// تنسيق عربي موحّد للأرقام والتواريخ — بلا أي اعتماد خارجي (لا intl).
/// الهدف (To Accio §5/§47): كل الأرقام المالية تظهر "3,500 ج" وكل التواريخ
/// "الخميس 8 أكتوبر · 09:05" في كل الشاشات، بدل DateTime.toString() الخام.
library;

import 'text_normalize.dart';

/// قراءة رقم من حقل نصي (أرقام عربية/إنجليزية). null لو فاضي/غلط.
double? parseMoney(String raw) =>
    double.tryParse(normalizeArabic(raw.trim()));

const List<String> _arMonths = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

/// weekday 1=الإثنين .. 7=الأحد
const List<String> _arWeekdays = [
  '', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد',
];

/// فاصل آلاف يدوي (يمنع الاعتماد على تنسيق النظام الذي قد يختلف).
String groupThousands(num value, {int decimals = 0}) {
  final negative = value < 0;
  final v = value.abs();
  final parts = v.toStringAsFixed(decimals).split('.');
  final intPart = parts[0];
  final buf = StringBuffer();
  for (int i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
    buf.write(intPart[i]);
  }
  var out = buf.toString();
  if (parts.length > 1 && (int.tryParse(parts[1]) ?? 0) != 0) {
    out = '$out.${parts[1]}';
  }
  return negative ? '-$out' : out;
}

/// مبلغ مالي بالجنيه: 3500 → "3,500 ج"
String money(num value, {String suffix = 'ج'}) {
  final negative = value < 0;
  final abs = negative ? -value : value;
  final hasFraction = (abs - abs.truncate()).abs() > 0.004;
  return '${negative ? '-' : ''}${groupThousands(abs, decimals: hasFraction ? 2 : 0)} $suffix';
}

/// تاريخ عربي واضح: "الخميس 8 أكتوبر 2026"
String arabicDate(DateTime d) =>
    '${_arWeekdays[d.weekday]} ${d.day} ${_arMonths[d.month - 1]} ${d.year}';

/// وقت 12 ساعة بصباح/مساء: "09:05 ص" / "05:30 م" (زي منبه الموبايل).
String clockTime12(DateTime d) {
  final pm = d.hour >= 12;
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${h.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} ${pm ? 'م' : 'ص'}';
}

/// تاريخ + وقت 12 ساعة: "الأحد 20 أكتوبر 2026 · 09:05 ص".
String arabicDateTime12(DateTime d) => '${arabicDate(d)} · ${clockTime12(d)}';

/// وقت 24 ساعة: "09:05"
String clockTime(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// تاريخ + وقت: "الخميس 8 أكتوبر · 09:05"
String arabicDateTime(DateTime d) => '${arabicDate(d)} · ${clockTime(d)}';

/// تاريخ مختصر: "8 أكتوبر 2026"
String shortDate(DateTime d) => '${d.day} ${_arMonths[d.month - 1]} ${d.year}';

/// فرق أيام **التقويم** بين [d] و[now] (موجب = [d] في المستقبل).
/// بيتحسب على تواريخ UTC عشان التوقيت الصيفي (يوم 23 أو 25 ساعة) ما يبوّظش العدّ.
int calendarDayDiff(DateTime d, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final a = DateTime.utc(d.year, d.month, d.day);
  final b = DateTime.utc(n.year, n.month, n.day);
  return a.difference(b).inDays;
}

/// «النهارده» / «امبارح» / «بكرة» / تاريخ كامل — للقوائم **على الشاشة بس**.
/// ممنوع في أي نص بيتحفظ أو بيتشارك (إيصال، كشف حساب، رسالة واتساب، نسخة احتياطية،
/// سجل التصحيحات): «النهارده» هناك هتبقى غلط بكرة.
String friendlyDate(DateTime d, {DateTime? now}) {
  switch (calendarDayDiff(d, now: now)) {
    case 0:
      return 'النهارده';
    case -1:
      return 'امبارح';
    case 1:
      return 'بكرة';
    default:
      return arabicDate(d);
  }
}

/// نفس [friendlyDate] + الوقت 24 ساعة: «النهارده · 09:05».
String friendlyDateTime(DateTime d, {DateTime? now}) =>
    '${friendlyDate(d, now: now)} · ${clockTime(d)}';

/// نفس [friendlyDate] + الوقت 12 ساعة: «بكرة · 09:05 ص».
String friendlyDateTime12(DateTime d, {DateTime? now}) =>
    '${friendlyDate(d, now: now)} · ${clockTime12(d)}';

/// اسم قديم (مستخدم في قاعدة الموظف): بقى بنفس كلمات [friendlyDate].
String relativeDay(DateTime d) => friendlyDate(d);
