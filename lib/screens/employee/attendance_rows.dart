/// صفوف سجل الحضور والغياب (حساب خالص بلا واجهة).
library;

import '../../models/employee.dart';

/// صف حضور مبني على اليوم + أوقات الدخول/الخروج إن وُجدت.
class AttendanceRow {
  final String day;
  final DateTime? checkIn;
  final DateTime? checkOut;

  /// صف غياب مسجّل صراحةً (مش حضور).
  final bool absent;
  final String note;
  const AttendanceRow(
      {required this.day, this.checkIn, this.checkOut, this.absent = false, this.note = ''});
  bool get hasTime => checkIn != null || checkOut != null;
}

List<AttendanceRow> attendanceRows(Employee e) {
  final byDay = {for (final a in e.attendanceLog) a.day: a};
  final rows = [
    for (final day in e.attendance)
      AttendanceRow(day: day, checkIn: byDay[day]?.checkIn, checkOut: byDay[day]?.checkOut),
  ];
  for (final a in e.absences) {
    rows.add(AttendanceRow(day: a.day, absent: true, note: a.note));
  }
  rows.sort((a, b) => b.day.compareTo(a.day));
  return rows;
}
