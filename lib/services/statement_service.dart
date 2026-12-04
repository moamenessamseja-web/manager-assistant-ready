import '../design/format.dart';
import '../models/customer.dart';
import '../models/supplier.dart';

/// نوع كشف الحساب: مورد (اللي علينا له) أو عميل (اللي له علينا).
enum StatementKind { supplier, customer }

/// سطر في كشف الحساب. [charge] بيزوّد الرصيد (توريد / بيع آجل)،
/// و[payment] بينقّصه (دفعة / تحصيل).
class StatementRow {
  final DateTime date;
  final String label;
  final double charge;
  final double payment;

  const StatementRow({
    required this.date,
    required this.label,
    this.charge = 0,
    this.payment = 0,
  });
}

/// كشف حساب لفترة محددة. الرصيد المتبقي = رصيد سابق + الزيادات − المدفوعات،
/// محسوب لآخر يوم في الفترة (الحركات بعد الفترة مش داخلة).
class AccountStatement {
  final StatementKind kind;
  final String partyName;

  /// أول يوم في الفترة (شامل).
  final DateTime from;

  /// آخر يوم في الفترة (شامل).
  final DateTime to;
  final DateTime issuedAt;

  /// الرصيد قبل بداية الفترة (الموجب = رصيد مستحق على الطرف الأضعف حسب النوع).
  final double opening;
  final List<StatementRow> rows;

  const AccountStatement({
    required this.kind,
    required this.partyName,
    required this.from,
    required this.to,
    required this.issuedAt,
    required this.opening,
    required this.rows,
  });

  bool get isSupplier => kind == StatementKind.supplier;

  /// إجمالي التوريدات (مورد) أو المبيعات الآجلة (عميل) داخل الفترة.
  double get totalCharges => rows.fold(0.0, (s, r) => s + r.charge);

  /// إجمالي المدفوعات (مورد) أو المحصّل (عميل) داخل الفترة.
  double get totalPayments => rows.fold(0.0, (s, r) => s + r.payment);

  /// الرصيد المتبقي في آخر الفترة. الموجب: مستحق للمورد علينا / مستحق لنا على العميل.
  double get closing => opening + totalCharges - totalPayments;

  bool get isSettled => closing.abs() < 0.005;
}

class StatementService {
  StatementService._();

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// كشف حساب مورد. الرصيد القديم المختصر (`totalOwed`) بيدخل في الرصيد السابق دايمًا.
  static AccountStatement forSupplier(
    Supplier s, {
    required DateTime from,
    required DateTime to,
    DateTime? now,
  }) {
    final f = _day(from);
    final t = _day(to);
    final end = DateTime(t.year, t.month, t.day + 1);
    var opening = s.totalOwed;
    final rows = <StatementRow>[];
    for (final p in s.purchases) {
      if (p.date.isBefore(f)) {
        opening += p.total;
      } else if (p.date.isBefore(end)) {
        final q = p.quantityLabel;
        rows.add(StatementRow(
          date: p.date,
          label: 'توريد ${p.item}${q.isEmpty ? '' : ' $q'}',
          charge: p.total,
        ));
      }
    }
    for (final p in s.payments) {
      if (p.date.isBefore(f)) {
        opening -= p.amount;
      } else if (p.date.isBefore(end)) {
        rows.add(StatementRow(
          date: p.date,
          label: p.method.isEmpty ? 'دفعة' : 'دفعة (${p.method})',
          payment: p.amount,
        ));
      }
    }
    rows.sort((a, b) => a.date.compareTo(b.date));
    return AccountStatement(
      kind: StatementKind.supplier,
      partyName: s.name,
      from: f,
      to: t,
      issuedAt: now ?? DateTime.now(),
      opening: opening,
      rows: rows,
    );
  }

  /// كشف حساب عميل. الأرصدة الافتتاحية (المعلّمة opening) بتدخل في الرصيد السابق
  /// دايمًا، وباقي الحركات حسب تاريخها.
  static AccountStatement forCustomer(
    Customer c, {
    required DateTime from,
    required DateTime to,
    DateTime? now,
  }) {
    final f = _day(from);
    final t = _day(to);
    final end = DateTime(t.year, t.month, t.day + 1);
    var opening = 0.0;
    final rows = <StatementRow>[];
    for (final s in c.sales) {
      if (s.isOpening || s.date.isBefore(f)) {
        opening += s.total;
      } else if (s.date.isBefore(end)) {
        final q = s.quantity == null
            ? ''
            : ' ${s.quantity!.toStringAsFixed(s.quantity! % 1 == 0 ? 0 : 1)} ${s.unit}'
                .trimRight();
        rows.add(StatementRow(
          date: s.date,
          label: 'بيع آجل — ${s.item}$q',
          charge: s.total,
        ));
      }
    }
    for (final p in c.payments) {
      if (p.opening || p.date.isBefore(f)) {
        opening -= p.amount;
      } else if (p.date.isBefore(end)) {
        rows.add(StatementRow(
          date: p.date,
          label: p.note.isEmpty ? 'دفعة' : 'دفعة — ${p.note}',
          payment: p.amount,
        ));
      }
    }
    rows.sort((a, b) => a.date.compareTo(b.date));
    return AccountStatement(
      kind: StatementKind.customer,
      partyName: c.name,
      from: f,
      to: t,
      issuedAt: now ?? DateTime.now(),
      opening: opening,
      rows: rows,
    );
  }

