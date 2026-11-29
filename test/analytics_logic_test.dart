import 'package:flutter_test/flutter_test.dart';
import 'package:gearlog/features/analytics/analytics_logic.dart';
import 'package:gearlog/features/records/service_record.dart';

ServiceRecord rec(String type, DateTime d, double odo, double cost, [List<RecordItem> items = const []]) =>
    ServiceRecord(type: type, date: d, odometerKm: odo, totalCost: cost, items: items);

void main() {
  final now = DateTime(2026, 6, 15);
  final recs = [
    rec('service', DateTime(2026, 6, 1), 50000, 10000, const [RecordItem(name: 'Oil', componentKey: 'engine_oil', cost: 10000)]),
    rec('service', DateTime(2025, 12, 1), 40000, 8000, const [RecordItem(name: 'Oil', componentKey: 'engine_oil', cost: 8000)]),
    rec('repair', DateTime(2026, 1, 1), 42000, 6000),
  ];

  test('monthly spend buckets by month, 12 entries', () {
    final m = monthlySpend(recs, now);
    expect(m.length, 12);
    expect(m.last.total, 10000);
  });

  test('cost per km = spend / distance', () {
    expect(costPerKm(recs, 50000), closeTo(24000 / 10000, 1e-9));
    expect(costPerKm([], 1000), isNull);
  });

  test('forecast: median of past component costs + 12 x monthly repair average', () {
    final f = forecast12(recs, [(key: 'engine_oil', due: DateTime(2026, 9, 1)), (key: 'tyres', due: DateTime(2030, 1, 1))], now);
    expect(f.perComponent.keys, ['engine_oil']);
    expect(f.perComponent['engine_oil'], 9000);
    expect(f.unscheduledPerMonth, greaterThan(0));
    expect(f.total, closeTo(9000 + 12 * f.unscheduledPerMonth, 1e-6));
  });
}
