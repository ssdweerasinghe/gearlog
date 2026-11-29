import '../../core/constants.dart';
import '../records/service_record.dart';

/// Spend per calendar month, oldest first, for the last [months] months.
List<({DateTime month, double total})> monthlySpend(List<ServiceRecord> recs, DateTime now, {int months = 12}) {
  final out = <({DateTime month, double total})>[];
  for (var i = months - 1; i >= 0; i--) {
    final m = DateTime(now.year, now.month - i);
    final total = recs.where((r) => r.date.year == m.year && r.date.month == m.month).fold<double>(0, (a, r) => a + r.totalCost);
    out.add((month: m, total: total));
  }
  return out;
}

Map<String, double> categoryBreakdown(List<ServiceRecord> recs) {
  final m = <String, double>{};
  for (final r in recs) {
    m[r.type] = (m[r.type] ?? 0) + r.totalCost;
  }
  return m;
}

double totalSpend(List<ServiceRecord> recs) => recs.fold(0, (a, r) => a + r.totalCost);

/// cost per km = total owner spend / (O_now - O_start). Null when distance is unknown.
double? costPerKm(List<ServiceRecord> recs, double odometerNow) {
  if (recs.isEmpty) return null;
  final start = recs.map((r) => r.odometerKm).reduce((a, b) => a < b ? a : b);
  final dist = odometerNow - start;
  return dist <= 0 ? null : totalSpend(recs) / dist;
}

double median(List<double> xs) {
  if (xs.isEmpty) return 0;
  final s = [...xs]..sort();
  final m = s.length ~/ 2;
  return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
}

/// C12 = sum of c^_k (components due within 12 months) + 12 * u (avg monthly unscheduled repairs).
/// c^_k is the owner's median past item cost for that component, else a labelled default.
({double total, double scheduled, double unscheduledPerMonth, Map<String, double> perComponent}) forecast12(
  List<ServiceRecord> recs,
  List<({String key, DateTime? due})> schedules,
  DateTime now,
) {
  final horizon = DateTime(now.year + 1, now.month, now.day);
  final per = <String, double>{};
  for (final s in schedules) {
    if (s.due == null || s.due!.isAfter(horizon)) continue;
    final past = [for (final r in recs) for (final i in r.items) if (i.componentKey == s.key && i.cost > 0) i.cost];
    per[s.key] = past.isNotEmpty ? median(past) : (defaultComponentCostLkr[s.key] ?? 0);
  }
  final repairs = recs.where((r) => r.type == 'repair').toList();
  var u = 0.0;
  if (repairs.isNotEmpty) {
    final first = repairs.map((r) => r.date).reduce((a, b) => a.isBefore(b) ? a : b);
    final months = ((now.difference(first).inDays) / 30.4375).clamp(1, 1200).toDouble();
    u = totalSpend(repairs) / months;
  }
  final scheduled = per.values.fold<double>(0, (a, b) => a + b);
  return (total: scheduled + 12 * u, scheduled: scheduled, unscheduledPerMonth: u, perComponent: per);
}
