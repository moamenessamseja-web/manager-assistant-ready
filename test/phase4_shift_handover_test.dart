import 'package:flutter_test/flutter_test.dart';
import 'package:manager_assistant/models/commitment.dart';
import 'package:manager_assistant/models/customer.dart';
import 'package:manager_assistant/models/employee.dart';
import 'package:manager_assistant/models/shift.dart';
import 'package:manager_assistant/models/shortage.dart';
import 'package:manager_assistant/models/supplier.dart';
import 'package:manager_assistant/services/backup_codec.dart';
import 'package:manager_assistant/services/closing_service.dart';
import 'package:manager_assistant/services/day_start_prefs.dart';
import 'package:manager_assistant/services/shift_handover.dart';
import 'package:manager_assistant/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// المرحلة ٤: بداية اليوم بالدقيقة، قفل الشيفت بالفرق والسبب، حقول الشيفت
/// الاختيارية (توافق مع القديم)، وورقة التسليم.
Shift openShift({double cash = 100, double cashSales = 500, DateTime? at}) {
  final s = ClosingService.startShift([],
      id: 'sh1', name: 'صباحي', openingCash: cash, now: at ?? DateTime(2026, 11, 21, 9));
  s.cashSales = cashSales;
  return s;
}

ShiftTotals closeIt(Shift s, {double? counted, String note = ''}) {
  ClosingService.closeShift(s,
      now: DateTime(2026, 11, 21, 17),
      countedCash: counted,
      note: note,
      employees: [],
      suppliers: [],
      customers: []);
  return s.snapshot!;
}

