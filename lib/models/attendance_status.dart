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
