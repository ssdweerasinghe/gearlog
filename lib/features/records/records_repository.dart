import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../planner/planner_logic.dart';
import '../planner/planner_service.dart';
import '../vehicles/vehicle.dart';
import 'record_checks.dart';
import 'service_record.dart';

class RecordsRepository {
  RecordsRepository(this._db, this._planner);
  final FirebaseFirestore _db;
  final PlannerService _planner;

  CollectionReference<Map<String, dynamic>> _col(String uid, String vid) => _db.collection('users/$uid/vehicles/$vid/records');

  Stream<List<ServiceRecord>> watchTimeline(String uid, String vid) => _col(uid, vid)
      .orderBy('date', descending: true)
      .snapshots()
      .map((s) => s.docs.map((d) => ServiceRecord.fromMap(d.id, d.data())).toList());

  /// Saves a record, advances the odometer when newer, runs the advisory checks, recomputes the planner.
  Future<void> add(String uid, Vehicle vehicle, ServiceRecord r) async {
    final ref = await _col(uid, vehicle.id).add({...r.toMap(), 'createdBy': uid, 'createdAt': FieldValue.serverTimestamp(), 'flags': <dynamic>[]});
    var v = vehicle;
    if (r.odometerKm > vehicle.odometerKm) {
      await _db.doc('users/$uid/vehicles/${vehicle.id}').update({'odometerKm': r.odometerKm, 'odometerUpdatedAt': FieldValue.serverTimestamp()});
      v = vehicle.withOdometer(r.odometerKm);
    }
    await _afterWrite(uid, v, ref.id);
  }

  Future<void> update(String uid, String vid, ServiceRecord old, ServiceRecord r, Vehicle vehicle) async {
    await _col(uid, vid).doc(old.id).update({
      ...r.toMap(),
      'editedAt': FieldValue.serverTimestamp(),
      'history': FieldValue.arrayUnion([{'odometerKm': old.odometerKm, 'totalCost': old.totalCost, 'date': Timestamp.fromDate(old.date)}]),
    });
    await _afterWrite(uid, vehicle, old.id);
  }

  Future<void> delete(String uid, Vehicle vehicle, String id) async {
    await _col(uid, vehicle.id).doc(id).delete();
    try {
      await _planner.recompute(uid, vehicle);
    } catch (_) {}
  }

  Future<void> _afterWrite(String uid, Vehicle v, String recordId) async {
    try {
      final all = await _col(uid, v.id).get();
      final recs = all.docs.map((d) => ServiceRecord.fromMap(d.id, d.data())).toList();
      final self = recs.firstWhere((r) => r.id == recordId);
      final ack = ((all.docs.firstWhere((d) => d.id == recordId).data()['acknowledgedFlags'] as List?) ?? const []).cast<String>();
      final others = recs.where((r) => r.id != recordId).toList();
      final now = DateTime.now();
      final kmd = estimateKmPerDay([for (final o in others) (date: o.date, km: o.odometerKm)], now, fallbackKmPerMonth: v.avgKmPerMonth);
      final flags = runAllChecks(self, others, now: now, kmPerDay90: kmd).where((f) => !ack.contains(f.kind)).toList();
      await _col(uid, v.id).doc(recordId).update({'flags': flags.map((f) => f.toMap()).toList()});
      for (final f in flags) {
        await _db.doc('users/$uid/alerts/anomaly_${recordId}_${f.kind}').set({
          'kind': 'anomaly', 'vehicleId': v.id, 'message': f.message, 'severity': 'low', 'status': 'open', 'createdAt': FieldValue.serverTimestamp(),
        });
      }
      await _planner.recompute(uid, v);
    } catch (_) {/* checks are advisory; the record is already saved */}
  }

  /// "This is correct": the choice is remembered so the flag is not raised again.
  Future<void> acknowledgeFlags(String uid, String vid, ServiceRecord r) => _col(uid, vid).doc(r.id).update({
        'acknowledgedFlags': FieldValue.arrayUnion(r.flags.map((f) => f['kind']).toList()),
        'flags': <dynamic>[],
      });
}

final recordsRepoProvider = Provider<RecordsRepository>((ref) => RecordsRepository(ref.watch(firestoreProvider), ref.watch(plannerServiceProvider)));

final timelineProvider = StreamProvider.family<List<ServiceRecord>, String>((ref, vid) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(recordsRepoProvider).watchTimeline(uid, vid);
});
