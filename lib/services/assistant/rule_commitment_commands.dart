part of '../assistant_controller.dart';

// قواعد المتابعة والالتزامات.
// نقل حرفي من assistant_controller.dart (المرحلة 9) — بدون أي تغيير في المنطق.

Future<String> _addRule(Map<String, dynamic> d) async {
  final freq = d['rule_frequency'] ?? 'monthly';
  final anchor = (d['rule_anchor'] as num?)?.toInt() ?? 1;
  final now = DateTime.now();
  DateTime next;
  if (freq == 'weekly') {
    final addDays = (anchor - now.weekday) % 7;
    next = DateTime(now.year, now.month, now.day, 9)
        .add(Duration(days: addDays == 0 ? 7 : addDays));
  } else if (freq == 'daily') {
    next = DateTime(now.year, now.month, now.day, 9)
        .add(const Duration(days: 1));
  } else {
    var y = now.year, m = now.month;
    if (now.day >= anchor) {
      m++;
      if (m > 12) {
        m = 1;
        y++;
      }
    }
    final lastDay = DateTime(y, m + 1, 0).day;
    next = DateTime(y, m, anchor.clamp(1, lastDay), 9);
  }
  final r = FollowUpRule(
    id: const Uuid().v4(),
    text: d['rule_text'] ?? d['text_original'] ?? '',
    frequency: freq,
    anchor: anchor,
    amount: (d['amount'] as num?)?.toDouble(),
    nextDue: next,
  );
  await StorageService.saveRule(r);
  return '✅ قاعدة متابعة جديدة: ${r.text}\nهتتفعل أول مرة يوم ${arabicDateTime(r.nextDue)}.';
}

Future<String> _createCommitment(
    Map<String, dynamic> d, String text) async {
  final due = _dueFrom(d);
  if (due == null) return '❓ محتاج اليوم والساعة بالظبط عشان أضبط التذكير.';
  final rem = due;
  final c = Commitment(
    id: const Uuid().v4(),
    textOriginal: d['text_original'] ?? text,
    person: d['person'] ?? 'عام',
    type: d['type'] ?? 'task',
    amount: (d['amount'] as num?)?.toDouble(),
    dueDate: due,
    remindAt: rem,
    followUpRule: d['follow_up_rule'] ?? '',
  );
  await StorageService.saveCommitment(c);
  final outcome = await ReminderService.createAndSchedule(
    title: c.person == 'عام' ? 'تذكير' : 'تذكير: ${c.person}',
    body: c.textOriginal,
    dueAt: c.remindAt,
    relatedEntityId: c.id,
    relatedEntityType: 'commitment',
  );
  return 'تمام ✅ سجلت ${c.person}${c.amount == null ? '' : ' - ${c.amount!.toStringAsFixed(0)} جنيه'}، والتذكير ${arabicDateTime(c.remindAt)}.${outcome.warningSuffix}';
}
