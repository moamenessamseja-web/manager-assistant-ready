/// نموذج «فتح شيفت».
library;

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../design/app_theme.dart';
import '../../design/format.dart';
import '../../design/tokens.dart';
import '../../services/closing_service.dart';
import '../../services/day_start_prefs.dart';
import '../../services/shift_definitions.dart';
import '../../services/storage_service.dart';
import '../form_sheet.dart';

class StartShiftForm extends StatefulWidget {
  final DayStart dayStart;
  const StartShiftForm({super.key, required this.dayStart});
  @override
  State<StartShiftForm> createState() => _StartFormState();
}

class _StartFormState extends State<StartShiftForm> {
  late final List<ShiftDefinition> _defs = ShiftDefinitions.read();
  late final TextEditingController _name;
  late final TextEditingController _cash;
  final String _id = const Uuid().v4();
  late final _people = StorageService.employees().where((e) => !e.archived).toList();
  final Set<String> _staff = {};
  String? _custodian;
  late int? _plannedStart = _defs.first.startMinute;
  late int? _plannedEnd = _defs.first.endMinute;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: _defs.first.name);
    final s = ClosingService.suggestedOpeningCash(StorageService.shifts());
    _cash = TextEditingController(text: s == 0 ? '' : s.toStringAsFixed(s == s.roundToDouble() ? 0 : 2));
  }

  @override
  void dispose() {
    _name.dispose();
    _cash.dispose();
    super.dispose();
  }

  String _fmt(int minutes) => formatDayStart(minutes ~/ 60, minutes % 60);

  /// «اتقفل على X وبتفتح بـ Y (فرق Z)» — بيتحدّث مع الكتابة. null لو مفيش شيفت
  /// سابق أو الرقم مش صالح (الخطأ بيظهر عند الحفظ).
  String? _handoverLine() {
    final txt = _cash.text.trim();
    final v = txt.isEmpty ? 0.0 : parseMoney(txt);
    if (v == null) return null;
    return ClosingService.openingHandoverLine(StorageService.shifts(), v, fmt: money);
  }

  Future<void> _pickPlanned(bool isStart) async {
    final cur = (isStart ? _plannedStart : _plannedEnd) ?? (isStart ? 8 * 60 : 16 * 60);
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60),
      helpText: isStart ? 'ميعاد بداية الشيفت (مخطط)' : 'ميعاد نهاية الشيفت (مخطط)',
      initialEntryMode: TimePickerEntryMode.input,
    );
    if (t == null || !mounted) return;
    setState(() {
      if (isStart) {
        _plannedStart = t.hour * 60 + t.minute;
      } else {
        _plannedEnd = t.hour * 60 + t.minute;
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final cash = _cash.text.trim().isEmpty ? 0.0 : parseMoney(_cash.text);
    if (cash == null || cash < 0) {
      setState(() => _error = 'اكتب الكاش الافتتاحي أرقام فقط (أو سيبه فاضي = صفر).');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final s = ClosingService.startShift(StorageService.shifts(),
          id: _id,
          name: _name.text,
          openingCash: cash,
          now: DateTime.now(),
          startHour: widget.dayStart.hour,
          startMinute: widget.dayStart.minute,
          participantIds: _staff.toList(),
          custodianId: _custodian,
          plannedStartMinute: _plannedStart,
          plannedEndMinute: _plannedEnd);
      await StorageService.saveShift(s);
      if (mounted) Navigator.pop(context);
    } on ClosingException catch (e) {
      setState(() {
        _error = e.message;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => FormSheet(
        title: 'ابدأ شيفت',
        error: _error,
        saving: _saving,
        onSave: _save,
        saveLabel: 'ابدأ',
        children: [
          Wrap(spacing: AppSpace.x2, children: [
            for (final d in _defs)
              ActionChip(
                label: Text(d.name),
                // الاختصار بيحط الاسم ومواعيد التعريف (ولو التعريف من غير مواعيد بيفضّيها).
                onPressed: () => setState(() {
                  _name.text = d.name;
                  _plannedStart = d.startMinute;
                  _plannedEnd = d.endMinute;
                }),
              ),
          ]),
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'اسم الشيفت')),
          TextField(
              controller: _cash,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'الكاش الافتتاحي في الدرج (جنيه)')),
          if (_handoverLine() != null) Text(_handoverLine()!, style: AppText.caption),
          if (_people.isNotEmpty) ...[
            Text('الموظفين المشاركين (اختياري)', style: AppText.label),
            Wrap(spacing: AppSpace.x2, children: [
              for (final e in _people)
                FilterChip(
                  label: Text(e.name),
                  selected: _staff.contains(e.id),
                  onSelected: (v) => setState(() {
                    if (v) {
                      _staff.add(e.id);
                    } else {
                      _staff.remove(e.id);
                      if (_custodian == e.id) _custodian = null;
                    }
                  }),
                ),
            ]),
            Text('مسؤول العهدة (اختياري)', style: AppText.label),
            Wrap(spacing: AppSpace.x2, children: [
              for (final e in _people)
                ChoiceChip(
                  label: Text(e.name),
                  selected: _custodian == e.id,
                  onSelected: (v) => setState(() {
                    if (v) {
                      _custodian = e.id;
                      _staff.add(e.id);
                    } else {
                      _custodian = null;
                    }
                  }),
                ),
            ]),
          ],
          Text('مواعيد الشيفت المخططة (اختياري)', style: AppText.label),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _pickPlanned(true),
                child: Text(_plannedStart == null ? 'بداية مخططة' : 'من ${_fmt(_plannedStart!)}'),
              ),
            ),
            const SizedBox(width: AppSpace.x2),
            Expanded(
              child: OutlinedButton(
                onPressed: () => _pickPlanned(false),
                child: Text(_plannedEnd == null ? 'نهاية مخططة' : 'إلى ${_fmt(_plannedEnd!)}'),
              ),
            ),
          ]),
          if (_plannedStart != null || _plannedEnd != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => setState(() {
                  _plannedStart = null;
                  _plannedEnd = null;
                }),
                child: const Text('مسح المواعيد'),
              ),
            ),
        ],
      );
}
