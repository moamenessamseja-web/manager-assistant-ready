import '../models/attendance_status.dart';
import '../models/employee.dart';

export '../models/attendance_status.dart';

class AttendanceRules {
  AttendanceRules._();

  /// مفتاح اليوم (YYYY-MM-DD) بنفس شكل مفاتيح `Employee.attendance`.
  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static AttendanceStatus statusOn(Employee e, String day) {
    if (e.attendance.contains(day)) return AttendanceStatus.present;
    if (e.isAbsentOn(day)) return AttendanceStatus.absent;
    return AttendanceStatus.unrecorded;
  }

  /// الموظف داخل في كشف اليوم ده: مش مؤرشف، وبدأ شغله في اليوم ده أو قبله.
  /// (مؤرشف لكن ليه حضور/غياب مسجّل في اليوم ده بيدخل برضه عشان السجل ما يضيعش.)
  static bool appliesOn(Employee e, String day) {
    final recorded = e.attendance.contains(day) || e.isAbsentOn(day);
    if (recorded) return true;
    if (e.archived) return false;
    return dayKey(e.startDate).compareTo(day) <= 0;
  }

  /// سبب منع تسجيل **حضور** في [day] (null = مسموح).
  static String? presentBlockedReason(Employee e, String day) {
    if (e.isAbsentOn(day)) {
      return '${e.name} متسجّل غايب في اليوم ده. ألغي سجل الغياب الأول (بسبب) وبعدين سجّل الحضور.';
    }
    return null;
  }

  /// سبب منع تسجيل **غياب** في [day] (null = مسموح).
  static String? absentBlockedReason(Employee e, String day) {
    if (e.attendance.contains(day)) {
      return '${e.name} متسجّل حاضر في اليوم ده. ألغي سجل الحضور الأول (بسبب) وبعدين سجّل الغياب.';
    }
    if (e.isAbsentOn(day)) return '${e.name} متسجّل غايب في اليوم ده بالفعل.';
    return null;
  }

  static DayAttendance forDay(List<Employee> employees, String day) {
    final present = <AttendanceRef>[], absent = <AttendanceRef>[], unrecorded = <AttendanceRef>[];
    for (final e in employees) {
      if (!appliesOn(e, day)) continue;
      final ref = AttendanceRef(e.id, e.name);
      switch (statusOn(e, day)) {
        case AttendanceStatus.present:
          present.add(ref);
        case AttendanceStatus.absent:
          absent.add(ref);
        case AttendanceStatus.unrecorded:
          unrecorded.add(ref);
      }
    }
    return DayAttendance(present: present, absent: absent, unrecorded: unrecorded);
  }
}
