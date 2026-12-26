/// نموذج تعديل ملف العامل.
library;

import 'package:flutter/material.dart';
import '../../design/format.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import '../../models/employee.dart';
import '../../services/storage_service.dart';

Future<void> showEmployeeEditSheet(
    BuildContext context, Employee e, VoidCallback onSaved) async {
  final n = TextEditingController(text: e.name);
  final r = TextEditingController(text: e.role);
  final s = TextEditingController(text: e.salaryMonthly.toStringAsFixed(0));
  final phone = TextEditingController(text: e.phone);
  final addr = TextEditingController(text: e.address);
  final idn = TextEditingController(text: e.idNumber);
  var start = e.startDate;
  var payType = e.payType;
  var shiftHours = e.shiftHours;
  var shiftPattern = e.shiftPattern;
  final rate = TextEditingController(
      text: e.payRate == 0 ? '' : e.payRate.toStringAsFixed(e.payRate == e.payRate.roundToDouble() ? 0 : 2));

  await showAppBottomSheet<void>(
    context: context,
    title: 'تعديل ${e.name}',
    body: StatefulBuilder(
      builder: (ctx, setSheet) => SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.x4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(controller: n, decoration: const InputDecoration(labelText: 'الاسم')),
            const SizedBox(height: AppSpace.x3),
            TextField(controller: r, decoration: const InputDecoration(labelText: 'الوظيفة')),
            const SizedBox(height: AppSpace.x3),
            DropdownButtonFormField<String>(
              initialValue: payType,
              decoration: const InputDecoration(labelText: 'طريقة الأجر'),
              items: const [
                DropdownMenuItem(value: 'monthly', child: Text('شهري')),
                DropdownMenuItem(value: 'daily', child: Text('يومية')),
                DropdownMenuItem(value: 'shift', child: Text('بالشيفت')),
                DropdownMenuItem(value: 'hourly', child: Text('بالساعة')),
              ],
              onChanged: (v) => setSheet(() => payType = v ?? 'monthly'),
            ),
            const SizedBox(height: AppSpace.x3),
            if (payType == 'monthly')
              TextField(
                controller: s,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'المرتب الشهري (ج)'),
              )
            else
              TextField(
                controller: rate,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                    labelText: payType == 'daily'
                        ? 'اليومية (ج)'
                        : payType == 'shift'
                            ? 'سعر الشيفت (ج)'
                            : 'سعر الساعة (ج)'),
              ),
            const SizedBox(height: AppSpace.x3),
            DropdownButtonFormField<int>(
              initialValue: shiftHours,
              decoration: const InputDecoration(labelText: 'طول الشيفت (جدول الشغل — منفصل عن الأجر)'),
              items: const [
                DropdownMenuItem(value: 0, child: Text('غير محدد')),
                DropdownMenuItem(value: 8, child: Text('٨ ساعات')),
                DropdownMenuItem(value: 12, child: Text('١٢ ساعة')),
              ],
              onChanged: (v) => setSheet(() => shiftHours = v ?? 0),
            ),
            const SizedBox(height: AppSpace.x3),
            DropdownButtonFormField<String>(
              initialValue: shiftPattern,
              decoration: const InputDecoration(labelText: 'نمط الشيفت'),
              items: const [
                DropdownMenuItem(value: 'fixed', child: Text('ثابت')),
                DropdownMenuItem(value: 'rotating', child: Text('متناوب')),
              ],
              onChanged: (v) => setSheet(() => shiftPattern = v ?? 'fixed'),
            ),
            const SizedBox(height: AppSpace.x3),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'رقم التليفون'),
            ),
            const SizedBox(height: AppSpace.x3),
            TextField(controller: addr, decoration: const InputDecoration(labelText: 'العنوان')),
            const SizedBox(height: AppSpace.x3),
            TextField(
              controller: idn,
              decoration: const InputDecoration(labelText: 'الرقم القومي / الهوية'),
            ),
            const SizedBox(height: AppSpace.x3),
            InkWell(
              onTap: () async {
                final picked = await showDatePicker(
                  context: ctx,
                  initialDate: start,
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now(),
                );
                if (picked != null) setSheet(() => start = picked);
              },
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'تاريخ بداية العمل'),
                child: Row(children: [
                  Expanded(child: Text(arabicDate(start))),
                  const Icon(Icons.calendar_today_outlined, size: AppIconSize.sm),
                ]),
              ),
            ),
            const SizedBox(height: AppSpace.x6),
            FilledButton(
              onPressed: () async {
                e.name = n.text.trim().isEmpty ? e.name : n.text.trim();
                e.role = r.text.trim();
                if (payType == 'monthly') {
                  e.salaryMonthly = double.tryParse(s.text.trim()) ?? e.salaryMonthly;
                } else {
                  final pr = double.tryParse(rate.text.trim());
                  if (pr == null || pr <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('اكتب السعر (أكبر من صفر) عشان يتحسب الأجر.')));
                    return;
                  }
                  e.payRate = pr;
                }
                e.payType = payType;
                e.shiftHours = shiftHours;
                e.shiftPattern = shiftPattern;
                e.phone = phone.text.trim();
                e.address = addr.text.trim();
                e.idNumber = idn.text.trim();
                e.startDate = start;
                await StorageService.saveEmployee(e);
                if (context.mounted) Navigator.pop(context);
                onSaved();
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    ),
  );
}
