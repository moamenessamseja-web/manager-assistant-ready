import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:manager_assistant/design/format.dart';
import 'package:manager_assistant/models/attendance_status.dart';
import 'package:manager_assistant/services/local_command_parser.dart';

/// Phase 1: اتجاه الاعتماد واحد (design ← models ← services ← screens ← main)
/// ومفيش دوائر استيراد. الحارس ده بيقرأ المصدر نفسه.
Map<String, List<String>> _graph() {
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));
  final directive = RegExp(r"^\s*(?:import|export)\s+'([^']+)'", multiLine: true);
  final graph = <String, List<String>>{};
  for (final f in files) {
    final path = f.path.replaceAll('\\', '/');
    final deps = <String>[];
    for (final m in directive.allMatches(f.readAsStringSync())) {
      var u = m.group(1)!;
      if (u.startsWith('package:manager_assistant/')) {
        u = 'lib/${u.substring('package:manager_assistant/'.length)}';
        deps.add(u);
      } else if (!u.contains(':')) {
        deps.add(Uri.parse(path).resolve(u).path);
      }
    }
    graph[path] = deps;
  }
  return graph;
}

int _rank(String path) {
  const ranks = {'design': 0, 'models': 1, 'services': 2, 'screens': 3};
  final parts = path.split('/');
  return parts.length > 2 ? (ranks[parts[1]] ?? 4) : 4;
}

void main() {
  test('مفيش طبقة تحتانية بتستورد من طبقة فوقها', () {
    final bad = <String>[
      for (final e in _graph().entries)
        for (final d in e.value)
          if (_rank(e.key) < _rank(d)) '${e.key} -> $d',
    ];
    expect(bad, isEmpty);
  });

  test('مفيش دوائر استيراد', () {
    final g = _graph();
    final done = <String>{};
    final stack = <String>[];
    final cycles = <String>[];
    void visit(String v) {
      if (done.contains(v)) return;
      final at = stack.indexOf(v);
      if (at >= 0) {
        cycles.add([...stack.sublist(at), v].join(' -> '));
        return;
      }
      stack.add(v);
      for (final w in g[v] ?? const <String>[]) {
        visit(w);
      }
      stack.removeLast();
      done.add(v);
    }

    g.keys.forEach(visit);
    expect(cycles, isEmpty);
  });

  test('parseMoney: نفس السلوك بعد النقل', () {
    expect(parseMoney(' 1500 '), 1500);
    expect(parseMoney('١٥٠٠'), 1500);
    expect(parseMoney('۱۵۰۰'), 1500);
    expect(parseMoney('-50'), -50);
    expect(parseMoney(''), isNull);
    expect(parseMoney('abc'), isNull);
    // سلوك موجود من قبل Phase 1 (متثبّت عمدًا لحد قرار المالك): الكسور مرفوضة.
    expect(parseMoney('12.5'), isNull);
    expect(LocalCommandParser.normalize('أحمَد ٥'), 'احمد 5');
  });

  test('DayAttendance: نفس شكل JSON', () {
    const day = DayAttendance(present: [AttendanceRef('1', 'أ')]);
    final back = DayAttendance.fromJson(day.toJson());
    expect(back.presentIds, {'1'});
    expect(back.absent, isEmpty);
    expect(back.unrecorded, isEmpty);
  });
}
