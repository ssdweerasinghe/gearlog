import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

/// Export and deletion done on the device (free plan has no Cloud Functions).
class AccountRepository {
  AccountRepository(this._db, this._auth);
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  Future<void> _deleteCollection(CollectionReference<Map<String, dynamic>> col) async {
    while (true) {
      final s = await col.limit(300).get();
      if (s.docs.isEmpty) return;
      final b = _db.batch();
      for (final d in s.docs) {
        b.delete(d.reference);
      }
      await b.commit();
    }
  }

  dynamic _json(dynamic v) {
    if (v is Timestamp) return v.toDate().toIso8601String();
    if (v is Blob) return '(image omitted)';
    if (v is Map) return {for (final e in v.entries) '${e.key}': _json(e.value)};
    if (v is List) return v.map(_json).toList();
    return v;
  }

  Future<String> exportJson(String uid) async {
    final out = <String, dynamic>{'user': _json((await _db.doc('users/$uid').get()).data()), 'vehicles': <dynamic>[]};
    for (final v in (await _db.collection('users/$uid/vehicles').get()).docs) {
      final recs = await v.reference.collection('records').get();
      final docs = await v.reference.collection('documents').get();
      (out['vehicles'] as List).add({
        'id': v.id, ..._json(v.data()) as Map<String, dynamic>,
        'records': recs.docs.map((d) => _json(d.data())).toList(),
        'documents': docs.docs.map((d) => _json(d.data())).toList(),
      });
    }
    return const JsonEncoder.withIndent('  ').convert(out);
  }

  /// Removes vehicles and everything under them, alerts, passports, then the user document and the auth account (TC16).
  Future<void> deleteEverything(String uid) async {
    for (final v in (await _db.collection('users/$uid/vehicles').get()).docs) {
      for (final sub in ['records', 'schedules', 'documents', 'files']) {
        await _deleteCollection(v.reference.collection(sub));
      }
      for (final c in (await v.reference.collection('chats').get()).docs) {
        await _deleteCollection(c.reference.collection('messages'));
        await c.reference.delete();
      }
      await v.reference.delete();
    }
    for (final sub in ['alerts', 'technicianRequests', 'usage']) {
      await _deleteCollection(_db.collection('users/$uid/$sub'));
    }
    final passports = await _db.collection('passports').where('ownerUid', isEqualTo: uid).get();
    for (final p in passports.docs) {
      await p.reference.delete();
    }
    await _db.doc('users/$uid').delete();
    await _auth.currentUser?.delete(); // may require a recent sign-in
  }
}

final accountRepoProvider = Provider<AccountRepository>((ref) => AccountRepository(ref.watch(firestoreProvider), ref.watch(firebaseAuthProvider)));
