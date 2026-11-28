import 'dart:math' as math;
import 'models.dart';

ScheduleResult computeSchedule({
  required String label,
  required double intervalKm,
  required double intervalMonths,
  required double lastKm,
  required DateTime lastDate,
  required double nowKm,
  required DateTime now,
  required double kmPerDay,
  required double severity,
}) {
  final adjustedKm = intervalKm * severity;
  final adjustedMonths = intervalMonths * severity;
  final dueKm = lastKm + adjustedKm;
  final daysByKm =
      kmPerDay > 0 ? ((dueKm - nowKm) / kmPerDay).ceil() : 36500;
  final byKm = now.add(Duration(days: daysByKm));
  final byTime =
      lastDate.add(Duration(days: (adjustedMonths * 30.4375).round()));
  final next = byKm.isBefore(byTime) ? byKm : byTime;
  final wear = math.max(
    (nowKm - lastKm) / adjustedKm,
    now.difference(lastDate).inDays / (adjustedMonths * 30.4375),
  );
  final status =
      wear >= 1 ? 'overdue' : wear >= 0.85 ? 'soon' : 'ok';
  final driver = byKm.isBefore(byTime) ? 'distance' : 'time';

  return ScheduleResult(
    label: label,
    status: status,
    nextDue: next,
    nextDueKm: dueKm.round(),
    wear: wear,
    explanation:
        'Due by $driver; intervals scaled by ${(severity * 100).round()}% '
        'for your driving conditions.',
  );
}
