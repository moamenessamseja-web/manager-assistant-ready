/// نماذج المورد: توريد متوقع، دفعة، تعديل.
library;

import 'package:flutter/material.dart';
import '../../design/app_theme.dart';
import '../../design/format.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import '../../models/supplier.dart';
import '../../services/storage_service.dart';

void showSupplierDeliverySheet(
    BuildContext context, Supplier s, VoidCallback onSaved) {
  final item = TextEditingController(text: s.itemType);
  final qty = TextEditingController();
  final unit = TextEditingController();
  DateTime expected = DateTime.now().add(const Duration(days: 1));

  showAppBottomSheet(
    context: context,
    title: 'توريد متوقع جديد',
    body: StatefulBuilder(
      builder: (ctx, setD) => Padding(
        padding: const EdgeInsets.all(AppSpace.x4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: item,
              decoration: const InputDecoration(labelText: 'الصنف'),
            ),
            const SizedBox(height: AppSpace.x3),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: qty,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'الكمية'),
                  ),
                ),
                const SizedBox(width: AppSpace.x3),
                Expanded(
                  child: TextField(
                    controller: unit,
                    decoration: const InputDecoration(
                      labelText: 'الوحدة',
                      hintText: 'مثال: كيلو، كرتونة',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.x3),
            Container(
              padding: const EdgeInsets.all(AppSpace.x3),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_outlined, size: 16),
                  const SizedBox(width: AppSpace.x2),
                  Expanded(
                    child: Text(
                      'متوقع: ${friendlyDateTime(expected)}',
                      style: AppText.body,
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: expected,
                        firstDate: DateTime.now(),
                        lastDate:
                            DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) setD(() => expected = picked);
                    },
                    child: const Text('تغيير'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.x6),
            FilledButton(
              onPressed: () async {
                s.deliveries.add(Delivery(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  item: item.text.trim(),
                  quantity: double.tryParse(qty.text),
                  unit: unit.text.trim(),
                  expectedDate: expected,
                ));
                await StorageService.saveSupplier(s);
                if (context.mounted) Navigator.pop(context);
                onSaved();
              },
              child: const Text('إضافة التوريد'),
            ),
          ],
        ),
      ),
    ),
  );
}

void showSupplierQuickPaymentSheet(
    BuildContext context, Supplier s, VoidCallback onSaved) {
  final amount = TextEditingController();

  showAppBottomSheet(
    context: context,
    title: 'تسجيل دفعة',
    body: Padding(
      padding: const EdgeInsets.all(AppSpace.x4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpace.x3),
            decoration: BoxDecoration(
              color: AppColors.accentTint,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: AppColors.accentStrong),
                const SizedBox(width: AppSpace.x2),
                Expanded(
                  child: Text(
                    'المستحق للمورد: ${s.balanceDue.toStringAsFixed(0)} ج',
                    style: AppText.body.copyWith(color: AppColors.accentStrong),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.x4),
          TextField(
            controller: amount,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'المبلغ (ج)',
              hintText: 'مثال: 5000',
            ),
            autofocus: true,
          ),
          const SizedBox(height: AppSpace.x6),
          FilledButton(
            onPressed: () async {
              final amt = double.tryParse(amount.text) ?? 0;
              if (amt <= 0) return;
              s.payments.add(SupplierPayment(
                id: DateTime.now().millisecondsSinceEpoch.toString(),
                amount: amt,
                date: DateTime.now(),
              ));
              await StorageService.saveSupplier(s);
              if (context.mounted) Navigator.pop(context);
              onSaved();
            },
            child: const Text('تسجيل'),
          ),
        ],
      ),
    ),
  );
}

void showSupplierEditSheet(
    BuildContext context, Supplier s, VoidCallback onSaved) {
  final name = TextEditingController(text: s.name);
  final item = TextEditingController(text: s.itemType);
  final phone = TextEditingController(text: s.phone);

  showAppBottomSheet(
    context: context,
    title: 'تعديل ${s.name}',
    body: Padding(
      padding: const EdgeInsets.all(AppSpace.x4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: name,
            decoration: const InputDecoration(labelText: 'اسم المورد'),
          ),
          const SizedBox(height: AppSpace.x3),
          TextField(
            controller: item,
            decoration: const InputDecoration(labelText: 'الصنف'),
          ),
          const SizedBox(height: AppSpace.x3),
          TextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'التليفون'),
          ),
          const SizedBox(height: AppSpace.x6),
          FilledButton(
            onPressed: () async {
              if (name.text.trim().isEmpty) return;
              s.name = name.text.trim();
              s.itemType = item.text.trim();
              s.phone = phone.text.trim();
              await StorageService.saveSupplier(s);
              if (context.mounted) Navigator.pop(context);
              onSaved();
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    ),
  );
}
