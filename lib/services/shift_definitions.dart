import 'dart:convert';

import 'storage_service.dart';

/// تعريف شيفت (قالب): اسم + ميعاد بداية/نهاية **مخطط** اختياريين (دقايق من منتصف
/// الليل). ده مجرد اقتراح بيظهر في «ابدأ شيفت»؛ الشيفتات اللي اتفتحت قبل كده
/// بتحتفظ باسمها ومواعيدها زي ما اتسجلت، وتغيير التعريف مابيلمسهاش.
class ShiftDefinition {
  final String name;
  final int? startMinute;
  final int? endMinute;
  const ShiftDefinition(this.name, {this.startMinute, this.endMinute});

  Map<String, dynamic> toJson() => {
        'name': name,
        if (startMinute != null) 'start': startMinute,
        if (endMinute != null) 'end': endMinute,
      };

  /// null لو الشكل غلط (اسم مش نص أو فاضي) — القراءة بتتجاهل العنصر التالف.
  static ShiftDefinition? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['name'];
    if (name is! String || name.trim().isEmpty) return null;
    int? minute(Object? v) {
      if (v is! num) return null;
      final i = v.toInt();
      return i >= 0 && i < 24 * 60 ? i : null;
    }

    return ShiftDefinition(name.trim(),
        startMinute: minute(raw['start']), endMinute: minute(raw['end']));
  }

  @override
  bool operator ==(Object other) =>
      other is ShiftDefinition &&
      other.name == name &&
      other.startMinute == startMinute &&
      other.endMinute == endMinute;

  @override
  int get hashCode => Object.hash(name, startMinute, endMinute);
}

/// تعريفات الشيفتات المحفوظة. لو مفيش (أو التالف) بنرجع الافتراضي القديم
/// (صباحي / مسائي / ليلي من غير مواعيد) فالسلوك قبل المرحلة 8 بالظبط.
class ShiftDefinitions {
  ShiftDefinitions._();

  static const String key = 'shift_definitions';
  static const int maxCount = 6;
  static const int maxNameLength = 20;

  static const List<ShiftDefinition> defaults = [
    ShiftDefinition('صباحي'),
    ShiftDefinition('مسائي'),
    ShiftDefinition('ليلي'),
  ];

  /// الاسم بعد التقليم (مسافات زيادة بتتشال).
  static String cleanName(String raw) => raw.trim().replaceAll(RegExp(r'\s+'), ' ');

  static List<ShiftDefinition> read() {
    final raw = StorageService.prefs.getString(key);
    if (raw == null || raw.trim().isEmpty) return defaults;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return defaults;
      final out = <ShiftDefinition>[];
      for (final e in decoded) {
        final d = ShiftDefinition.tryParse(e);
        if (d != null && !out.any((x) => x.name == d.name)) out.add(d);
        if (out.length >= maxCount) break;
      }
      return out.isEmpty ? defaults : out;
    } catch (_) {
      return defaults;
    }
  }

  /// رسالة خطأ بالعربي، أو null لو التعريفات سليمة.
  static String? validate(List<ShiftDefinition> list) {
    if (list.isEmpty) return 'لازم يفضل شيفت واحد على الأقل.';
    if (list.length > maxCount) return 'أقصى عدد شيفتات $maxCount.';
    final seen = <String>{};
    for (final d in list) {
      final n = cleanName(d.name);
      if (n.isEmpty) return 'اكتب اسم لكل شيفت.';
      if (n.length > maxNameLength) return 'اسم الشيفت «$n» أطول من $maxNameLength حرف.';
      if (!seen.add(n)) return 'اسم «$n» متكرر — كل شيفت لازم له اسم مختلف.';
      for (final m in [d.startMinute, d.endMinute]) {
        if (m != null && (m < 0 || m >= 24 * 60)) return 'ميعاد غير صالح في شيفت «$n».';
      }
    }
    return null;
  }

  /// بيحفظ بعد التحقق. بيرمي [ArgumentError] برسالة عربي لو غير صالح
  /// (الواجهة بتتحقق قبل كده وبتعرض الرسالة).
  static Future<void> write(List<ShiftDefinition> list) async {
    final err = validate(list);
    if (err != null) throw ArgumentError(err);
    final clean = [
      for (final d in list)
        ShiftDefinition(cleanName(d.name),
            startMinute: d.startMinute, endMinute: d.endMinute),
    ];
    await StorageService.prefs
        .setString(key, jsonEncode([for (final d in clean) d.toJson()]));
  }

  /// رجوع للافتراضي = مسح المفتاح (مش كتابة الافتراضي) عشان أي تحديث مستقبلي
  /// للافتراضي يوصل لمن ماغيّرش.
  static Future<void> reset() async {
    await StorageService.prefs.remove(key);
  }
}
