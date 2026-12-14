import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// المرحلة ٩: الملفين الكبار اتقسّموا لملفات `part` (نفس المكتبة، نقل حرفي).
/// الحارس ده بيمنع الرجوع لملفات ضخمة، وبيتأكد إن كل `part` موجود وفي مكانه.
void main() {
  const mains = {
    'lib/services/local_command_parser.dart': 'lib/services/command_parser',
    'lib/services/assistant_controller.dart': 'lib/services/assistant',
  };
  const maxBytes = 20 * 1024;

  for (final e in mains.entries) {
    test('${e.key}: ملف صغير وكل part موجود وبيرجّع للملف الرئيسي', () {
      final main = File(e.key);
      expect(main.existsSync(), isTrue);
      expect(main.lengthSync(), lessThan(maxBytes), reason: e.key);
      final src = main.readAsStringSync();
      final parts = RegExp(r"^part '([^']+)';", multiLine: true)
          .allMatches(src)
          .map((m) => m.group(1)!)
          .toList();
      expect(parts, isNotEmpty);
      for (final p in parts) {
        final f = File('${main.parent.path}/$p');
        expect(f.existsSync(), isTrue, reason: p);
        expect(f.lengthSync(), lessThan(maxBytes), reason: p);
        final head = f.readAsStringSync().split('\n').first;
        expect(head, "part of '../${main.uri.pathSegments.last}';", reason: p);
      }
      // مفيش ملف في المجلد مش متسجّل كـpart (يتيم).
      final onDisk = Directory(e.value)
          .listSync()
          .whereType<File>()
          .map((f) => f.uri.pathSegments.last)
          .toSet();
      final registered = parts.map((p) => p.split('/').last).toSet();
      expect(onDisk, registered);
    });
  }

  test('أجزاء المساعد مفيهاش تاريخ نسبي (نصوص بتتحفظ/بتتشارك)', () {
    for (final f in Directory('lib/services/assistant').listSync().whereType<File>()) {
      final s = f.readAsStringSync();
      expect(s.contains('friendlyDate'), isFalse, reason: f.path);
      expect(s.contains('relativeDay'), isFalse, reason: f.path);
    }
  });
}
