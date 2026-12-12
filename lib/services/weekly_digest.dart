import 'notification_prefs.dart';
import 'notification_service.dart';

/// إشعار «ملخص أسبوعك جاهز» — **الجمعة ١٠ صباحًا**، نص ثابت من غير أي رقم
/// (الأرقام بتتحسب لما تفتح «تقرير الأسبوع»).
///
/// ليه سلسلة مواعيد مجدولة مسبقًا مش تكرار أسبوعي تلقائي؟ لأن `tz.local` في
/// التطبيق ما بيتضبطش على منطقة الجهاز (فهو UTC)، وأي تكرار بيعتمد على
/// «الجمعة ١٠:٠٠» داخل المنطقة ده كان هيطلع في ساعة غلط. هنا كل موعد لحظة
/// مطلقة محسوبة بتوقيت الجهاز الفعلي (بتراعي التوقيت الصيفي)، والسلسلة بتتجدّد
/// في كل مرة التطبيق بيتفتح. لو الجهاز اتنقل لمنطقة تانية أو التطبيق ما اتفتحش
/// أكتر من [weeks] أسابيع، الإشعار ممكن يتأخر أو يقف لحد أول فتح.
class WeeklyDigest {
  WeeklyDigest._();

  /// id أساسي ثابت (مفيش تذكير بيستخدمه — ids التذكيرات من hashCode معرّفها).
  static const int baseId = 7100010;
  static const int weeks = 8;
  static const int hour = 10;
  static const String title = 'ملخص أسبوعك جاهز';
  static const String body = 'افتح «تقرير الأسبوع» وشوف الأرقام.';

  /// أقرب [count] جمعة الساعة ١٠ صباحًا بعد [now] (بتوقيت الجهاز). لو النهارده
  /// جمعة والساعة لسه قبل ١٠ بيدخل النهارده.
  static List<DateTime> upcoming(DateTime now, {int count = weeks}) {
    var day = DateTime(now.year, now.month, now.day);
    var t = DateTime(day.year, day.month, day.day, hour);
    while (day.weekday != DateTime.friday || !t.isAfter(now)) {
      day = DateTime(day.year, day.month, day.day + 1);
      t = DateTime(day.year, day.month, day.day, hour);
    }
    final out = <DateTime>[];
    for (var i = 0; i < count; i++) {
      out.add(DateTime(day.year, day.month, day.day + 7 * i, hour));
    }
    return out;
  }

  /// بيزامن الجدولة مع الاختيار: مفعّل = يجدول السلسلة، مقفول = يلغيها.
  /// بيرجّع نتيجة الجدولة (أو null لو اتلغت).
  static Future<NotificationResult?> sync({DateTime? now}) async {
    if (!NotificationPrefs.weeklySummary) {
      await NotificationService.cancelSeries(baseId, max: weeks);
      return null;
    }
    return NotificationService.scheduleSeries(
        baseId, title, body, upcoming(now ?? DateTime.now()));
  }
}
