import 'package:flutter_test/flutter_test.dart';
import 'package:manager_assistant/models/employee.dart';
import 'package:manager_assistant/models/shift.dart';
import 'package:manager_assistant/services/attendance_rules.dart';
import 'package:manager_assistant/services/closing_service.dart';
import 'package:manager_assistant/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// المرحلة ٤ (دفعة ٢): سطر التسليم، الغياب المسجّل صراحةً (منطق موحّد)،
/// كشف الحضور في الإقفال اليومي، وإعادة فتح الشيفت/اليوم بسجل تصحيحات.
String fmt(double v) => v.toStringAsFixed(0);

Employee emp(String id, String name, {DateTime? start}) =>
    Employee(id: id, name: name, role: '', startDate: start ?? DateTime(2026, 11, 1), salaryMonthly: 3000);

/// شيفت متقفل بكاش معدود = المتوقع (مفيش فرق ⇒ مفيش ملاحظة).
Shift closed(List<Shift> all, String id, DateTime open, DateTime close,
    {double cash = 100, double sales = 500}) {
  final s = ClosingService.startShift(all, id: id, name: id, openingCash: cash, now: open);
  s.cashSales = sales;
  ClosingService.closeShift(s,
      now: close, countedCash: cash + sales, employees: [], suppliers: [], customers: []);
  return s;
}

