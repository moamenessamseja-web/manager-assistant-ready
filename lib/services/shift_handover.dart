import '../models/commitment.dart';
import '../models/customer.dart';
import '../models/shift.dart';
import '../models/shortage.dart';
import '../models/supplier.dart';
import 'commitment_groups.dart';

/// ورقة التسليم بعد قفل الشيفت. كلها أرقام **مشتقة** للعرض (مش حركة مالية ومش
/// بتدخل في أي حساب): كاش داخل/خارج، المتوقع/المعدود/الفرق، لك برّه/عليك،
/// التزامات النهارده، وعدد النواقص.
class ShiftHandover {
  final double cashIn;
  final double cashOut;
  final double expected;
  final double? counted;
  final double? variance;
  final double receivables;
  final double suppliersDue;
  final int commitmentsToday;
  final int commitmentsOverdue;
  final int shortages;

  const ShiftHandover({
    required this.cashIn,
    required this.cashOut,
    required this.expected,
    required this.counted,
    required this.variance,
    required this.receivables,
    required this.suppliersDue,
    required this.commitmentsToday,
    required this.commitmentsOverdue,
    required this.shortages,
  });

  /// الفرق صفر (أو ما اتعدّش).
  bool get balanced {
    final v = variance;
    return v == null || v.abs() < 0.005;
  }

  static ShiftHandover of(
    Shift shift, {
    required ShiftTotals totals,
    required List<Customer> customers,
    required List<Supplier> suppliers,
    required List<Commitment> commitments,
    required List<ShortageItem> shortages,
    required DateTime now,
  }) {
    var recv = 0.0;
    for (final c in customers) {
      if (c.balanceDue > 0) recv += c.balanceDue;
    }
    var due = 0.0;
    for (final s in suppliers) {
      if (!s.archived) due += s.balanceDue;
    }
    final groups = CommitmentGroups.of(commitments, now: now);
    return ShiftHandover(
      cashIn: totals.cashIn,
      cashOut: totals.cashOut,
      expected: shift.expectedCash(totals),
      counted: shift.countedCash,
      variance: shift.variance(totals),
      receivables: recv,
      suppliersDue: due,
      commitmentsToday: groups.today.length,
      commitmentsOverdue: groups.overdue.length,
      shortages: shortages.where((x) => x.isOutstanding).length,
    );
  }
}
