import 'dart:math' as math;

import '../../core/format.dart';
import 'service_record.dart';

/// Record intelligence (Report 8.9 / 9.4), now run on the device.
/// Flags are advisory: they never block saving, never accuse, and never appear on the passport.
class Flag {
  const Flag(this.kind, this.message);
  final String kind;
  final String message;
  Map<String, dynamic> toMap() => {'kind': kind, 'message': message};
}

double median(List<double> xs) {
  if (xs.isEmpty) return double.nan;
  final s = [...xs]..sort();
  final m = s.length ~/ 2;
  return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
}

/// Robust z = 0.6745 (x - median) / MAD.
double robustZ(double x, List<double> history) {
  final med = median(history);
  final mad = median(history.map((v) => (v - med).abs()).toList());
  if (mad.isNaN || mad == 0) return 0;
  return 0.6745 * (x - med) / mad;
}

List<Flag> runAllChecks(ServiceRecord rec, List<ServiceRecord> others, {required DateTime now, required double kmPerDay90}) {
  final flags = <Flag>[];
  final earlier = others.where((o) => o.date.isBefore(rec.date)).toList()..sort((a, b) => b.date.compareTo(a.date));
  final later = others.where((o) => o.date.isAfter(rec.date)).toList()..sort((a, b) => a.date.compareTo(b.date));

  final lower = earlier.where((o) => rec.odometerKm < o.odometerKm).firstOrNull;
  final higher = later.where((o) => rec.odometerKm > o.odometerKm).firstOrNull;
  if (lower != null) {
    flags.add(Flag('odometer_regression', 'Odometer is lower than your record from ${fmtDate(lower.date)}. Please check.'));
  } else if (higher != null) {
    flags.add(Flag('odometer_regression', 'Odometer is higher than your later record from ${fmtDate(higher.date)}. Please check.'));
  }

  if (earlier.isNotEmpty) {
    final prev = earlier.first;
    final days = math.max(1, rec.date.difference(prev.date).inHours / 24);
    final perDay = (rec.odometerKm - prev.odometerKm) / days;
    if (perDay > 1000 || (kmPerDay90 > 0 && perDay > 3 * kmPerDay90)) {
      flags.add(const Flag('implausible_jump', 'Large distance since the last record. Please confirm.'));
    }
  }

  final sameDay = (DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
  final dup = others.any((o) =>
      (o.invoiceNo != null && rec.invoiceNo != null && o.invoiceNo == rec.invoiceNo) ||
      (sameDay(o.date, rec.date) && o.workshop.toLowerCase() == rec.workshop.toLowerCase() && o.totalCost == rec.totalCost));
  if (dup) flags.add(const Flag('duplicate', 'This looks like an existing record. Keep both?'));

  final keys = rec.items.map((i) => i.componentKey).toSet();
  final past = [for (final o in others) if (o.items.any((i) => keys.contains(i.componentKey))) o.totalCost];
  if (past.length >= 4 && robustZ(rec.totalCost, past) > 3.5) {
    flags.add(const Flag('cost_outlier', 'This cost is much higher than usual. Please check.'));
  }

  if (rec.date.isAfter(now)) flags.add(const Flag('future_date', 'Date is in the future.'));
  return flags;
}
