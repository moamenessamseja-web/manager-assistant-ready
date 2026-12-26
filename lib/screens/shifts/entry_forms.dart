/// نماذج إدخال الحركات على الشيفت المفتوح.
library;

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../design/format.dart';
import '../../models/shift.dart';
import '../../services/storage_service.dart';
import '../form_sheet.dart';

class CashEntryForm extends StatefulWidget {
  final Shift shift;
  final String kind;
  const CashEntryForm({super.key, required this.shift, required this.kind});
  @override
  State<CashEntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<CashEntryForm> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final String _id = const Uuid().v4();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final v = parseMoney(_amount.text);
    if (v == null || v <= 0) {
      setState(() => _error = 'اكتب المبلغ أرقام فقط وأكبر من صفر.');
      return;
    }
    setState(() => _saving = true);
    final s = StorageService.shifts().firstWhere((x) => x.id == widget.shift.id);
    if (s.isClosed) {
      setState(() {
        _error = 'الشيفت اتقفل.';
        _saving = false;
      });
      return;
    }
    if (!s.entries.any((e) => e.id == _id)) {
      s.entries.add(CashEntry(
          id: _id, kind: widget.kind, amount: v, note: _note.text.trim(), date: DateTime.now()));
      await StorageService.saveShift(s);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => FormSheet(
        title: widget.kind == 'income' ? 'دخل نقدي آخر' : 'مصروف نقدي (تشغيل)',
        error: _error,
        saving: _saving,
        onSave: _save,
        children: [
          TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'المبلغ (جنيه)')),
          TextField(controller: _note, decoration: const InputDecoration(labelText: 'بيان (مثلًا: ثلج)')),
        ],
      );
}

class CashSalesForm extends StatefulWidget {
  final Shift shift;
  const CashSalesForm({required this.shift});
  @override
  State<CashSalesForm> createState() => _CashSalesFormState();
}

class _CashSalesFormState extends State<CashSalesForm> {
  late final TextEditingController _v;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = widget.shift.cashSales;
    _v = TextEditingController(text: c == 0 ? '' : c.toStringAsFixed(c == c.roundToDouble() ? 0 : 2));
  }

  @override
  void dispose() {
    _v.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final v = _v.text.trim().isEmpty ? 0.0 : parseMoney(_v.text);
    if (v == null || v < 0) {
      setState(() => _error = 'اكتب المبلغ أرقام فقط.');
      return;
    }
    final s = StorageService.shifts().firstWhere((x) => x.id == widget.shift.id);
    if (s.isClosed) {
      setState(() => _error = 'الشيفت اتقفل.');
      return;
    }
    s.cashSales = v;
    await StorageService.saveShift(s);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => FormSheet(
        title: 'مبيعات الكاش للشيفت',
        error: _error,
        onSave: _save,
        children: [
          const Text('إجمالي اللي اتباع كاش في الشيفت ده (مفيش كاشير في التطبيق، فبتدخله إنت). بيتحدّث لحد الإقفال.',
              style: TextStyle(fontSize: 12)),
          TextField(
              controller: _v,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'إجمالي مبيعات الكاش (جنيه)')),
        ],
      );
}
