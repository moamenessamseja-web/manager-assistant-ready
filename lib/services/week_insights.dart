import '../models/employee.dart';
import '../models/shift.dart';

/// أكتر يوم مبيعات في الأسبوع.
class BestSalesDay {
  /// اليوم التشغيلي (YYYY-MM-DD).
  final String businessDate;
  final double amount;
  const BestSalesDay(this.businessDate, this.amount);

  /// اسم اليوم بالعربي (الاثنين=1 … الأحد=7 بنفس DateTime.weekday).
  String get weekdayName => WeekInsights.weekdayNameOf(businessDate);
}

/// أيام غياب موظف واحد (مسجّلة صراحةً) في فترة.
class EmployeeAbsences {
  final String name;
  final int days;
  const EmployeeAbsences(this.name, this.days);
}

/// إضافات تقرير الأسبوع: أكتر يوم مبيعات + أيام غياب كل موظف. حسابات للعرض
/// فقط من بيانات موجودة (لقطات الشيفتات المقفولة وسجل الغياب) — مفيش حركة
/// مالية ومفيش تخزين.
class WeekInsights {
  WeekInsights._();

  static const _weekdays = [
    'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد',
  ];

  static String weekdayNameOf(String yyyyMmDd) {
    final d = DateTime.tryParse(yyyyMmDd);
    if (d == null) return '';
    return _weekdays[d.weekday - 1];
  }

  /// أكتر يوم تشغيلي مبيعات بين [from] و[to] (شامل). المبيعات = كاش + آجل من
  /// لقطات الشيفتات **المقفولة** فقط (نفس مصدر كاش الأسبوع، فمفيش عدّ مزدوج).
  /// null لو مفيش مبيعات مسجّلة. التعادل: الأقدم.
  static BestSalesDay? bestSalesDay(List<Shift> shifts, String from, String to) {
    final byDay = <String, double>{};
    for (final s in shifts) {
      if (!s.isClosed) continue;
      if (s.businessDate.compareTo(from) < 0 || s.businessDate.compareTo(to) > 0) continue;
      final t = s.snapshot;
      if (t == null) continue;
      byDay[s.businessDate] = (byDay[s.businessDate] ?? 0) + t.cashSales + t.creditSales;
    }
    String? bestDay;
    var best = 0.0;
    final days = byDay.keys.toList()..sort();
    for (final d in days) {
      final v = byDay[d]!;
      if (v > best + 0.005) {
        best = v;
        bestDay = d;
      }
    }
    return bestDay == null ? null : BestSalesDay(bestDay, best);
  }

  /// عدد أيام الغياب **المسجّلة صراحةً** لكل موظف بين [fromDay] و[toDay]
  /// (YYYY-MM-DD، شامل). الغياب مش بيتحسب بالاستنتاج من «مفيش حضور». مؤرشف له
  /// غياب مسجّل في الفترة بيظهر برضه. مرتّب بالأكتر غيابًا ثم الاسم.
  static List<EmployeeAbsences> absences(List<Employee> employees, String fromDay, String toDay) {
    final out = <EmployeeAbsences>[];
    for (final e in employees) {
      final n = e.absences
          .where((a) => a.day.compareTo(fromDay) >= 0 && a.day.compareTo(toDay) <= 0)
          .map((a) => a.day)
          .toSet()
          .length;
      if (n > 0) out.add(EmployeeAbsences(e.name, n));
    }
    out.sort((a, b) {
      final c = b.days.compareTo(a.days);
      return c != 0 ? c : a.name.compareTo(b.name);
    });
    return out;
  }

  /// «مها 2 · أحمد 1» — للسطر.
  static String absencesLine(List<EmployeeAbsences> rows) =>
      rows.map((r) => '${r.name} ${r.days}').join(' · ');
}
