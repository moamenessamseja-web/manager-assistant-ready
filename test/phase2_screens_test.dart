import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:manager_assistant/models/employee.dart';
import 'package:manager_assistant/screens/employee/attendance_rows.dart';

/// Phase 2: الشاشة «تجميع» بس؛ الودجات والحسابات في ملفاتها.
void main() {
  test('الشاشات اللي اتفككت ما ترجعش تكبر', () {
    for (final name in ['employee_details', 'shifts', 'chat', 'supplier_details']) {
      final lines = File('lib/screens/${name}_screen.dart').readAsLinesSync().length;
      expect(lines, lessThan(500), reason: name);
    }
  });

  test('attendanceRows: حضور وغياب مترتبين من الأحدث', () {
    final e = Employee(
        id: '1', name: 'أ', role: '', salaryMonthly: 0, startDate: DateTime(2026, 1, 1));
    e.markAttendance(DateTime(2026, 3, 1, 9, 30));
    e.markAbsence('2026-03-02', note: 'إجازة');
    final rows = attendanceRows(e);
    expect(rows.map((r) => r.day), ['2026-03-02', '2026-03-01']);
    expect(rows.first.absent, isTrue);
    expect(rows.first.note, 'إجازة');
    expect(rows.first.hasTime, isFalse);
    expect(rows.last.checkIn, DateTime(2026, 3, 1, 9, 30));
  });
}