void main() {
  group('سطر التسليم «اتقفل على X وبتفتح بـ Y (فرق Z)»', () {
    test('مفيش شيفت مقفول = مفيش سطر', () {
      expect(ClosingService.openingHandoverLine([], 100, fmt: fmt), isNull);
    });

    test('نفس الرقم = من غير فرق، وأقل = عجز، وأكتر = زيادة', () {
      final s1 = closed([], 'a', DateTime(2026, 11, 21, 9), DateTime(2026, 11, 21, 17)); // معدود 600
      expect(ClosingService.openingHandoverLine([s1], 600, fmt: fmt),
          'اتقفل على 600 وبتفتح بـ 600 (من غير فرق)');
      expect(ClosingService.openingHandoverLine([s1], 550, fmt: fmt),
          'اتقفل على 600 وبتفتح بـ 550 (عجز 50)');
      expect(ClosingService.openingHandoverLine([s1], 650, fmt: fmt),
          'اتقفل على 600 وبتفتح بـ 650 (زيادة 50)');
    });
  });

  group('الغياب المسجّل صراحةً + المنطق الموحّد', () {
    test('مفيش حضور ومفيش غياب مسجّل = لسه ما اتسجلش (مش غياب)', () {
      final e = emp('e1', 'أحمد');
      expect(AttendanceRules.statusOn(e, '2026-11-21'), AttendanceStatus.unrecorded);
    });

    test('تسجيل الغياب + رفض التعارض مع الحضور في الاتجاهين', () {
      final e = emp('e1', 'أحمد');
      expect(e.markAbsence('2026-11-21', note: 'مريض'), isNotNull);
      expect(AttendanceRules.statusOn(e, '2026-11-21'), AttendanceStatus.absent);
      expect(e.markAbsence('2026-11-21'), isNull); // مكرر
      expect(AttendanceRules.presentBlockedReason(e, '2026-11-21'), isNotNull);

      final f = emp('e2', 'سعيد');
      f.markAttendance(DateTime(2026, 11, 22, 9));
      expect(f.markAbsence('2026-11-22'), isNull);
      expect(AttendanceRules.absentBlockedReason(f, '2026-11-22'), isNotNull);
      expect(f.absences, isEmpty);
    });

    test('JSON: الغياب بيرجع كامل، والنسخة القديمة من غير الحقل بتتقري فاضية', () {
      final e = emp('e1', 'أحمد')..markAbsence('2026-11-21', note: 'مريض');
      final back = Employee.fromJson(e.toJson());
      expect(back.absences.single.day, '2026-11-21');
      expect(back.absences.single.note, 'مريض');
      final old = emp('e3', 'قديم').toJson()..remove('absences');
      expect(Employee.fromJson(old).absences, isEmpty);
      expect(emp('e4', 'جديد').toJson().containsKey('absences'), isFalse);
    });

    test('كشف اليوم: حاضر / غايب مسجّل / لسه ما اتسجلش — والمؤرشف والجاي مالهمش كشف', () {
      final present = emp('p', 'حاضر')..markAttendance(DateTime(2026, 11, 21, 9));
      final absent = emp('a', 'غايب')..markAbsence('2026-11-21');
      final none = emp('n', 'ما اتسجلش');
      final archived = emp('x', 'مؤرشف')..archived = true;
      final later = emp('l', 'لسه هيبدأ', start: DateTime(2026, 12, 1));
      final d = AttendanceRules.forDay([present, absent, none, archived, later], '2026-11-21');
      expect(d.present.map((r) => r.id), ['p']);
      expect(d.absent.map((r) => r.id), ['a']);
      expect(d.unrecorded.map((r) => r.id), ['n']);
    });
  });

  group('الإقفال اليومي: كشف الحضور واتغيّر بعد التجميع', () {
    DailyClosing consolidateWith(List<Shift> all, List<Employee> emps) => ClosingService.consolidate(
        all, '2026-11-21',
        newId: 'd1', now: DateTime(2026, 11, 21, 18), employees: emps, suppliers: [], customers: []);

    test('التجميع بيحفظ الكشف، وتسجيل غياب بعده بيخلّي الإقفال قديم', () {
      final s1 = closed([], 'a', DateTime(2026, 11, 21, 9), DateTime(2026, 11, 21, 17));
      final e = emp('e1', 'أحمد');
      final d = consolidateWith([s1], [e]);
      expect(d.attendance!.unrecorded.single.id, 'e1');
      expect(ClosingService.isDailyStale(d, [s1], employees: [e]), isFalse);

      e.markAbsence('2026-11-21');
      expect(ClosingService.isDailyStale(d, [s1], employees: [e]), isTrue);
    });

    test('إقفال قديم من غير كشف حضور مابيتأثرش، وJSON بيرجع بالكشف', () {
      final s1 = closed([], 'a', DateTime(2026, 11, 21, 9), DateTime(2026, 11, 21, 17));
      final e = emp('e1', 'أحمد')..markAbsence('2026-11-21');
      final d = consolidateWith([s1], [e]);
      final back = DailyClosing.fromJson(d.toJson());
      expect(back.attendance!.absent.single.name, 'أحمد');

      final oldJson = d.toJson()..remove('attendance');
      final old = DailyClosing.fromJson(oldJson);
      expect(old.attendance, isNull);
      expect(ClosingService.isDailyStale(old, [s1], employees: [emp('z', 'زيد')]), isFalse);
    });
  });

  group('إعادة فتح الشيفت', () {
    test('المسموح آخر شيفت مقفول بس وطالما مفيش شيفت مفتوح', () {
      final s1 = closed([], 'a', DateTime(2026, 11, 21, 9), DateTime(2026, 11, 21, 12));
      final s2 = closed([s1], 'b', DateTime(2026, 11, 21, 13), DateTime(2026, 11, 21, 17));
      final all = [s1, s2];
      expect(ClosingService.canReopenShift(all, s2), isTrue);
      expect(ClosingService.canReopenShift(all, s1), isFalse); // بعده شيفت
      final s3 = ClosingService.startShift(all,
          id: 'c', name: 'c', openingCash: 0, now: DateTime(2026, 11, 21, 18));
      expect(ClosingService.canReopenShift([...all, s3], s2), isFalse); // فيه مفتوح
      expect(() => ClosingService.reopenShift([...all, s3], s2), throwsA(isA<ClosingException>()));
    });

    test('بيمسح اللقطة والمعدود وملاحظة القفل، وبيسيب الحركات؛ والقفل الجديد من السجلات', () {
      final s = ClosingService.startShift([],
          id: 'a', name: 'صباحي', openingCash: 100, now: DateTime(2026, 11, 21, 9));
      s.cashSales = 500;
      ClosingService.closeShift(s,
          now: DateTime(2026, 11, 21, 17),
          countedCash: 590,
          note: 'عجز ١٠',
          employees: [],
          suppliers: [],
          customers: []);
      final before = Shift.fromJson(s.toJson());
      expect(before.snapshot, isNotNull);

      ClosingService.reopenShift([s], s);
      expect(s.isClosed, isFalse);
      expect(s.snapshot, isNull);
      expect(s.countedCash, isNull);
      expect(s.note, '');
      expect(s.cashSales, 500); // السجل فاضل

      // ملاحظة قديمة مابتعدّيش فرق جديد
      s.cashSales = 600;
      expect(
          () => ClosingService.closeShift(s,
              now: DateTime(2026, 11, 21, 18),
              countedCash: 650,
              employees: [],
              suppliers: [],
              customers: []),
          throwsA(isA<ClosingException>()));
      ClosingService.closeShift(s,
          now: DateTime(2026, 11, 21, 18),
          countedCash: 700,
          employees: [],
          suppliers: [],
          customers: []);
      expect(s.snapshot!.netCashMovement, 600); // محسوبة من الصفر: مبيعات ٦٠٠ مرة واحدة
      expect(before.snapshot!.netCashMovement, 500); // اللقطة القديمة سليمة في النسخة المحفوظة
    });

    test('سجل التصحيح بيحمل الشيفت كامل بلقطته، وقفل اليوم بيبقى قديم تلقائيًا', () async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
      final s = closed([], 'a', DateTime(2026, 11, 21, 9), DateTime(2026, 11, 21, 17));
      final d = ClosingService.consolidate([s], '2026-11-21',
          newId: 'd1', now: DateTime(2026, 11, 21, 18), employees: [], suppliers: [], customers: []);
      expect(ClosingService.isDailyStale(d, [s]), isFalse);

      final before = Shift.fromJson(s.toJson());
      final a = ClosingService.reopenShiftAudit(before,
          id: 'au1', reason: 'غلط في العد', at: DateTime(2026, 11, 21, 19), summary: 'إقفال a');
      await StorageService.addAudit(a);
      ClosingService.reopenShift([s], s);

      final log = StorageService.auditLog().single;
      expect(log.action, 'reopen');
      expect(log.ownerType, 'shift');
      expect(log.reason, 'غلط في العد');
      expect(log.original['snapshot'], isNotNull);
      expect(log.original['closedAt'], isNotNull);
      expect(ClosingService.isDailyStale(d, [s]), isTrue);
    });
  });

  group('إعادة فتح اليوم المجمّع', () {
    test('المسموح آخر يوم بس وطالما مفيش شيفت مفتوح', () async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
      final s1 = closed([], 'a', DateTime(2026, 11, 21, 9), DateTime(2026, 11, 21, 17));
      final d = ClosingService.consolidate([s1], '2026-11-21',
          newId: 'd1', now: DateTime(2026, 11, 21, 18), employees: [], suppliers: [], customers: []);
      expect(ClosingService.canReopenDay([s1], d), isTrue);

      final s2 = closed([s1], 'b', DateTime(2026, 11, 22, 9), DateTime(2026, 11, 22, 17));
      expect(ClosingService.canReopenDay([s1, s2], d), isFalse); // فيه يوم بعده

      final open = ClosingService.startShift([s1],
          id: 'c', name: 'c', openingCash: 0, now: DateTime(2026, 11, 21, 18));
      expect(ClosingService.canReopenDay([s1, open], d), isFalse);

      // التنفيذ: التصحيح الأول ثم شيل التجميع؛ الشيفتات تفضل مقفولة
      await StorageService.saveDailyClosing(d);
      await StorageService.addAudit(ClosingService.reopenDayAudit(d,
          id: 'au2', reason: 'غلط', at: DateTime(2026, 11, 21, 19), summary: 'يوم'));
      await StorageService.removeDailyClosing('d1');
      expect(StorageService.dailyClosings(), isEmpty);
      expect(s1.isClosed, isTrue);
      final log = StorageService.auditLog().single;
      expect(log.ownerType, 'day');
      expect(log.original['shiftIds'], ['a']);
    });
  });
}
