import 'package:flutter_test/flutter_test.dart';
import 'package:gearlog/core/constants.dart';
import 'package:gearlog/features/planner/planner_logic.dart';

void main() {
  test('severity: dusty + stop-and-go = 0.7225, floor 0.5', () {
    expect(severityFactor(['dusty', 'stopAndGo'], conditionMultipliers), closeTo(0.7225, 1e-9));
    expect(severityFactor(conditionMultipliers.keys, conditionMultipliers), 0.5);
  });

  test('TC5 engine oil worked example (Report 9.3)', () {
    final r = computeSchedule(
      intervalKm: 10000, intervalMonths: 12, lastKm: 40000, lastDate: DateTime(2026, 1, 1),
      nowKm: 45000, now: DateTime(2026, 3, 1), kmPerDay: 25, severity: 0.7225,
    );
    expect(r.nextDueKm, closeTo(47225, 0.1));
    expect(r.wear, closeTo(0.692, 0.001));
    expect(r.status, 'ok');
    expect(r.drivenBy, 'distance');
  });

  test('status thresholds', () {
    ScheduleResult at(double km) => computeSchedule(
        intervalKm: 10000, intervalMonths: 120, lastKm: 0, lastDate: DateTime(2026, 1, 1),
        nowKm: km, now: DateTime(2026, 2, 1), kmPerDay: 30, severity: 1);
    expect(at(2000).status, 'ok');
    expect(at(8600).status, 'soon');
    expect(at(10000).status, 'overdue');
  });

  test('time clock wins for a barely driven car', () {
    final r = computeSchedule(
        intervalKm: 10000, intervalMonths: 12, lastKm: 0, lastDate: DateTime(2025, 1, 1),
        nowKm: 500, now: DateTime(2026, 2, 1), kmPerDay: 1, severity: 1);
    expect(r.drivenBy, 'time');
    expect(r.status, 'overdue');
  });

  test('km/day from 90-day window, fallback to monthly average', () {
    final now = DateTime(2026, 6, 30);
    final kmd = estimateKmPerDay([(date: DateTime(2026, 4, 15), km: 1000.0), (date: DateTime(2026, 6, 14), km: 2200.0)], now);
    expect(kmd, closeTo(20, 1e-9));
    expect(estimateKmPerDay([], now, fallbackKmPerMonth: 1500), closeTo(1500 / 30.4375, 1e-9));
  });
}
