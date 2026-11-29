import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../records/service_record.dart';
import '../vehicles/vehicle.dart';
import 'planner_logic.dart';

/// Runs the planner ON THE DEVICE and stores results in Firestore (replaces the Cloud Functions planner,
/// because Cloud Functions need the paid Blaze plan).
class PlannerService {
  PlannerService(this._db);
  final FirebaseFirestore _db;

  Future<void> seed(String uid, Vehicle v) async {
    final col = _db.collection('users/$uid/vehicles/${v.id}/schedules');
    if ((await col.limit(1).get()).docs.isNotEmpty) return;
    final batch = _db.batch();
    for (final c in catalogComponents) {
      batch.set(col.doc(c.key), {
        'componentKey': c.key,
        'label': componentLabels[c.key] ?? c.key,
        'intervalKm': c.km,
        'intervalMonths': c.months,
        'lastServiceDate': Timestamp.now(),
        'lastServiceOdometerKm': v.odometerKm,
        'status': 'ok',
        'wear': 0.0,
        'explanation': 'Estimate based on default intervals until you log a service.',
      });
    }
    await batch.commit();
  }

  /// Recomputes every schedule for one vehicle and raises alerts when a status worsens.
  Future<void> recompute(String uid, Vehicle v, {DateTime? now}) async {
    final t = now ?? DateTime.now();
    final vRef = _db.doc('users/$uid/vehicles/${v.id}');
    final recs = (await vRef.collection('records').orderBy('date', descending: true).limit(300).get())
        .docs
        .map((d) => ServiceRecord.fromMap(d.id, d.data()))
        .toList();
    final schedules = await vRef.collection('schedules').get();
    if (schedules.docs.isEmpty) return;

    final readings = [for (final r in recs) (date: r.date, km: r.odometerKm), if (v.odometerUpdatedAt != null) (date: v.odometerUpdatedAt!, km: v.odometerKm)];
    final kmPerDay = estimateKmPerDay(readings, t, fallbackKmPerMonth: v.avgKmPerMonth);
    final severity = severityFactor(v.conditions, conditionMultipliers);

    for (final s in schedules.docs) {
      final sc = s.data();
      var lastKm = (sc['lastServiceOdometerKm'] as num?)?.toDouble() ?? v.odometerKm;
      var lastDate = sc['lastServiceDate'] == null ? t : asDate(sc['lastServiceDate']);
      for (final r in recs) {
        // newest first: the first match is the latest service of this component
        if ((r.type == 'service' || r.type == 'repair') && r.items.any((i) => i.componentKey == s.id)) {
          if (!r.date.isBefore(lastDate)) {
            lastDate = r.date;
            lastKm = r.odometerKm;
          }
          break;
        }
      }
      final res = computeSchedule(
        intervalKm: (sc['intervalKm'] as num).toDouble(),
        intervalMonths: (sc['intervalMonths'] as num).toDouble(),
        lastKm: lastKm, lastDate: lastDate, nowKm: v.odometerKm, now: t, kmPerDay: kmPerDay, severity: severity,
      );
      await s.reference.set({
        'lastServiceOdometerKm': lastKm,
        'lastServiceDate': Timestamp.fromDate(lastDate),
        'nextDueDate': Timestamp.fromDate(res.nextDue),
        'nextDueKm': res.nextDueKm,
        'wear': res.wear,
        'status': res.status,
        'severeFactor': severity,
        'explanation': res.why,
      }, SetOptions(merge: true));

      if (res.status != 'ok' && sc['status'] != res.status) {
        await _db.doc('users/$uid/alerts/due_${v.id}_${s.id}_${res.status}').set({
          'kind': 'due', 'vehicleId': v.id, 'severity': res.status == 'overdue' ? 'high' : 'medium', 'status': 'open',
          'message': '${v.title}: ${sc['label'] ?? s.id} is ${res.status == 'soon' ? 'due soon' : 'overdue'}.',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    }
  }

  /// Document expiry alerts at 30, 14 and 3 days.
  Future<void> checkDocumentExpiries(String uid, Vehicle v, {DateTime? now}) async {
    final t = now ?? DateTime.now();
    final docs = await _db.collection('users/$uid/vehicles/${v.id}/documents').get();
    for (final d in docs.docs) {
      final x = d.data();
      if (x['expiryDate'] == null) continue;
      final days = asDate(x['expiryDate']).difference(t).inDays;
      final marks = ((x['remindDaysBefore'] as List?) ?? const [30, 14, 3]).cast<num>().map((e) => e.toInt()).toList()..sort();
      final hit = marks.where((m) => days <= m).firstOrNull;
      if (hit == null || days < -30) continue;
      final ref = _db.doc('users/$uid/alerts/expiry_${d.id}_$hit');
      if ((await ref.get()).exists) continue;
      await ref.set({
        'kind': 'expiry', 'vehicleId': v.id, 'severity': days <= 3 ? 'high' : 'medium', 'status': 'open',
        'message': days < 0 ? '${x['type']} expired ${-days} days ago.' : '${x['type']} expires in $days days.',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }
}

final plannerServiceProvider = Provider<PlannerService>((ref) => PlannerService(ref.watch(firestoreProvider)));

/// Catch-up run once per app session and vehicle, because time passes even if nothing was edited.
final plannerSyncProvider = FutureProvider.autoDispose<void>((ref) async {
  final uid = ref.watch(uidProvider);
  final id = ref.watch(currentVehicleProvider.select((v) => v?.id));
  final v = ref.read(currentVehicleProvider);
  if (uid == null || id == null || v == null) return;
  final svc = ref.read(plannerServiceProvider);
  await svc.seed(uid, v);
  await svc.recompute(uid, v);
  await svc.checkDocumentExpiries(uid, v);
});
