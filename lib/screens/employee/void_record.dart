/// توقيع «إلغاء حركة بسبب مسجّل» اللي التبويبات بتطلبه من الشاشة.
library;

import 'package:flutter/material.dart';

typedef EmployeeVoidRecord = Future<void> Function(String type, String label, double? amount,
    String recordId, Map<String, dynamic> original, String when, VoidCallback remove);