  // ── فترات جاهزة ────────────────────────────────────────────

  static ({DateTime from, DateTime to}) thisMonth(DateTime now) =>
      (from: DateTime(now.year, now.month, 1), to: _day(now));

  static ({DateTime from, DateTime to}) lastMonth(DateTime now) => (
        from: DateTime(now.year, now.month - 1, 1),
        to: DateTime(now.year, now.month, 0),
      );

  static ({DateTime from, DateTime to}) last30Days(DateTime now) =>
      (from: DateTime(now.year, now.month, now.day - 29), to: _day(now));

  static ({DateTime from, DateTime to}) allTime(DateTime now) =>
      (from: DateTime(2000, 1, 1), to: _day(now));

  // ── النص ───────────────────────────────────────────────────

  /// تاريخ قصير واضح: 3/10/2026
  static String shortDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

  /// وصف الرصيد المتبقي بالكلمات (مش باللون ولا بالعلامة بس) من وجهة نظر
  /// الطرف اللي هيستلم الكشف.
  static String closingLabel(AccountStatement st) {
    if (st.isSettled) return 'الحساب مسدّد';
    if (st.isSupplier) {
      return st.closing > 0 ? 'الرصيد المتبقي (مستحق لك عندنا)' : 'رصيد لنا عندك (دفعنا زيادة)';
    }
    return st.closing > 0 ? 'الرصيد المتبقي (عليك)' : 'رصيد لصالحك';
  }

  static String openingLabel(AccountStatement st) {
    if (st.opening >= 0) return 'رصيد سابق (قبل الفترة)';
    return st.isSupplier
        ? 'رصيد سابق (لنا عندك)'
        : 'رصيد سابق (لصالحك)';
  }

  /// أقصى عدد حركات في نص واتساب (الأحدث). الباقي بيتعدّ في الإجماليات.
  static const int maxTextRows = 50;

  /// نص الكشف الجاهز للمشاركة عبر واتساب. لازم يكون مطابق للمعاينة في الشاشة.
  static String renderText(AccountStatement st, {String businessName = ''}) {
    final b = StringBuffer();
    final biz = businessName.trim();
    if (biz.isNotEmpty) b.writeln('*$biz*');
    b.writeln(st.isSupplier ? '*كشف حساب مورد*' : '*كشف حساب عميل*');
    b.writeln('${st.isSupplier ? 'المورد' : 'العميل'}: ${st.partyName}');
    b.writeln('الفترة: من ${shortDate(st.from)} إلى ${shortDate(st.to)}');
    b.writeln('تاريخ إصدار الكشف: ${shortDate(st.issuedAt)}');
    b.writeln('────────────');
    if (st.opening.abs() >= 0.005) {
      b.writeln('${openingLabel(st)}: ${money(st.opening.abs())}');
    }
    b.writeln(
        '${st.isSupplier ? 'إجمالي التوريدات' : 'إجمالي المبيعات الآجلة'}: ${money(st.totalCharges)}');
    b.writeln('إجمالي المدفوعات: ${money(st.totalPayments)}');
    b.writeln('*${closingLabel(st)}: ${money(st.closing.abs())}*');
    if (st.rows.isNotEmpty) {
      b.writeln('────────────');
      b.writeln('الحركات:');
      final shown = st.rows.length > maxTextRows
          ? st.rows.sublist(st.rows.length - maxTextRows)
          : st.rows;
      if (shown.length < st.rows.length) {
        b.writeln('(آخر ${shown.length} حركة من ${st.rows.length})');
      }
      for (final r in shown) {
        final amt = r.charge > 0 ? '+ ${money(r.charge)}' : '− ${money(r.payment)}';
        b.writeln('• ${shortDate(r.date)} — ${r.label}: $amt');
      }
    }
    return b.toString().trimRight();
  }
}
