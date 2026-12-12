import '../design/format.dart';
import '../models/shift.dart';
import 'shift_handover.dart';

/// سطر في الإيصال: بيان + قيمة.
class ReceiptRow {
  final String label;
  final String value;
  final bool bold;
  const ReceiptRow(this.label, this.value, {this.bold = false});
}

/// قسم في الإيصال (عنوان اختياري + أسطر).
class ReceiptSection {
  final String? title;
  final List<ReceiptRow> rows;
  const ReceiptSection(this.title, this.rows);
}

/// إيصال قفل الشيفت. **مصدر واحد** للنص وللصورة: الاتنين بيتبنوا من نفس
/// الأقسام، فمستحيل يختلفوا. أرقام للعرض فقط (مشتقة من لقطة القفل وورقة
/// التسليم) — مش حركة مالية ومش بتدخل في أي حساب.
class ClosingReceipt {
  static const poweredBy = 'إدارة وتنظيم بواسطة مساعد الإدارة';
  static const disclaimer = 'أرقام للعرض فقط — مش حركة مالية ومش داخلة في أي حساب.';

  final String businessName;
  final String title;
  final String closedAtLabel;
  final List<ReceiptSection> sections;
  final String note;

  const ClosingReceipt({
    required this.businessName,
    required this.title,
    required this.closedAtLabel,
    required this.sections,
    this.note = '',
  });

  /// [fmt] تنسيق المبلغ (الافتراضي: money بتاع التطبيق).
  factory ClosingReceipt.forShift(
    Shift shift,
    ShiftHandover h, {
    required String businessName,
    String? custodianName,
    String Function(double)? fmt,
  }) {
    String m(double v) => fmt != null ? fmt(v) : money(v);
    final v = h.variance;
    return ClosingReceipt(
      businessName: businessName,
      title: 'إيصال قفل — ${shift.name}',
      closedAtLabel: 'اتقفل ${arabicDateTime(shift.closedAt ?? DateTime.now())}',
      note: shift.note.trim(),
      sections: [
        ReceiptSection('الدرج', [
          ReceiptRow('كاش داخل', m(h.cashIn)),
          ReceiptRow('كاش خارج', m(h.cashOut)),
          ReceiptRow('المتوقع في الدرج', m(h.expected), bold: true),
          if (h.counted != null) ReceiptRow('المعدود فعليًا', m(h.counted!)),
          if (v != null)
            ReceiptRow(
                h.balanced ? 'الفرق' : (v > 0 ? 'الفرق (زيادة)' : 'الفرق (عجز)'),
                h.balanced ? 'مفيش فرق ✓' : m(v.abs()),
                bold: true),
        ]),
        ReceiptSection('الحسابات', [
          ReceiptRow('لك برّه (عملاء)', m(h.receivables)),
          ReceiptRow('عليك (موردين)', m(h.suppliersDue)),
        ]),
        ReceiptSection('اللي ورا الشيفت', [
          ReceiptRow('التزامات النهارده', '${h.commitmentsToday}'),
          if (h.commitmentsOverdue > 0) ReceiptRow('التزامات متأخرة', '${h.commitmentsOverdue}'),
          ReceiptRow('نواقص', '${h.shortages}'),
        ]),
        if (custodianName != null && custodianName.trim().isNotEmpty)
          ReceiptSection(null, [ReceiptRow('مسؤول العهدة', custodianName.trim())]),
      ],
    );
  }

  /// النص الجاهز للمشاركة (واتساب مثلًا).
  String toText() {
    final b = StringBuffer();
    b.writeln(businessName);
    b.writeln(title);
    b.writeln(closedAtLabel);
    for (final s in sections) {
      b.writeln('────────');
      if (s.title != null) b.writeln(s.title);
      for (final r in s.rows) {
        b.writeln('${r.label}: ${r.value}');
      }
    }
    if (note.isNotEmpty) {
      b.writeln('────────');
      b.writeln('ملاحظة: $note');
    }
    b.writeln('────────');
    b.writeln(disclaimer);
    b.write(poweredBy);
    return b.toString();
  }
}
