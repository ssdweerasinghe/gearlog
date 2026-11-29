import 'dart:math' as math;

/// Dual-metric, explainable maintenance engine (Report 9.3).
/// Mirrors functions/src/lib/planner.ts; both are covered by the same worked-example test.
const daysPerMonth = 30.4375;

class ScheduleResult {
  const ScheduleResult({
    required this.nextDue,
    required this.nextDueKm,
    required this.wear,
    required this.status,
    required this.drivenBy,
    required this.why,
  });
  final DateTime nextDue;
  final double nextDueKm;
  final double wear;
  final String status; // ok | soon | overdue
  final String drivenBy; // distance | time
  final String why;
}

/// Step 1: f_sev = max(0.5, product of multipliers).
double severityFactor(Iterable<String> conditions, Map<String, double> multipliers) {
  final p = conditions.fold<double>(1, (a, c) => a * (multipliers[c] ?? 1));
  return math.max(0.5, p);
}

/// Step 2: km/day from the last 90 days of odometer readings, else the owner's monthly average.
double estimateKmPerDay(List<({DateTime date, double km})> readings, DateTime now, {double fallbackKmPerMonth = 1000}) {
  final start = now.subtract(const Duration(days: 90));
  final w = readings.where((r) => !r.date.isBefore(start) && !r.date.isAfter(now)).toList()..sort((a, b) => a.date.compareTo(b.date));
  if (w.length >= 2) {
    final days = w.last.date.difference(w.first.date).inMinutes / 1440;
    final km = w.last.km - w.first.km;
    if (days >= 7 && km > 0) return km / days;
  }
  return fallbackKmPerMonth / daysPerMonth;
}

/// Steps 3 and 4.
ScheduleResult computeSchedule({
  required double intervalKm,
  required double intervalMonths,
  required double lastKm,
  required DateTime lastDate,
  required double nowKm,
  required DateTime now,
  required double kmPerDay,
  required double severity,
  double soonThreshold = 0.85,
}) {
  final iKm = intervalKm * severity;
  final iMo = intervalMonths * severity;
  final dueKm = lastKm + iKm;
  final daysByKm = kmPerDay > 0 ? ((dueKm - nowKm) / kmPerDay).ceil() : 36500;
  final byKm = now.add(Duration(days: daysByKm));
  final byTime = lastDate.add(Duration(days: (iMo * daysPerMonth).round()));
  final distanceWins = byKm.isBefore(byTime);
  final next = distanceWins ? byKm : byTime;
  final wear = math.max((nowKm - lastKm) / iKm, now.difference(lastDate).inMinutes / 1440 / (iMo * daysPerMonth));
  final status = wear >= 1 ? 'overdue' : (wear >= soonThreshold ? 'soon' : 'ok');
  final driver = distanceWins ? 'distance' : 'time';
  final daysLeft = (next.difference(now).inMinutes / 1440).round();
  final when = daysLeft < 0 ? 'overdue by about ${-daysLeft} days' : 'due in about $daysLeft days';
  final shortened = ((1 - severity) * 100).round();
  final why = 'Estimate: $when, driven by $driver${shortened > 0 ? ', shortened $shortened% for your driving conditions' : ''}.';
  return ScheduleResult(nextDue: next, nextDueKm: dueKm, wear: wear, status: status, drivenBy: driver, why: why);
}
