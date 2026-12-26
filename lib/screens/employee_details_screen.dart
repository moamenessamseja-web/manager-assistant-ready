import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../models/audit_entry.dart';
import 'void_dialog.dart';
import '../models/employee.dart';
import '../services/attendance_rules.dart';
import '../services/storage_service.dart';
import '../design/tokens.dart';
import '../design/format.dart';
import 'employee/absence_dialog.dart';
import 'employee/action_grid.dart';
import 'employee/activity_tab.dart';
import 'employee/attendance_tab.dart';
import 'employee/data_tab.dart';
import 'employee/edit_sheet.dart';
import 'employee/financial_card.dart';
import 'employee/money_sheets.dart';
import 'employee/money_tab.dart';
import 'employee/profile_card.dart';

/// ملف العامل الحقيقي (To Accio §3) — قابل للتحرير، بصورته وبياناته،
/// وسجل حضور بوقت دخول/خروج حقيقي (§5)، وكل حركة مالية بمسارها الصحيح.
/// إجراء يتفتح تلقائي أول ما الشاشة تظهر (من «الإجراء السريع»).
enum EmployeeQuickAction { advance, salaryPayment }

class EmployeeDetailsScreen extends StatefulWidget {
  final Employee employee;
  final EmployeeQuickAction? initialAction;
  const EmployeeDetailsScreen(
      {super.key, required this.employee, this.initialAction});

  @override
  State<EmployeeDetailsScreen> createState() => _S();
}

class _S extends State<EmployeeDetailsScreen> {
  late Employee e;
  int _tab = 0; // 0=النشاط 1=الحضور 2=المالية 3=البيانات

