part of '../assistant_controller.dart';

// استعلامات القراءة فقط: مين عليه فلوس، كشف حساب، دفعات فترة.
// نقل حرفي من assistant_controller.dart (المرحلة 9) — بدون أي تغيير في المنطق.

Future<String> _queryBusinessData(Map<String, dynamic> d) async {
  final type = d['query_type'] ?? '';
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  switch (type) {
    case 'debtors':
    case 'who_owes':
      // المصدر الأساسي: حسابات العملاء (المستحقات). الالتزامات القديمة من نوع
      // «دين للتحصيل» بتتعرض لوحدها وما بتتجمعش معاهم (مفيش عدّ مزدوج).
      final owing = StorageService.customers().where((c) => c.owes).toList()
        ..sort((a, b) => b.balanceDue.compareTo(a.balanceDue));
      final legacy = StorageService.commitments()
          .where((c) =>
              c.status == 'pending' &&
              c.type == 'debt_to_collect' &&
              (c.amount ?? 0) > 0)
          .toList();
      if (owing.isEmpty && legacy.isEmpty) {
        return 'مفيش حد عليه فلوس مسجل دلوقتي. 🎉';
      }
      final out = StringBuffer();
      if (owing.isNotEmpty) {
        out.writeln('اللي عليهم فلوس (حسابات العملاء):');
        for (final c in owing) {
          out.writeln('• ${c.name}: ${_m(c.balanceDue)} ج');
        }
        out.write('الإجمالي: ${_m(totalReceivables(StorageService.customers()))} ج');
      }
      if (legacy.isNotEmpty) {
        if (out.isNotEmpty) out.writeln('\n');
        out.writeln('التزامات تحصيل مسجّلة بشكل منفصل (مش داخلة في الإجمالي فوق):');
        out.write(legacy
            .map((c) =>
                '• ${c.person}: ${_m(c.amount!)} ج (${arabicDate(c.dueDate)})')
            .join('\n'));
      }
      return out.toString().trimRight();

    case 'account_lookup':
      return _accountLookup((d['person'] ?? '').toString());

    case 'customer_payments_period':
      return _customerPaymentsPeriod(
          (d['person'] ?? '').toString(), (d['period'] ?? 'all').toString());

    case 'absent_today':
      final emps =
          StorageService.employees().where((e) => !e.archived).toList();
      final todayStr = today.toIso8601String().substring(0, 10);
      // قاعدة موحّدة: «لسه ما سجلوش» (مش غياب) منفصلة عن «غياب مسجّل».
      final absent = emps
          .where((e) => AttendanceRules.statusOn(e, todayStr) == AttendanceStatus.unrecorded)
          .toList();
      final recordedAbsent = emps
          .where((e) => AttendanceRules.statusOn(e, todayStr) == AttendanceStatus.absent)
          .toList();
      final absentLine = recordedAbsent.isEmpty
          ? ''
          : '\nغياب مسجّل: ${recordedAbsent.map((e) => e.name).join('، ')}';
      if (absent.isEmpty) {
        await ConversationContextService.clearLastPeople();
        return recordedAbsent.isEmpty
            ? 'كل العاملين سجلوا حضورهم النهاردة. ✅'
            : 'مفيش حد لسه ما سجلش حضور.$absentLine';
      }
      // §4: نحفظ الأشخاص بمعرّفات سجلاتهم الثابتة عشان «سجلهم حضور» يتنفّذ
      // على السجلات الصحيحة نفسها، مش بالاعتماد على الاسم الظاهر.
      await ConversationContextService.setLastPeople(
        absent.map((e) => ContextPerson(id: e.id, name: e.name)).toList(),
      );
      return 'لسه ما سجلوش حضور النهاردة:\n${absent.map((e) => '• ${e.name}').join('\n')}$absentLine';

    case 'supplier_balance':
      final name = d['person'] ?? '';
      final resolved = _resolveSupplier(name, d['person_id'] as String?);
      if (!resolved.ok) return resolved.message!;
      final s = resolved.value!;
      return 'حساب ${s.name}:\n'
          '• إجمالي البضاعة: ${s.goodsTotal.toStringAsFixed(0)} ج\n'
          '• المدفوع: ${s.totalPaid.toStringAsFixed(0)} ج\n'
          '• المتبقي: ${s.balanceDue.toStringAsFixed(0)} ج';

    case 'advances_this_week':
      final weekAgo = today.subtract(const Duration(days: 7));
      final rows = <String>[];
      for (final e in StorageService.employees()) {
        final recent = e.advances.where((a) => a.date.isAfter(weekAgo));
        for (final a in recent) {
          rows.add(
              '• ${e.name}: ${a.amount.toStringAsFixed(0)} ج (${arabicDateTime(a.date)})');
        }
      }
      if (rows.isEmpty) return 'مفيش سلف اتسجلت في آخر أسبوع.';
      return 'السلف في آخر أسبوع:\n${rows.join('\n')}';

    default:
      return 'تقدر تسأل: "مين عليه فلوس؟" أو "مين ما حضرش النهارده؟" أو "كام للمورد [الاسم]؟" أو "مين أخد سلف الأسبوع ده؟"';
  }
}

