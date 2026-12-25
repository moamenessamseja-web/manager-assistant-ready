/// تطبيع النص العربي والأرقام — Dart خالص بلا أي اعتماد (طبقة design).
library;

const String _arabicDigits = '٠١٢٣٤٥٦٧٨٩';
const String _persianDigits = '۰۱۲۳۴۵۶۷۸۹';

/// تطبيع كامل: أرقام عربية/هندية → إنجليزية، إزالة التشكيل والتطويل،
/// توحيد الألف/التاء المربوطة/الياء، وتنظيف الترقيم.
String normalizeArabic(String input) {
  final b = StringBuffer();
  for (final ch in input.split('')) {
    final ai = _arabicDigits.indexOf(ch);
    final fi = _persianDigits.indexOf(ch);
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
