import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// المرحلة 0 — توقيع ثابت. android/ بيتولّد في CI، فالتوقيع بيتعمل بخطوة في الـworkflow
/// من GitHub Secrets. الاختبارات دي بتحمي إن الحماية لسه موجودة ومحدش يشيلها بالغلط:
/// لا رجوع صامت لمفتاح عشوائي، والبصمة المتوقّعة محفوظة، ومفيش مفتاح اتحط في الريبو.
void main() {
  final workflow = File('.github/workflows/build-apk.yml').readAsStringSync();

  test('بصمة الشهادة المتوقّعة محفوظة: سطر واحد SHA-256 (64 حرف hex)', () {
    final f = File('signing/EXPECTED_CERT_SHA256.txt');
    expect(f.existsSync(), isTrue);
    final t = f.readAsStringSync().trim();
    expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(t), isTrue, reason: 'لازم 64 حرف hex صغير');
  });

  test('الـworkflow بيقرأ الأسرار الأربعة وبيفشل بوضوح لو ناقصة', () {
    for (final s in [
      'ANDROID_KEYSTORE_BASE64',
      'ANDROID_KEYSTORE_PASSWORD',
      'ANDROID_KEY_ALIAS',
      'ANDROID_KEY_PASSWORD',
    ]) {
      expect(workflow, contains('secrets.$s'), reason: s);
    }
    expect(workflow, contains('Signing secret missing'));
    expect(workflow, contains('Wrong signing key'));
  });

  test('ترتيب الخطوات: تهيئة التوقيع قبل البناء، وفحص توقيع الـAPK بعده وقبل النشر', () {
    final cfg = workflow.indexOf('- name: Configure stable release signing');
    final build = workflow.indexOf('- name: Build APK');
    final verify = workflow.indexOf('- name: Verify the APK is signed with the stable key');
    final publish = workflow.indexOf('- name: Publish GitHub Release');
    expect(cfg, greaterThan(0));
    expect(build, greaterThan(cfg));
    expect(verify, greaterThan(build));
    expect(publish, greaterThan(verify));
  });

  test('مفيش رجوع صامت: لا مفتاح debug ولا continue-on-error، والبصمة بتتقارن بالملف', () {
    expect(workflow.contains('getByName("debug")'), isFalse);
    expect(workflow.contains('continue-on-error'), isFalse);
    expect(workflow, contains('signing/EXPECTED_CERT_SHA256.txt'));
    expect(workflow, contains('apksigner'));
    expect(workflow, contains('Android Debug'));
  });

  test('بصمة التوقيع بتتسجّل في ملاحظات كل إصدار', () {
    expect(workflow, contains('Signing certificate SHA-256: \${{ steps.sig.outputs.cert }}'));
  });

  test('مفيش ملف مفاتيح (jks/p12/keystore/key.properties) متحط في الريبو، والـ.gitignore بيمنعها', () {
    // الفحص على الملفات المتتبَّعة في git بس: android/key.properties بيتكتب مؤقتًا
    // على جهاز الـCI بخطوة التوقيع (android/ بيتولّد هناك) وعمره ما بيتحط في الكوميت.
    final r = Process.runSync('git', ['ls-files']);
    expect(r.exitCode, 0, reason: 'git ls-files فشل: ${r.stderr}');
    final tracked = (r.stdout as String).split('\n').where((l) => l.trim().isNotEmpty);
    final bad = tracked
        .where((p) => RegExp(r'\.(jks|p12|keystore)$').hasMatch(p) || p.split('/').last == 'key.properties')
        .toList();
    expect(bad, isEmpty, reason: 'ممنوع مفتاح التوقيع في المستودع: $bad');
    final ig = File('.gitignore').readAsStringSync();
    for (final p in ['*.jks', '*.p12', '*.keystore', 'key.properties']) {
      expect(ig, contains(p), reason: p);
    }
  });
}
