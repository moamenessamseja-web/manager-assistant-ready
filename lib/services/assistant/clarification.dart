part of '../assistant_controller.dart';

// الناقص من البيانات وأسئلة التوضيح وتاريخ الاستحقاق.
// نقل حرفي من assistant_controller.dart (المرحلة 9) — بدون أي تغيير في المنطق.

bool _hasVal(Object? v) {
  if (v == null) return false;
  if (v is String) return v.trim().isNotEmpty;
  if (v is num) return v > 0;
  if (v is List) return v.isNotEmpty;
  return true;
}

/// الحقول المطلوبة الناقصة لكل نية — بدون تخمين.
List<String> _missingFor(String intent, Map<String, dynamic> f) {
  final hasName = (f['person'] as String?)?.isNotEmpty == true ||
      (f['person_ids'] as List?)?.isNotEmpty == true;
  final hasAmount = ((f['amount'] as num?)?.toDouble() ?? 0) > 0;
  switch (intent) {
    case 'supplier_delivery':
      return [
        if (!hasName) 'person',
        ..._whenMissing(f),
      ];
    case 'create_commitment':
      return _whenMissing(f);
    case 'mark_attendance':
    case 'add_supplier':
    case 'mark_delivery_received':
      return hasName || (f['person_ids'] as List?)?.isNotEmpty == true
          ? const []
          : ['person'];
    case 'add_advance':
    case 'add_deduction':
    case 'add_bonus':
    case 'add_supplier_payment':
      return [
        if (!hasName) 'person',
        if (!hasAmount) 'amount',
      ];
    case 'record_purchase':
      return [
        if (!hasName) 'person',
        if (!hasAmount) 'amount',
      ];
    case 'add_customer':
      final hasCust = hasName ||
          (f['customer_name'] as String?)?.isNotEmpty == true;
      return [
        if (!hasCust) 'person',
        if (((f['opening_balance'] as num?)?.toDouble() ?? 0) > 0 &&
            !_hasVal(f['opening_direction']))
          'opening_direction',
      ];
    case 'customer_charge':
    case 'customer_payment':
      return [
        if (!hasName) 'person',
        if (!hasAmount) 'amount',
      ];
    case 'customer_promise':
      return [
        if (!hasName) 'person',
        ..._whenMissing(f),
      ];
    case 'add_employee':
      return [
        if ((f['employee_name'] as String?)?.isEmpty != false)
          'employee_name',
        if (((f['salary'] as num?)?.toDouble() ?? 0) <= 0) 'salary',
      ];
    default:
      return const [];
  }
}

/// يوم + ساعة صريحين ومستقبليين — مفيش افتراض «بكرة» ولا ساعة من عندنا.
List<String> _whenMissing(Map<String, dynamic> f) {
  final hasDay = _hasVal(f['due_date']);
  final hasTime = _hasVal(f['time']);
  if (hasDay && hasTime) {
    final due = _dueFrom(f);
    if (due == null ||
        due.isBefore(DateTime.now().subtract(const Duration(minutes: 1)))) {
      return const ['due_date', 'time'];
    }
    return const [];
  }
  return [
    if (!hasDay) 'due_date',
    if (!hasTime) 'time',
  ];
}

/// يبني الموعد من due_date (YYYY-MM-DD) + time (HH:mm). null لو ناقص/غلط.
DateTime? _dueFrom(Map<String, dynamic> d) {
  final ds = (d['due_date'] ?? '').toString();
  final ts = (d['time'] ?? '').toString();
  final day = DateTime.tryParse(ds.length >= 10 ? ds.substring(0, 10) : ds);
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(ts);
  if (day == null || m == null) return null;
  final hh = int.parse(m.group(1)!);
  final mm = int.parse(m.group(2)!);
  if (hh > 23 || mm > 59) return null;
  return DateTime(day.year, day.month, day.day, hh, mm);
}

String _askFor(List<String> missing, [Map<String, dynamic>? f]) {
  final parts = <String>[];
  if (missing.contains('due_date')) parts.add('اليوم أو التاريخ');
  if (missing.contains('time')) {
    parts.add(f?['time_hour_raw'] != null
        ? 'الساعة ${f!['time_hour_raw']} صباحًا ولا مساءً'
        : 'الساعة كام');
  }
  final isCust = f?['party'] == 'customer';
  if (missing.contains('opening_direction')) {
    return '❓ الرصيد ده عليه فلوس (مدين لنا) ولا له فلوس عندنا؟';
  }
  if (missing.contains('confirm_overpay')) {
    final due = (f?['balance_due'] as num?)?.toDouble() ?? 0;
    return '⚠️ المبلغ أكبر من المتبقي على العميل (${_m(due)} ج). '
        'لو فعلًا دفع زيادة وعايز تسجّلها كرصيد له، أكّد.';
  }
  if (missing.contains('person')) {
    parts.add(isCust ? 'اسم العميل' : 'اسم الموظف/المورد');
  }
  if (missing.contains('employee_name')) parts.add('اسم الموظف');
  if (missing.contains('amount')) parts.add('المبلغ');
  if (missing.contains('salary')) parts.add('المرتب الشهري');
  return '❓ محتاج ${parts.join(' و')}.';
}