  @override
  void initState() {
    super.initState();
    e = widget.employee;
    final action = widget.initialAction;
    if (action != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (action == EmployeeQuickAction.advance) {
          _addAdvance();
        } else {
          _addPayment();
        }
      });
    }
  }

  // ───────────────────────── أفعال ─────────────────────────

  Future<void> _save({String? msg}) async {
    await StorageService.saveEmployee(e);
    if (mounted) setState(() {});
    if (msg != null && mounted) _snack(msg);
  }

  void _snack(String m) {
    final s = ScaffoldMessenger.of(context);
    s.hideCurrentSnackBar();
    s.showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _markAttendance() async {
    if (e.isPresentToday) {
      _snack('${e.name} مسجل حاضر النهاردة بالفعل');
      return;
    }
    final blocked = AttendanceRules.presentBlockedReason(e, AttendanceRules.dayKey(DateTime.now()));
    if (blocked != null) {
      _snack(blocked);
      return;
    }
    e.markAttendance(DateTime.now());
    await _save(msg: 'تم تسجيل حضور ${e.name} — ${clockTime(DateTime.now())}');
  }

  /// غياب **مسجّل صراحةً** ليوم (النهاردة افتراضيًا). مالوش أثر على الراتب.
  /// يوم من غير حضور ومن غير غياب مسجّل = «لسه ما اتسجلش» مش غياب.
  Future<void> _markAbsence() async {
    final today = DateTime.now();
    final first = DateTime(e.startDate.year, e.startDate.month, e.startDate.day);
    final picked = await showDialog<({String day, String note})>(
      context: context,
      builder: (_) => AbsenceDialog(
        name: e.name,
        first: first.isAfter(today) ? today : first,
        last: today,
      ),
    );
    if (picked == null || !mounted) return;
    final blocked = AttendanceRules.absentBlockedReason(e, picked.day);
    if (blocked != null) {
      _snack(blocked);
      return;
    }
    e.markAbsence(picked.day, note: picked.note);
    await _save(msg: 'تم تسجيل غياب ${e.name} — ${picked.day}');
  }

  Future<void> _markCheckout() async {
    final entry = e.todayEntry;
    if (entry == null) {
      _snack('سجّل الحضور الأول');
      return;
    }
    if (entry.checkOut != null) {
      _snack('الانصراف مسجل بالفعل النهاردة');
      return;
    }
    e.markCheckout(DateTime.now());
    await _save(msg: 'تم تسجيل انصراف ${e.name} — ${clockTime(DateTime.now())}');
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800);
      if (picked == null) return;
      // نحفظ نسخة داخل مجلد التطبيق حتى لا تُفقد عند تفريغ الكاش.
      final dir = await getApplicationDocumentsDirectory();
      final photosDir = Directory('${dir.path}/employee_photos');
      if (!photosDir.existsSync()) photosDir.createSync(recursive: true);
      final dest = '${photosDir.path}/${e.id}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await File(picked.path).copy(dest);
      e.photoPath = dest;
      await _save(msg: 'تم تحديث صورة ${e.name}');
    } catch (err) {
      if (mounted) _snack('تعذّر اختيار الصورة');
    }
  }

  Future<void> _removePhoto() async {
    e.photoPath = '';
    await _save(msg: 'تم حذف الصورة');
  }

  // ───────────────────────── نماذج مالية ─────────────────────────

  void _refresh() {
    if (mounted) setState(() {});
  }

  EmployeeSheetHooks get _hooks => (snack: _snack, saved: _refresh);
  Future<void> _addAdvance() => showAdvanceSheet(context, e, _hooks);
  Future<void> _addPayment() => showSalaryPaymentSheet(context, e, _hooks);
  Future<void> _editDialog() => showEmployeeEditSheet(context, e, _refresh);

  Future<void> _deleteNote(int i) async {
    // الملاحظة مش حركة مالية: حذف عادي بعد تأكيد.
    final ok = await _confirm('حذف الملاحظة؟', 'لا يمكن التراجع.');
    if (ok != true) return;
    e.notes.removeAt(i);
    await _save(msg: 'تم حذف الملاحظة');
  }

  void _copyPhone() {
    Clipboard.setData(ClipboardData(text: e.phone));
    _snack('تم نسخ رقم ${e.name}');
  }

  Future<void> _archive() async {
    e.archived = !e.archived;
    await _save(msg: e.archived ? 'تم أرشفة ${e.name}' : 'تم إلغاء أرشفة ${e.name}');
  }

  Future<void> _safeDelete() async {
    if (e.hasHistory) {
      await showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('لا يمكن الحذف النهائي'),
          content: Text('${e.name} عنده سجلات حضور/مالية. استخدم الأرشفة للحفاظ على التاريخ.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('تمام')),
          ],
        ),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('حذف العامل نهائيًا؟'),
        content: const Text('لا يوجد أي سجل مرتبط، فالحذف آمن — لكن لا يمكن التراجع.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await StorageService.deleteEmployee(e.id);
    if (mounted) Navigator.pop(context);
  }

  // ───────────────────────── بناء ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(e.name),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'edit') _editDialog();
              else if (v == 'archive') _archive();
              else if (v == 'delete') _safeDelete();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('تعديل الملف')),
              PopupMenuItem(
                  value: 'archive', child: Text(e.archived ? 'إلغاء الأرشفة' : 'أرشفة')),
              if (!e.hasHistory)
                const PopupMenuItem(value: 'delete', child: Text('حذف نهائي')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.x4),
        children: [
          EmployeeProfileCard(
            employee: e,
            onPickPhoto: _pickPhoto,
            onRemovePhoto: _removePhoto,
            onCopyPhone: _copyPhone,
          ),
          const SizedBox(height: AppSpace.x3),
          EmployeeFinancialCard(employee: e),
          const SizedBox(height: AppSpace.x3),
          EmployeeActionGrid(
            employee: e,
            onAttendance: _markAttendance,
            onCheckout: _markCheckout,
            onAdvance: _addAdvance,
            onPayment: _addPayment,
            onDeduction: () => showDeductionSheet(context, e, _hooks),
            onBonus: () => showBonusSheet(context, e, _hooks),
            onNote: () => showNoteSheet(context, e, _hooks),
            onEdit: _editDialog,
            onTip: () => showTipSheet(context, e, _hooks),
            onAbsence: _markAbsence,
          ),
          const SizedBox(height: AppSpace.x4),
          _segmented(),
          const SizedBox(height: AppSpace.x3),
          ...switch (_tab) {
            0 => employeeActivityTab(e),
            1 => employeeAttendanceTab(e, _voidRecord),
            2 => employeeMoneyTab(e, _voidRecord, _deleteNote),
            _ => employeeDataTab(e, onEdit: _editDialog, onArchive: _archive),
          },
          const SizedBox(height: AppSpace.x16),
        ],
      ),
    );
  }

  Widget _segmented() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (var i = 0;
              i < ['النشاط', 'الحضور', 'المالية', 'البيانات'].length;
              i++) ...[
            if (i > 0) const SizedBox(width: AppSpace.x2),
            ChoiceChip(
              label: Text(['النشاط', 'الحضور', 'المالية', 'البيانات'][i]),
              selected: _tab == i,
              onSelected: (_) => setState(() => _tab = i),
            ),
          ],
        ]),
      );

  /// إلغاء حركة مالية بسبب مسجّل (مش حذف صامت) — الأصل بيتحفظ في سجل التصحيحات.
  Future<void> _voidRecord(String type, String label, double? amount, String recordId,
      Map<String, dynamic> original, String when, VoidCallback remove) async {
    final sum = '$label${amount == null ? '' : ' ${money(amount)}'} — $when';
    await voidWithAudit(
      context,
      title: 'إلغاء $label',
      summary: sum,
      entry: (id, reason, at) => AuditEntry(
        id: id,
        at: at,
        action: 'void',
        ownerType: 'employee',
        ownerId: e.id,
        ownerName: e.name,
        recordType: type,
        recordId: recordId,
        summary: sum,
        amount: amount,
        reason: reason,
        original: original,
      ),
      apply: () async {
        remove();
        await _save(msg: 'تم إلغاء $label — اتسجّل في سجل التصحيحات');
      },
    );
  }

  Future<bool?> _confirm(String title, String message) => showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('حذف', style: TextStyle(color: AppColors.danger)),
            ),
          ],
        ),
      );
}
