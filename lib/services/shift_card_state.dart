import '../models/employee.dart';
import '../models/shift.dart';
import 'closing_service.dart';

/// حالة كارت الشيفت على الشاشة الأولى. دالة نقية (من غير UI) عشان تتختبر.
///  - open: فيه شيفت مفتوح ← «اقفل الشيفت».
///  - start: مفيش شيفت مفتوح ← «افتح شيفت».
///  - closeDay: مفيش مفتوح، وفيه شيفتات اتقفلت في اليوم التشغيلي الحالي واليوم
///    لسه ما اتجمّعش (أو اتغيّر بعد التجميع) ← «افتح شيفت» + «اقفل اليوم».
enum ShiftCardKind { open, start, closeDay }

class ShiftCardState {
  final ShiftCardKind kind;
  final Shift? open;
  const ShiftCardState._(this.kind, this.open);

  static ShiftCardState of(
    List<Shift> shifts,
    List<DailyClosing> dailies, {
    required DateTime now,
    required int startHour,
    int startMinute = 0,
    List<Employee>? employees,
  }) {
    final open = ClosingService.openShiftOf(shifts);
    if (open != null) return ShiftCardState._(ShiftCardKind.open, open);
    final date = ClosingService.businessDateOf(now, startHour: startHour, startMinute: startMinute);
    final closedToday =
        ClosingService.shiftsOfDay(shifts, date).where((s) => s.isClosed);
    if (closedToday.isEmpty) return const ShiftCardState._(ShiftCardKind.start, null);
    DailyClosing? daily;
    for (final d in dailies) {
      if (d.businessDate == date) daily = d;
    }
    if (daily == null || ClosingService.isDailyStale(daily, shifts, employees: employees)) {
      return const ShiftCardState._(ShiftCardKind.closeDay, null);
    }
    return const ShiftCardState._(ShiftCardKind.start, null);
  }
}