/// «حساب جمال كام؟»: عميل و/أو مورد بالاسم — من غير تخمين لو الاتنين موجودين
/// (بنعرض الحسابين بعنوان واضح لكل واحد) ولا لو الاسم ملتبس (بنسأل).
String _accountLookup(String name) {
  final custs = StorageService.customersMatching(name, includeArchived: true);
  final sups = StorageService.suppliersMatching(name, includeArchived: true);
  if (custs.isEmpty && sups.isEmpty) {
    return '❓ مفيش عميل ولا مورد باسم $name.';
  }
  if (custs.length > 1 || sups.length > 1) {
    return '🤔 الاسم ده ملتبس: '
        '${[...custs.map((c) => 'عميل ${c.name}'), ...sups.map((s) => 'مورد ${s.name}')].join(' / ')}. '
        'اكتب الاسم كامل أو قول «عميل …» / «مورد …».';
  }
  final blocks = <String>[];
  if (custs.length == 1) blocks.add(_customerStatement(custs.first));
  if (sups.length == 1) {
    final s = sups.first;
    blocks.add('📦 حساب المورد ${s.name}:\n'
        '• إجمالي البضاعة: ${_m(s.goodsTotal)} ج\n'
        '• المدفوع: ${_m(s.totalPaid)} ج\n'
        '• المتبقي: ${_m(s.balanceDue)} ج');
  }
  return blocks.join('\n\n');
}

String _customerStatement(Customer c) {
  final bal = c.balanceDue;
  final balLine = bal > 0.005
      ? '• المتبقي عليه: ${_m(bal)} ج'
      : bal < -0.005
          ? '• له عندنا: ${_m(-bal)} ج'
          : '• الحساب متسوّي (صفر)';
  final rows = <MapEntry<DateTime, String>>[
    for (final x in c.sales)
      MapEntry(x.date,
          '${arabicDate(x.date)} — ${x.isOpening ? 'رصيد سابق' : (x.item.isEmpty ? 'مبيعات آجلة' : x.item)} +${_m(x.total)} ج'),
    for (final x in c.payments)
      MapEntry(x.date,
          '${arabicDate(x.date)} — ${x.opening ? 'رصيد له' : 'دفعة'} −${_m(x.amount)} ج'),
  ]..sort((a, b) => b.key.compareTo(a.key));
  final last = rows.take(5).map((e) => '  ◦ ${e.value}').join('\n');
  return '👤 حساب العميل ${c.name}${c.archived ? ' (مؤرشف)' : ''}:\n'
      '• إجمالي المبيعات الآجلة: ${_m(c.totalSales)} ج\n'
      '• إجمالي المدفوع: ${_m(c.totalPaid)} ج\n'
      '$balLine'
      '${last.isEmpty ? '' : '\nآخر الحركات:\n$last'}';
}

/// دفعات العملاء في فترة. الأرصدة الافتتاحية مش تحصيل فعلي فبتتستبعد.
String _customerPaymentsPeriod(String name, String period) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = DateTime(today.year, today.month, today.day + 1);
  late DateTime from;
  late String label;
  switch (period) {
    case 'today':
      from = today;
      label = 'النهارده';
      break;
    case 'week':
      from = weekStartSaturday(now);
      label = 'الأسبوع ده (من السبت)';
      break;
    case 'month':
      from = DateTime(now.year, now.month, 1);
      label = 'الشهر ده';
      break;
    default:
      from = DateTime(2000);
      label = 'إجمالًا';
  }
  List<Customer> scope;
  if (name.trim().isNotEmpty) {
    final r = _resolveCustomer(name);
    if (!r.ok) return r.message!;
    scope = [r.value!];
  } else {
    scope = StorageService.customers();
  }
  final lines = <String>[];
  var total = 0.0;
  var count = 0;
  for (final c in scope) {
    final ps = c.payments
        .where((p) => !p.opening && !p.date.isBefore(from) && p.date.isBefore(tomorrow))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    if (ps.isEmpty) continue;
    final sum = ps.fold(0.0, (a, p) => a + p.amount);
    total += sum;
    count += ps.length;
    lines.add('• ${c.name}: ${_m(sum)} ج (${ps.length} ${ps.length == 1 ? 'دفعة' : 'دفعات'})');
  }
  if (lines.isEmpty) {
    return name.trim().isEmpty
        ? 'مفيش دفعات عملاء اتسجلت $label.'
        : '${scope.first.name} ما دفعش حاجة $label.';
  }
  if (name.trim().isEmpty) {
    return 'دفعات العملاء $label:\n${lines.join('\n')}\nالإجمالي: ${_m(total)} ج';
  }
  return '${scope.first.name} دفع $label ${_m(total)} ج ($count ${count == 1 ? 'دفعة' : 'دفعات'}).';
}
