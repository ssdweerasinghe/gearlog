import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/vehicles/vehicle.dart';
import '../features/vehicles/vehicles_repository.dart';

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) => FirebaseAuth.instance);
final firestoreProvider = Provider<FirebaseFirestore>((ref) => FirebaseFirestore.instance);

final authStateProvider = StreamProvider<User?>((ref) => ref.watch(firebaseAuthProvider).authStateChanges());
final uidProvider = Provider<String?>((ref) => ref.watch(authStateProvider).valueOrNull?.uid);

/// User preferences document (units, currency, theme). Created on first sign-in.
final userDocProvider = StreamProvider<Map<String, dynamic>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(firestoreProvider).doc('users/$uid').snapshots().map((s) => s.data() ?? <String, dynamic>{});
});

final currencyProvider = Provider<String>((ref) => ref.watch(userDocProvider).valueOrNull?['currency'] as String? ?? 'LKR');
final distanceUnitProvider = Provider<String>((ref) => ref.watch(userDocProvider).valueOrNull?['distanceUnit'] as String? ?? 'km');

final selectedVehicleIdProvider = StateProvider<String?>((ref) => null);

final vehiclesProvider = StreamProvider<List<Vehicle>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(vehiclesRepoProvider).watchVehicles(uid);
});

final currentVehicleProvider = Provider<Vehicle?>((ref) {
  final list = ref.watch(vehiclesProvider).valueOrNull ?? const <Vehicle>[];
  if (list.isEmpty) return null;
  final id = ref.watch(selectedVehicleIdProvider);
  return list.firstWhere((v) => v.id == id, orElse: () => list.first);
});
