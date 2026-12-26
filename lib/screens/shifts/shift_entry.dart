/// فتح نماذج الشيفت من خارج الشاشة (الإجراء السريع وكارت النهارده).
library;

import 'package:flutter/material.dart';
import '../../services/closing_service.dart';
import '../../services/day_start_prefs.dart';
import '../../services/storage_service.dart';
import '../form_sheet.dart';
import 'close_shift_form.dart';
import 'entry_forms.dart';
import 'start_shift_form.dart';

/// أنواع الإدخال على الشيفت المفتوح اللي «الإجراء السريع» بيفتحها.
enum ShiftQuickEntry { cashSales, income, expense }

/// يفتح **نفس** نموذج الإدخال الموجود في شاشة الشيفت للشيفت المفتوح حاليًا.
/// يرجّع false من غير ما يفتح ولا يسجّل حاجة لو مفيش شيفت مفتوح (الحركات دي
/// بتتسجّل على شيفت بس؛ ماتغيّرش).
bool openShiftEntryForm(BuildContext context, ShiftQuickEntry kind) {
  final open = ClosingService.openShiftOf(StorageService.shifts());
  if (open == null) return false;
  final Widget form;
  switch (kind) {
    case ShiftQuickEntry.cashSales:
      form = CashSalesForm(shift: open);
      break;
    case ShiftQuickEntry.income:
      form = CashEntryForm(shift: open, kind: 'income');
      break;
    case ShiftQuickEntry.expense:
      form = CashEntryForm(shift: open, kind: 'expense');
      break;
  }
  showFormSheet<void>(context, form);
  return true;
}

/// يفتح نموذج «فتح شيفت» الموجود (نفس اللي في شاشة الشيفتات).
void openStartShiftForm(BuildContext context) {
  showFormSheet<void>(context, StartShiftForm(dayStart: DayStartPrefs.read()));
}

/// يفتح نموذج «إقفال الشيفت» الموجود للشيفت المفتوح. false لو مفيش شيفت مفتوح.
bool openCloseShiftForm(BuildContext context) {
  final open = ClosingService.openShiftOf(StorageService.shifts());
  if (open == null) return false;
  final live = ClosingService.totalsOfShift(open,
      now: DateTime.now(),
      employees: StorageService.employees(),
      suppliers: StorageService.suppliers(),
      customers: StorageService.customers());
  showFormSheet<void>(context, CloseShiftForm(shift: open, live: live));
  return true;
}
