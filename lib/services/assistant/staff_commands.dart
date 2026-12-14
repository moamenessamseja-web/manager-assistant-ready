part of '../assistant_controller.dart';

// أوامر الموظفين: إضافة، سلفة، خصم/مكافأة، حضور.
// نقل حرفي من assistant_controller.dart (المرحلة 9) — بدون أي تغيير في المنطق.

Future<String> _addEmployee(Map<String, dynamic> d) async {
  final name = (d['employee_name'] ?? d['person'] ?? '').toString().trim();
  if (name.isEmpty) return '❓ محتاج اسم الموظف.';

  // لا نختلق راتبًا — لو مش مذكور نسأل المستخدم (§5).
  final salary = (d['salary'] as num?)?.toDouble() ?? 0;
  if (salary <= 0) return '❓ محتاج المرتب الشهري لـ $name عشان أسجّله صح.';

  // منع تكرار السجل بنفس الاسم (تطابق تام بعد التطبيع، مش تشابه جزئي).
  final norm = normalizeArabic(name);
  final exact = StorageService.employees()
      .where((e) => normalizeArabic(e.name) == norm)
      .toList();
  if (exact.isNotEmpty) {
    return 'ℹ️ فيه موظف مسجل بالفعل باسم ${exact.first.name} (${exact.first.role}). '
        'عدّل بياناته من ملفه بدل إنشاء سجل مكرر.';
  }

  final e = Employee(
    id: const Uuid().v4(),
    name: name,
    role: (d['employee_role'] as String?)?.trim().isNotEmpty == true
        ? d['employee_role']
        : 'عامل',
    startDate: DateTime.tryParse(d['start_date'] ?? '') ?? DateTime.now(),
    salaryMonthly: salary,
  );
  await StorageService.saveEmployee(e);
  return '✅ سجلت الموظف ${e.name}، المرتب ${e.salaryMonthly.toStringAsFixed(0)} جنيه.';
}

/// خصم أو مكافأة لموظف — سجل مالي منفصل (مش سلفة)، بمعرّف ثابت للعملية
/// فالتنفيذ المكرر ما يسجّلش مرتين.
Future<String> _addDeductionOrBonus(Map<String, dynamic> d, String text,
    {required bool bonus}) async {
  final name = d['person'] ?? d['employee_name'] ?? '';
  final resolved = _resolveEmployee(name, d['person_id'] as String?);
  if (!resolved.ok) return resolved.message!;
  final e = resolved.value!;
  final amount = (d['amount'] as num?)?.toDouble() ?? 0;
  if (amount <= 0) return '❓ محتاج المبلغ.';
  final opId = (d['op_id'] ?? const Uuid().v4()).toString();
  final id = '${bonus ? 'bonus' : 'ded'}_$opId';
  final exists = bonus
      ? e.bonuses.any((x) => x.id == id)
      : e.deductions.any((x) => x.id == id);
  if (exists) return 'ℹ️ العملية دي اتسجلت قبل كده، فمش هكررها.';
  final reason = (d['text_original'] ?? text).toString();
  if (bonus) {
    e.bonuses.add(EmployeeBonus(id: id, amount: amount, reason: reason, date: DateTime.now()));
  } else {
    e.deductions.add(EmployeeDeduction(id: id, amount: amount, reason: reason, date: DateTime.now()));
  }
  await StorageService.saveEmployee(e);
  return bonus
      ? '✅ سجلت مكافأة ${_m(amount)} ج لـ ${e.name}. صافي المستحق ${_m(e.netPayable)} ج.'
      : '✅ سجلت خصم ${_m(amount)} ج على ${e.name}. صافي المستحق ${_m(e.netPayable)} ج.';
}

Future<String> _addAdvance(Map<String, dynamic> d, String text) async {
  final name = d['person'] ?? d['employee_name'] ?? '';
  final resolved = _resolveEmployee(name, d['person_id'] as String?);
  if (!resolved.ok) return resolved.message!;
  final e = resolved.value!;
  e.advances.add(Advance(
      id: const Uuid().v4(),
      amount: (d['amount'] as num?)?.toDouble() ?? 0,
      date: DateTime.now(),
      note: text));
  await StorageService.saveEmployee(e);
  return '✅ سجلت السلفة لـ ${e.name}. باقي له ${e.remainingSalary.toStringAsFixed(0)} جنيه.';
}

Future<String> _markAttendance(Map<String, dynamic> d) async {
  final resolved =
      _resolveEmployee(d['person'] ?? '', d['person_id'] as String?);
  if (!resolved.ok) return resolved.message!;
  final e = resolved.value!;
  final now = DateTime.now();
  final blocked = AttendanceRules.presentBlockedReason(e, AttendanceRules.dayKey(now));
  if (blocked != null) return '⚠️ $blocked';
  final entry = e.markAttendance(now);
  await StorageService.saveEmployee(e);
  final time = entry.checkIn == null
      ? ''
      : ' الساعة ' + entry.checkIn!.hour.toString().padLeft(2, '0') + ':' +
          entry.checkIn!.minute.toString().padLeft(2, '0');
  return '✅ تم تسجيل حضور ${e.name} اليوم$time.';
}
