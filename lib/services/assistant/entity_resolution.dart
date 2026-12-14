part of '../assistant_controller.dart';

// حل الأسماء لكيانات (موظف/مورد/عميل) وتنسيق الأرقام وتاريخ القيد.
// نقل حرفي من assistant_controller.dart (المرحلة 9) — بدون أي تغيير في المنطق.

/// يحل الموظف بالمعرّف الثابت أولاً (من السياق §4) ثم بالاسم.
/// المعرّف يتقدّم دائمًا عشان ما ننفّذش عملية على شخص غلط عند تشابه الأسماء.
_Resolved<Employee> _resolveEmployee(String name, [String? id]) {
  if (id != null && id.isNotEmpty) {
    final byId = StorageService.employees().where((e) => e.id == id).toList();
    if (byId.length == 1) return _Resolved(byId.first, null);
  }
  if (name.trim().isEmpty)
    return const _Resolved(null, '❓ محتاج اسم الموظف.');
  final matches = StorageService.employeesMatching(name);
  if (matches.isEmpty) return _Resolved(null, '❓ لم أجد موظف باسم $name.');
  if (matches.length > 1) {
    final opts = matches.map((e) => '${e.name} (${e.role})').join(' / ');
    return _Resolved(
        null, '🤔 عندي أكتر من موظف بنفس الاسم: $opts. وضّح مين بالظبط؟');
  }
  return _Resolved(matches.first, null);
}

_Resolved<Supplier> _resolveSupplier(String name, [String? id]) {
  if (id != null && id.isNotEmpty) {
    final byId = StorageService.suppliers().where((s) => s.id == id).toList();
    if (byId.length == 1) return _Resolved(byId.first, null);
  }
  if (name.trim().isEmpty)
    return const _Resolved(null, '❓ محتاج اسم المورد.');
  final matches = StorageService.suppliersMatching(name);
  if (matches.isEmpty) {
    final arch =
        StorageService.suppliersMatching(name, includeArchived: true);
    if (arch.isNotEmpty) {
      return _Resolved(null,
          '🗄️ المورد ${arch.first.name} مؤرشف. ألغِ أرشفته الأول لو عايز تسجّل عليه عملية جديدة.');
    }
    return _Resolved(null, '❓ لم أجد مورد باسم $name.');
  }
  if (matches.length > 1) {
    final opts = matches.map((s) => '${s.name} (${s.itemType})').join(' / ');
    return _Resolved(
        null, '🤔 عندي أكتر من مورد بنفس الاسم: $opts. وضّح مين بالظبط؟');
  }
  return _Resolved(matches.first, null);
}

_Resolved<Customer> _resolveCustomer(String name, [String? id]) {
  if (id != null && id.isNotEmpty) {
    final byId = StorageService.customers().where((c) => c.id == id).toList();
    if (byId.length == 1) return _Resolved(byId.first, null);
  }
  if (name.trim().isEmpty) {
    return const _Resolved(null, '❓ محتاج اسم العميل.');
  }
  final matches = StorageService.customersMatching(name);
  if (matches.isEmpty) {
    final arch = StorageService.customersMatching(name, includeArchived: true);
    if (arch.isNotEmpty) {
      return _Resolved(null,
          '🗄️ العميل ${arch.first.name} مؤرشف. ألغِ أرشفته الأول لو عايز تسجّل عليه عملية جديدة.');
    }
    final isSupplier = StorageService.suppliersMatching(name).isNotEmpty;
    return _Resolved(
        null,
        '❓ مفيش عميل باسم $name. لو عايز تضيفه قول: "عميل جديد $name".'
        '${isSupplier ? ' (ملاحظة: $name مسجّل عندك كمورد؛ لو تقصد دفعة لمورد قول: "دفعت ل$name ...")' : ''}');
  }
  if (matches.length > 1) {
    return _Resolved(null,
        '🤔 عندي أكتر من عميل بنفس الاسم: ${matches.map((c) => c.name).join(' / ')}. وضّح مين بالظبط؟');
  }
  return _Resolved(matches.first, null);
}

/// رقم بدون كسور لو صحيح، وإلا رقمين عشريين — من غير تقريب مخفي.
String _m(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

/// تاريخ الحركة: النهارده (بالوقت الحالي) أو يوم فات (الساعة ١٢ ظهرًا).
/// null = تاريخ في المستقبل (مرفوض: مبيعات/دفعات العملاء بتتسجل بعد ما تحصل).
DateTime? _entryDate(Map<String, dynamic> d) {
  final now = DateTime.now();
  final raw = (d['entry_date'] ?? '').toString();
  if (raw.length < 10) return now;
  final day = DateTime.tryParse(raw.substring(0, 10));
  if (day == null) return now;
  final today = DateTime(now.year, now.month, now.day);
  if (day.isAfter(today)) return null;
  if (day == today) return now;
  return DateTime(day.year, day.month, day.day, 12);
}

/// نتيجة البحث عن كيان (موظف/مورد) بالاسم — بتميّز صراحة بين:
/// "لقيت واحد بالظبط" و"لقيت أكتر من واحد (محتاج توضيح)" و"مفيش حد".
/// الهدف: عدم التخمين أبدًا لو فيه أكتر من تطابق (راجع قسم Entity Resolution).
class _Resolved<T> {
  final T? value;
  final String? message; // موجودة لو فشل الحل (مفيش / أكتر من واحد)
  const _Resolved(this.value, this.message);
  bool get ok => value != null;
}