void main() {
  group('بداية اليوم التشغيلي بالدقيقة', () {
    test('٥:٣٠: قبل بدقيقة = اليوم اللي فات، عند وبعد = نفس اليوم', () {
      String d(DateTime t) => ClosingService.businessDateOf(t, startHour: 5, startMinute: 30);
      expect(d(DateTime(2026, 11, 22, 5, 29)), '2026-11-21');
      expect(d(DateTime(2026, 11, 22, 5, 30)), '2026-11-22');
      expect(d(DateTime(2026, 11, 22, 5, 31)), '2026-11-22');
    });

    test('الدقيقة الافتراضية ٠: السلوك القديم زي ما هو', () {
      expect(ClosingService.businessDateOf(DateTime(2026, 11, 22, 4, 59)), '2026-11-21');
      expect(ClosingService.businessDateOf(DateTime(2026, 11, 22, 5, 0)), '2026-11-22');
      expect(ClosingService.dayStart('2026-11-22'), DateTime(2026, 11, 22, 5));
    });

    test('بداية ونهاية اليوم بالدقيقة', () {
      expect(ClosingService.dayStart('2026-11-22', startHour: 5, startMinute: 30),
          DateTime(2026, 11, 22, 5, 30));
      expect(ClosingService.dayEnd('2026-11-22', startHour: 5, startMinute: 30),
          DateTime(2026, 11, 23, 5, 29, 59, 999));
    });

    test('فتح الشيفت بيستخدم الدقيقة في تاريخ اليوم التشغيلي', () {
      final s = ClosingService.startShift([],
          id: 'a',
          name: 'ليلي',
          openingCash: 0,
          now: DateTime(2026, 11, 22, 5, 15),
          startHour: 5,
          startMinute: 30);
      expect(s.businessDate, '2026-11-21');
    });

    test('الإقفال اليومي: حدود اليوم بالدقيقة (حركة ٥:٢٠ مش من يوم ٢٢، و٦:٣٠ منه)', () {
      final e = Employee(
          id: 'e1', name: 'أحمد', role: '', startDate: DateTime(2026, 11, 1), salaryMonthly: 3000)
        ..advances.add(Advance(id: 'before', amount: 70, date: DateTime(2026, 11, 22, 5, 20)))
        ..advances.add(Advance(id: 'after', amount: 40, date: DateTime(2026, 11, 22, 6, 30)));
      final s = ClosingService.startShift([],
          id: 'sh1',
          name: 'صباحي',
          openingCash: 0,
          now: DateTime(2026, 11, 22, 5, 40),
          startHour: 5,
          startMinute: 30);
      ClosingService.closeShift(s,
          now: DateTime(2026, 11, 22, 6), employees: [e], suppliers: [], customers: []);
      final d = ClosingService.consolidate([s], '2026-11-22',
          newId: 'd',
          now: DateTime(2026, 11, 22, 7),
          startHour: 5,
          startMinute: 30,
          employees: [e],
          suppliers: [],
          customers: []);
      expect(d.outsideShifts.advances, 40);
    });

    test('تنسيق الوقت ص/م', () {
      expect(formatDayStart(0, 0), '12:00 ص');
      expect(formatDayStart(5, 30), '5:30 ص');
      expect(formatDayStart(12, 0), '12:00 م');
      expect(formatDayStart(17, 45), '5:45 م');
    });

    test('المفتاح الجديد في النسخ الاحتياطي (نوع صحيح)', () {
      expect(BackupKeys.scalars['business_day_start_minute'], 'i');
      expect(BackupKeys.scalars['business_day_start_hour'], 'i');
    });

    test('الحفظ والقراءة، والقيمة القديمة (ساعة بس) بتتحمّل بدقيقة ٠', () async {
      SharedPreferences.setMockInitialValues({'business_day_start_hour': 6});
      await StorageService.init();
      expect(DayStartPrefs.read().hour, 6);
      expect(DayStartPrefs.read().minute, 0);
      await DayStartPrefs.write(17, 45);
      expect(DayStartPrefs.read().hour, 17);
      expect(DayStartPrefs.read().minute, 45);
      expect(DayStartPrefs.read().label, '5:45 م');
    });
  });

  group('قفل الشيفت: الفرق وسببه', () {
    test('فرق من غير ملاحظة = مفيش قفل، والشيفت يفضل مفتوح تمامًا', () {
      final s = openShift(); // المتوقع ٦٠٠
      expect(() => closeIt(s, counted: 590), throwsA(isA<ClosingException>()));
      expect(s.isClosed, isFalse);
      expect(s.snapshot, isNull);
      expect(s.countedCash, isNull);
    });

    test('فرق مع ملاحظة = بيتقفل والفرق والسبب محفوظين', () {
      final s = openShift();
      final t = closeIt(s, counted: 590, note: 'سلفة نسيت أسجلها');
      expect(s.isClosed, isTrue);
      expect(s.variance(t), -10);
      expect(s.note, 'سلفة نسيت أسجلها');
    });

    test('ملاحظة مسافات بس = مش ملاحظة', () {
      final s = openShift();
      expect(() => closeIt(s, counted: 610, note: '   '), throwsA(isA<ClosingException>()));
      expect(s.isClosed, isFalse);
    });

    test('من غير فرق، أو من غير عدّ: الملاحظة اختيارية', () {
      final a = openShift();
      closeIt(a, counted: 600);
      expect(a.isClosed, isTrue);
      final b = openShift();
      closeIt(b);
      expect(b.isClosed, isTrue);
      final c = openShift();
      closeIt(c, counted: 600.004); // أقل من نص قرش = صفر
      expect(c.isClosed, isTrue);
    });

    test('varianceNeedsNote', () {
      expect(ClosingService.varianceNeedsNote(counted: null, expected: 100), isFalse);
      expect(ClosingService.varianceNeedsNote(counted: 100, expected: 100), isFalse);
      expect(ClosingService.varianceNeedsNote(counted: 99, expected: 100), isTrue);
      expect(ClosingService.varianceNeedsNote(counted: 101, expected: 100), isTrue);
    });
  });

  group('حقول الشيفت الاختيارية (توافق مع القديم)', () {
    test('شيفت من غير الحقول الجديدة: JSON ما فيهوش مفاتيحها', () {
      final j = openShift().toJson();
      expect(j.containsKey('participantIds'), isFalse);
      expect(j.containsKey('custodianId'), isFalse);
      expect(j.containsKey('plannedStartMinute'), isFalse);
      expect(j.containsKey('plannedEndMinute'), isFalse);
    });

    test('JSON قديم (من غير الحقول) بيتحمّل بقيم فاضية', () {
      final r = Shift.fromJson({
        'id': 'old',
        'businessDate': '2026-11-01',
        'name': 'صباحي',
        'openedAt': DateTime(2026, 11, 1, 8).toIso8601String(),
        'openingCash': 50,
      });
      expect(r.participantIds, isEmpty);
      expect(r.custodianId, isNull);
      expect(r.plannedStartMinute, isNull);
      expect(r.plannedEndMinute, isNull);
      expect(r.openingCash, 50);
    });

    test('الحقول الجديدة بترجع كاملة (roundtrip) ومعاها الباقي', () {
      final s = ClosingService.startShift([],
          id: 'n',
          name: 'مسائي',
          openingCash: 80,
          now: DateTime(2026, 11, 21, 15),
          participantIds: ['e1', 'e2'],
          custodianId: 'e2',
          plannedStartMinute: 15 * 60,
          plannedEndMinute: 23 * 60 + 30);
      closeIt(s, counted: 80);
      final r = Shift.fromJson(s.toJson());
      expect(r.participantIds, ['e1', 'e2']);
      expect(r.custodianId, 'e2');
      expect(r.plannedStartMinute, 900);
      expect(r.plannedEndMinute, 1410);
      expect(r.countedCash, 80);
      expect(r.snapshot, isNotNull);
    });
  });

  group('ورقة التسليم', () {
    test('الأرقام مشتقة: كاش، المتوقع/المعدود/الفرق، لك برّه/عليك، التزامات، نواقص', () {
      final s = openShift(); // افتتاحي ١٠٠ + مبيعات ٥٠٠
      final t = closeIt(s, counted: 590, note: 'عجز');
      final c = Customer(id: 'c1', name: 'حموده')
        ..addSale(CreditSale(id: 'cs', item: 'طلبات', total: 100, date: DateTime(2026, 11, 21, 11)))
        ..addPayment(CustomerPayment(id: 'cp', amount: 50, date: DateTime(2026, 11, 21, 12)));
      final su = Supplier(id: 's1', name: 'جمال', itemType: 'لبن')
        ..purchases.add(SupplierPurchase(id: 'pu', item: 'لبن', total: 300, date: DateTime(2026, 11, 21, 13)))
        ..payments.add(SupplierPayment(id: 'sp', amount: 80, date: DateTime(2026, 11, 21, 14)));
      final now = DateTime(2026, 11, 21, 17);
      final today = Commitment(
          id: 'm1',
          textOriginal: 'قسط',
          person: 'x',
          type: 'payment',
          dueDate: DateTime(2026, 11, 21, 20),
          remindAt: DateTime(2026, 11, 21, 19));
      final late = Commitment(
          id: 'm2',
          textOriginal: 'قديم',
          person: 'y',
          type: 'payment',
          dueDate: DateTime(2026, 11, 19, 10),
          remindAt: DateTime(2026, 11, 19, 9));
      final done = Commitment(
          id: 'm3',
          textOriginal: 'خلص',
          person: 'z',
          type: 'payment',
          status: 'done',
          dueDate: DateTime(2026, 11, 21, 10),
          remindAt: DateTime(2026, 11, 21, 9));
      final h = ShiftHandover.of(s,
          totals: t,
          customers: [c],
          suppliers: [su],
          commitments: [today, late, done],
          shortages: [
            ShortageItem(id: 'a', item: 'بن', createdAt: now),
            ShortageItem(id: 'b', item: 'سكر', status: ShortageItem.purchased, createdAt: now),
          ],
          now: now);
      expect(h.cashIn, 500);
      expect(h.cashOut, 0);
      expect(h.expected, 600);
      expect(h.counted, 590);
      expect(h.variance, -10);
      expect(h.balanced, isFalse);
      expect(h.receivables, 50);
      expect(h.suppliersDue, 220);
      expect(h.commitmentsToday, 1);
      expect(h.commitmentsOverdue, 1);
      expect(h.shortages, 1);
    });

    test('من غير عدّ: مفيش فرق ومتوازن', () {
      final s = openShift();
      final t = closeIt(s);
      final h = ShiftHandover.of(s,
          totals: t,
          customers: [],
          suppliers: [],
          commitments: [],
          shortages: [],
          now: DateTime(2026, 11, 21, 17));
      expect(h.variance, isNull);
      expect(h.balanced, isTrue);
      expect(h.receivables, 0);
    });
  });
}
