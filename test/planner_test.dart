import 'package:flutter_test/flutter_test.dart';
import 'package:gearlog_application/planner.dart';

void main() {
  test('engine oil worked example', () {
    final result = computeSchedule(
      label: 'Engine oil',
      intervalKm: 10000,
      intervalMonths: 12,
      lastKm: 40000,
      lastDate: DateTime(2026, 1, 1),
      nowKm: 45000,
      now: DateTime(2026, 3, 1),
      kmPerDay: 25,
      severity: 0.7225,
    );

    expect(result.nextDueKm, closeTo(47225, 0.1));
    expect(result.wear, closeTo(0.692, 0.001));
    expect(result.status, 'ok');
  });
}
