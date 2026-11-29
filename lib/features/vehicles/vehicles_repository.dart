import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../planner/planner_service.dart';
import 'vehicle.dart';

class OdometerException implements Exception {
  OdometerException(this.message);
  final String message;
  @override
  String toString() => message;
}

class VehiclesRepository {
  VehiclesRepository(this._db, this._planner);
  final FirebaseFirestore _db;
  final PlannerService _planner;

  CollectionReference<Map<String, dynamic>> _col(String uid) => _db.collection('users/$uid/vehicles');

  Stream<List<Vehicle>> watchVehicles(String uid) => _col(uid).orderBy('createdAt').snapshots().map(
        (s) => s.docs.map((d) => Vehicle.fromMap(d.id, d.data())).where((v) => !v.archived).toList(),
      );

  Future<String> addVehicle(String uid, Vehicle v) async {
    final ref = _col(uid).doc();
    await ref.set({
      'nickname': v.nickname, 'regNo': v.regNo, 'make': v.make, 'model': v.model, 'year': v.year, 'fuelType': v.fuelType,
      'odometerKm': v.odometerKm, 'odometerUpdatedAt': FieldValue.serverTimestamp(), 'usageProfile': v.usageMap(),
      'archived': false, 'createdAt': FieldValue.serverTimestamp(),
    });
    final saved = Vehicle(id: ref.id, nickname: v.nickname, regNo: v.regNo, make: v.make, model: v.model, year: v.year, fuelType: v.fuelType, odometerKm: v.odometerKm, avgKmPerMonth: v.avgKmPerMonth, conditions: v.conditions);
    try {
      await _planner.seed(uid, saved);
      await _planner.recompute(uid, saved);
    } catch (_) {}
    return ref.id;
  }

  Future<void> updateVehicle(String uid, Vehicle v) async {
    await _col(uid).doc(v.id).update({
      'nickname': v.nickname, 'regNo': v.regNo, 'make': v.make, 'model': v.model, 'year': v.year, 'fuelType': v.fuelType, 'usageProfile': v.usageMap(),
    });
    try {
      await _planner.recompute(uid, v.withOdometer(v.odometerKm));
    } catch (_) {}
  }

  /// Rejects a value lower than the last known odometer (TC3); Security Rules enforce it again server-side.
  Future<void> updateOdometer(String uid, Vehicle v, double km) async {
    if (km < v.odometerKm) {
      throw OdometerException('Odometer cannot be lower than the last reading (${v.odometerKm.round()} km).');
    }
    await _col(uid).doc(v.id).update({'odometerKm': km, 'odometerUpdatedAt': FieldValue.serverTimestamp()});
    try {
      await _planner.recompute(uid, v.withOdometer(km));
    } catch (_) {}
  }

  Future<void> archiveVehicle(String uid, String id) => _col(uid).doc(id).update({'archived': true});
}

final vehiclesRepoProvider = Provider<VehiclesRepository>(
  (ref) => VehiclesRepository(ref.watch(firestoreProvider), ref.watch(plannerServiceProvider)),
);
