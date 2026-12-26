/// حوار تسجيل غياب.
library;

import 'package:flutter/material.dart';
import '../../design/tokens.dart';
import '../../services/attendance_rules.dart';

/// حوار تسجيل غياب: اليوم (افتراضيًا النهاردة) + ملاحظة اختيارية. الحوار هو
/// اللي بيملك الـ controller وبيقفله في dispose.
class AbsenceDialog extends StatefulWidget {
  final String name;
  final DateTime first;
  final DateTime last;
  const AbsenceDialog({super.key, required this.name, required this.first, required this.last});

  @override
  State<AbsenceDialog> createState() => _AbsenceDialogState();
}

class _AbsenceDialogState extends State<AbsenceDialog> {
  final _note = TextEditingController();
  late DateTime _day = widget.last;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: widget.first,
      lastDate: widget.last,
    );
    if (d != null) setState(() => _day = d);
  }

  @override
  Widget build(BuildContext context) {
    final key = AttendanceRules.dayKey(_day);
    return AlertDialog(
      title: Text('تسجيل غياب ${widget.name}'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          OutlinedButton.icon(
            onPressed: _pick,
            icon: const Icon(Icons.calendar_today_outlined, size: 18),
            label: Text('اليوم: $key'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)'),
          ),
          const SizedBox(height: 8),
          const Text('تسجيل الغياب مالوش أثر على الراتب. مجرد سجل صريح بالغياب.',
              style: TextStyle(fontSize: 12)),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('تراجع')),
        TextButton(
          onPressed: () => Navigator.pop(context, (day: key, note: _note.text.trim())),
          child: const Text('سجّل الغياب', style: TextStyle(color: AppColors.danger)),
        ),
      ],
    );
  }
}
