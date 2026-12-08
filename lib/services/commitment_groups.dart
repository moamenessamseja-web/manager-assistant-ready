import '../models/commitment.dart';

/// تقسيم الالتزامات لأقسام «اتأخر / النهارده / جاي» + السجل (المنتهي).
/// دالة نقية: شاشة «اليوم» وشاشة الالتزامات بيستخدموها هي نفسها، فالرقم اللي
/// في قسم «اليوم» لازم يطابق عدد القائمة.
///
/// «النهارده» = من 00:00 لحد 23:59 بتوقيت الجهاز. «جاي» = من بكرة 00:00 فصاعدًا
/// (قبل كده التزام النهارده الساعة ٥ العصر كان بيتعدّ في «النهارده» و«جاي» مع بعض).
class CommitmentGroups {
  final List<Commitment> overdue;
  final List<Commitment> today;
  final List<Commitment> upcoming;
  final List<Commitment> history;

  const CommitmentGroups._(this.overdue, this.today, this.upcoming, this.history);

  int get pendingCount => overdue.length + today.length + upcoming.length;

  static CommitmentGroups of(List<Commitment> all, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final startToday = DateTime(n.year, n.month, n.day);
    final startTomorrow = DateTime(n.year, n.month, n.day + 1);
    final overdue = <Commitment>[];
    final today = <Commitment>[];
    final upcoming = <Commitment>[];
    final history = <Commitment>[];
    for (final c in all) {
      if (c.status != 'pending') {
        history.add(c);
      } else if (c.dueDate.isBefore(startToday)) {
        overdue.add(c);
      } else if (c.dueDate.isBefore(startTomorrow)) {
        today.add(c);
      } else {
        upcoming.add(c);
      }
    }
    int byDue(Commitment a, Commitment b) => a.dueDate.compareTo(b.dueDate);
    overdue.sort(byDue);
    today.sort(byDue);
    upcoming.sort(byDue);
    history.sort((a, b) => b.dueDate.compareTo(a.dueDate));
    return CommitmentGroups._(overdue, today, upcoming, history);
  }

  /// تأجيل يوم واحد بحساب التقويم (مش +24 ساعة) عشان تغيير التوقيت الصيفي
  /// ما يزحزحش الساعة.
  static DateTime plusOneDay(DateTime d) =>
      DateTime(d.year, d.month, d.day + 1, d.hour, d.minute);
}
