import 'package:flutter/material.dart';
import '../design/app_theme.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../services/day_start_prefs.dart' show formatDayStart;
import '../services/shift_definitions.dart';
import 'form_sheet.dart';

class _Row {
  final TextEditingController name;
  int? start;
  int? end;
  _Row(String n, {this.start, this.end}) : name = TextEditingController(text: n);
}

/// تعريف الشيفتات: عدد (١ - ٦)، اسم، وميعاد بداية/نهاية مخطط اختياري لكل شيفت.
/// بيظهروا كاقتراحات في «ابدأ شيفت». مابيغيّرش أي شيفت اتفتح قبل كده.
class ShiftDefinitionsForm extends StatefulWidget {
  const ShiftDefinitionsForm({super.key});
  @override
  State<ShiftDefinitionsForm> createState() => _ShiftDefinitionsFormState();
}

class _ShiftDefinitionsFormState extends State<ShiftDefinitionsForm> {
  late List<_Row> _rows;
  // المحرّرات اللي اتشالت: بتتخلّص في dispose عشان الـTextField ممكن لسه في الشجرة.
  final List<TextEditingController> _removed = [];
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _rows = _fromList(ShiftDefinitions.read());
  }

  List<_Row> _fromList(List<ShiftDefinition> l) =>
      [for (final d in l) _Row(d.name, start: d.startMinute, end: d.endMinute)];

  @override
  void dispose() {
    for (final r in _rows) {
      r.name.dispose();
    }
    for (final c in _removed) {
      c.dispose();
    }
    super.dispose();
  }

  String _fmt(int minutes) => formatDayStart(minutes ~/ 60, minutes % 60);

  Future<void> _pick(_Row r, bool isStart) async {
    final cur = (isStart ? r.start : r.end) ?? (isStart ? 8 * 60 : 16 * 60);
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60),
      helpText: isStart ? 'ميعاد بداية الشيفت (مخطط)' : 'ميعاد نهاية الشيفت (مخطط)',
      initialEntryMode: TimePickerEntryMode.input,
    );
    if (t == null || !mounted) return;
    setState(() {
      if (isStart) {
        r.start = t.hour * 60 + t.minute;
      } else {
        r.end = t.hour * 60 + t.minute;
      }
    });
  }

  void _add() {
    if (_rows.length >= ShiftDefinitions.maxCount) return;
    setState(() {
      _error = null;
      _rows.add(_Row(''));
    });
  }

  void _remove(int i) {
    if (_rows.length <= 1) return;
    setState(() {
      _error = null;
      _removed.add(_rows.removeAt(i).name);
    });
  }

  void _resetToDefaults() {
    setState(() {
      _error = null;
      _removed.addAll(_rows.map((r) => r.name));
      _rows = _fromList(ShiftDefinitions.defaults);
    });
  }

  List<ShiftDefinition> _current() => [
        for (final r in _rows)
          ShiftDefinition(ShiftDefinitions.cleanName(r.name.text),
              startMinute: r.start, endMinute: r.end),
      ];

  Future<void> _save() async {
    if (_saving) return;
    final list = _current();
    final err = ShiftDefinitions.validate(list);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      // نفس الافتراضي بالظبط = نمسح المفتاح (بدل ما نثبّت نسخة منه).
      final sameAsDefault = list.length == ShiftDefinitions.defaults.length &&
          [for (var i = 0; i < list.length; i++) list[i] == ShiftDefinitions.defaults[i]]
              .every((e) => e);
      if (sameAsDefault) {
        await ShiftDefinitions.reset();
      } else {
        await ShiftDefinitions.write(list);
      }
      if (mounted) Navigator.pop(context, true);
    } on ArgumentError catch (e) {
      setState(() {
        _error = '${e.message}';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => FormSheet(
        title: 'تعريف الشيفتات',
        error: _error,
        saving: _saving,
        onSave: _save,
        children: [
          Text(
            'حدّد عدد الشيفتات وأسماءها ومواعيدها (اختياري). بتظهر كاختصارات في «ابدأ شيفت». '
            'مابتغيّرش أي شيفت اتفتح قبل كده.',
            style: AppText.caption,
          ),
          for (var i = 0; i < _rows.length; i++)
            AppCard(
              padding: const EdgeInsets.all(AppSpace.x3),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: TextField(
                      key: Key('shiftdef-name-$i'),
                      controller: _rows[i].name,
                      maxLength: ShiftDefinitions.maxNameLength,
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                      decoration: InputDecoration(labelText: 'اسم الشيفت ${i + 1}', counterText: ''),
                    ),
                  ),
                  IconButton(
                    key: Key('shiftdef-remove-$i'),
                    tooltip: 'احذف الشيفت',
                    onPressed: _rows.length <= 1 ? null : () => _remove(i),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ]),
                const SizedBox(height: AppSpace.x2),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      key: Key('shiftdef-start-$i'),
                      onPressed: () => _pick(_rows[i], true),
                      child: Text(_rows[i].start == null ? 'بداية مخططة' : 'من ${_fmt(_rows[i].start!)}'),
                    ),
                  ),
                  const SizedBox(width: AppSpace.x2),
                  Expanded(
                    child: OutlinedButton(
                      key: Key('shiftdef-end-$i'),
                      onPressed: () => _pick(_rows[i], false),
                      child: Text(_rows[i].end == null ? 'نهاية مخططة' : 'إلى ${_fmt(_rows[i].end!)}'),
                    ),
                  ),
                ]),
                if (_rows[i].start != null || _rows[i].end != null)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      key: Key('shiftdef-clear-$i'),
                      onPressed: () => setState(() {
                        _rows[i].start = null;
                        _rows[i].end = null;
                      }),
                      child: const Text('مسح المواعيد'),
                    ),
                  ),
              ]),
            ),
          Wrap(spacing: AppSpace.x2, runSpacing: AppSpace.x2, children: [
            OutlinedButton.icon(
              key: const Key('shiftdef-add'),
              onPressed: _rows.length >= ShiftDefinitions.maxCount ? null : _add,
              icon: const Icon(Icons.add),
              label: Text(_rows.length >= ShiftDefinitions.maxCount
                  ? 'وصلت لأقصى عدد (${ShiftDefinitions.maxCount})'
                  : 'إضافة شيفت'),
            ),
            TextButton(
              key: const Key('shiftdef-reset'),
              onPressed: _resetToDefaults,
              child: const Text('رجّع الافتراضي'),
            ),
          ]),
        ],
      );
}
