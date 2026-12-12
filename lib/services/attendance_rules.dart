import '../models/employee.dart';

/// حالة موظف في يوم معيّن. **قاعدة واحدة لكل التطبيق**:
///  - [present]: مسجّل له حضور في اليوم ده.
///  - [absent]: مسجّل له **غياب صراحةً** (من شاشة الموظف).
///  - [unrecorded]: لا حضور ولا غياب مسجّل — **مش غياب**، لسه ما اتسجلش حاجة.
/// الغياب عمره ما بيتحسب بالاستنتاج من «مفيش حضور».
enum AttendanceStatus { present, absent, unrecorded }

/// موظف في كشف حضور يوم (معرّف + اسم وقت اللقطة).
class AttendanceRef {
  final String id;
  final String name;
  const AttendanceRef(this.id, this.name);

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  factory AttendanceRef.fromJson(Map<String, dynamic> j) =>
      AttendanceRef(j['id'] as String, (j['name'] ?? '') as String);
}

/// كشف يوم: مين حاضر، مين غايب (مسجّل)، ومين لسه ما اتسجلش.
class DayAttendance {
  final List<AttendanceRef> present;
  final List<AttendanceRef> absent;
  final List<AttendanceRef> unrecorded;
  const DayAttendance({
    this.present = const [],
    this.absent = const [],
    this.unrecorded = const [],
  });

  bool get isEmpty => present.isEmpty && absent.isEmpty && unrecorded.isEmpty;

  Set<String> get presentIds => present.map((r) => r.id).toSet();
  Set<String> get absentIds => absent.map((r) => r.id).toSet();

  Map<String, dynamic> toJson() => {
        'present': present.map((r) => r.toJson()).toList(),
        'absent': absent.map((r) => r.toJson()).toList(),
        'unrecorded': unrecorded.map((r) => r.toJson()).toList(),
      };

  factory DayAttendance.fromJson(Map<String, dynamic> j) {
    List<AttendanceRef> refs(String k) => ((j[k] as List?) ?? const [])
        .map((e) => AttendanceRef.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return DayAttendance(
        present: refs('present'), absent: refs('absent'), unrecorded: refs('unrecorded'));
  }
}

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
