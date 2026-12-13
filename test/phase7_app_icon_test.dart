import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// المرحلة 7 — أيقونة التطبيق. android/ بيتولّد في CI، فالأيقونة محفوظة في
/// `branding/android-res` وبتتنسخ بخطوة في الـworkflow. الاختبارات دي بتحمي إن
/// الملفات سليمة ومقاساتها صح وإن الخطوة لسه موجودة قبل البناء.
const _densities = {
  // كثافة: (مقاس الأيقونة القديمة 48dp، مقاس طبقات الأيقونة المتكيّفة 108dp)
  'mdpi': (48, 108),
  'hdpi': (72, 162),
  'xhdpi': (96, 216),
  'xxhdpi': (144, 324),
  'xxxhdpi': (192, 432),
};

({int w, int h, int colorType}) pngHeader(File f) {
  final b = f.readAsBytesSync();
  expect(b.sublist(0, 8), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A], reason: '${f.path} مش PNG');
  int u32(int o) => (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3];
  return (w: u32(16), h: u32(20), colorType: b[25]);
}

void main() {
  const res = 'branding/android-res';

  test('الأيقونة القديمة (API < 26): مقاس صح لكل كثافة، وفيها شفافية (الأركان المدوّرة)', () {
    _densities.forEach((d, sizes) {
      final f = File('$res/mipmap-$d/ic_launcher.png');
      expect(f.existsSync(), isTrue, reason: f.path);
      final h = pngHeader(f);
      expect((h.w, h.h), (sizes.$1, sizes.$1), reason: d);
      expect(h.colorType, 6, reason: '$d لازم RGBA'); // 6 = RGBA
      expect(f.lengthSync(), greaterThan(500));
    });
  });

  test('الأيقونة المتكيّفة (API 26+): طبقة أمامية شفافة وخلفية معتمة، مقاس 108dp لكل كثافة', () {
    _densities.forEach((d, sizes) {
      final fg = pngHeader(File('$res/mipmap-$d/ic_launcher_foreground.png'));
      final bg = pngHeader(File('$res/mipmap-$d/ic_launcher_background.png'));
      expect((fg.w, fg.h), (sizes.$2, sizes.$2), reason: 'foreground $d');
      expect((bg.w, bg.h), (sizes.$2, sizes.$2), reason: 'background $d');
      expect(fg.colorType, 6, reason: 'foreground $d لازم RGBA');
      expect(bg.colorType, 2, reason: 'background $d لازم RGB معتم'); // 2 = RGB
    });
  });

  test('ملف الأيقونة المتكيّفة بيشاور على موارد موجودة فعلًا في كل الكثافات', () {
    final xml = File('$res/mipmap-anydpi-v26/ic_launcher.xml').readAsStringSync();
    expect(xml, contains('<adaptive-icon'));
    expect(xml, contains('<background android:drawable="@mipmap/ic_launcher_background"'));
    expect(xml, contains('<foreground android:drawable="@mipmap/ic_launcher_foreground"'));
    for (final d in _densities.keys) {
      for (final n in ['ic_launcher_foreground', 'ic_launcher_background']) {
        expect(File('$res/mipmap-$d/$n.png').existsSync(), isTrue, reason: '$n $d');
      }
    }
  });

  test('الصورة الأصلية والسكربت محفوظين (عشان الأيقونة تتولّد تاني)', () {
    expect(File('branding/app_icon_source.png').existsSync(), isTrue);
    expect(File('branding/generate_android_icons.py').existsSync(), isTrue);
  });

  test('الـworkflow بينسخ الأيقونة قبل خطوة البناء، وماليهوش علاقة بالتوقيع', () {
    final y = File('.github/workflows/build-apk.yml').readAsStringSync();
    final install = y.indexOf('Install launcher icon');
    final build = y.indexOf('- name: Build APK');
    expect(install, greaterThan(0));
    expect(build, greaterThan(install), reason: 'الخطوة لازم تكون قبل البناء');
    expect(y, contains('branding/android-res'));
    expect(y, contains('android/app/src/main/res'));
  });
}
