import 'package:flutter_test/flutter_test.dart';
import 'package:gearlog/features/records/record_checks.dart';
import 'package:gearlog/features/records/service_record.dart';
import 'package:gearlog/features/scanner/receipt_draft.dart';

ServiceRecord r(
  DateTime d,
  double odo,
  double cost, {
  String workshop = '',
  String? invoice,
  List<RecordItem> items = const [],
}) => ServiceRecord(
  id: '${d.millisecondsSinceEpoch}$odo',
  type: 'service',
  date: d,
  odometerKm: odo,
  totalCost: cost,
  workshop: workshop,
  invoiceNo: invoice,
  items: items,
);

void main() {
  final now = DateTime(2026, 11, 21);

  test('TC3: lower odometer is flagged with a neutral message', () {
    final f = runAllChecks(
      r(DateTime(2026, 2, 1), 49000, 1),
      [r(DateTime(2026, 1, 1), 50000, 1)],
      now: now,
      kmPerDay90: 30,
    );
    expect(f.first.kind, 'odometer_regression');
    expect(f.first.message.toLowerCase().contains('fraud'), isFalse);
  });

  test('implausible jump is flagged', () {
    final f = runAllChecks(
      r(DateTime(2026, 1, 3), 60000, 1),
      [r(DateTime(2026, 1, 1), 50000, 1)],
      now: now,
      kmPerDay90: 30,
    );
    expect(f.any((x) => x.kind == 'implausible_jump'), isTrue);
  });

  test('TC12: duplicate invoice flagged, different total is not', () {
    final a = r(DateTime(2026, 1, 1), 1000, 5000, workshop: 'Auto Lanka');
    expect(
      runAllChecks(
        r(DateTime(2026, 1, 1), 1000, 5000, workshop: 'Auto Lanka'),
        [a],
        now: now,
        kmPerDay90: 30,
      ).any((x) => x.kind == 'duplicate'),
      isTrue,
    );
    expect(
      runAllChecks(
        r(DateTime(2026, 1, 1), 1000, 6000, workshop: 'Auto Lanka'),
        [a],
        now: now,
        kmPerDay90: 30,
      ).any((x) => x.kind == 'duplicate'),
      isFalse,
    );
  });

  test('cost outlier uses robust z > 3.5', () {
    const oil = [RecordItem(name: 'Oil', componentKey: 'engine_oil')];
    final past = [
      for (var i = 0; i < 6; i++)
        r(
          DateTime(2025, 1 + i, 1),
          1000.0 + i * 1000,
          [4000.0, 4200.0, 3900.0, 4100.0, 4050.0, 3950.0][i],
          items: oil,
        ),
    ];
    expect(
      robustZ(20000, [4000.0, 4200.0, 3900.0, 4100.0, 4050.0, 3950.0]),
      greaterThan(3.5),
    );
    final f = runAllChecks(
      r(DateTime(2026, 1, 1), 9000, 20000, items: oil),
      past,
      now: now,
      kmPerDay90: 30,
    );
    expect(f.any((x) => x.kind == 'cost_outlier'), isTrue);
  });

  test('future date flagged', () {
    expect(
      runAllChecks(
        r(DateTime(2030, 1, 1), 1, 1),
        const [],
        now: now,
        kmPerDay90: 0,
      ).any((x) => x.kind == 'future_date'),
      isTrue,
    );
  });

  test(
    'receipt draft validation: unknown component, odometer, totals, confidence',
    () {
      final d = validateDraft(
        {
          'date': '2026-03-01',
          'odometerKm': 1000,
          'totalCost': 9000,
          'currency': 'LKR',
          'items': [
            {'name': 'Oil', 'componentKey': 'weird', 'qty': 1, 'cost': 5000},
          ],
          'confidence': {'date': 0.95, 'odometerKm': 0.4, 'totalCost': 0.9},
        },
        now: now,
        lastKnownOdometerKm: 5000,
      );
      expect(d.items.first.componentKey, 'other');
      expect(d.warnings.any((w) => w.contains('Odometer')), isTrue);
      expect(d.warnings.any((w) => w.contains('Total differs')), isTrue);
      expect(d.lowConfidence, ['odometerKm']);
    },
  );
}
