import 'closing_service.dart';
import 'storage_service.dart';

/// بداية اليوم التشغيلي: ساعة + دقيقة (الدقيقة الافتراضية ٠ فالقيم القديمة
/// المحفوظة بالساعة فقط بتتقرأ زي ما هي).
class DayStart {
  final int hour;
  final int minute;
  const DayStart(this.hour, this.minute);

  /// «5:30 ص» / «12:00 م».
  String get label => formatDayStart(hour, minute);
}

/// تنسيق وقت (ساعة/دقيقة) بنظام ١٢ ساعة بـ ص/م.
String formatDayStart(int hour, int minute) {
  final h12 = hour % 12 == 0 ? 12 : hour % 12;
  final mm = minute.toString().padLeft(2, '0');
  return '$h12:$mm ${hour < 12 ? 'ص' : 'م'}';
}

class DayStartPrefs {
  DayStartPrefs._();

  static const String kHour = 'business_day_start_hour';
  static const String kMinute = 'business_day_start_minute';

  static int _bound(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

  static DayStart read() {
    final h = StorageService.prefs.getInt(kHour) ?? ClosingService.defaultDayStartHour;
    final m = StorageService.prefs.getInt(kMinute) ?? 0;
    return DayStart(_bound(h, 0, 23), _bound(m, 0, 59));
  }

  static Future<void> write(int hour, int minute) async {
    await StorageService.prefs.setInt(kHour, _bound(hour, 0, 23));
    await StorageService.prefs.setInt(kMinute, _bound(minute, 0, 59));
  }
}
