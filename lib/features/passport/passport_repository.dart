import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/providers.dart';
import '../records/service_record.dart';
import '../vehicles/vehicle.dart';

class PassportInfo {
  const PassportInfo({required this.hash, required this.vehicleId, required this.fields, required this.expiresAt, required this.revoked});
  final String hash, vehicleId;
  final List<String> fields;
  final DateTime expiresAt;
  final bool revoked;
  bool get active => !revoked && expiresAt.isAfter(DateTime.now());
}

String sha256Hex(String s) => sha256.convert(utf8.encode(s)).toString();

/// Free-plan passport: a SNAPSHOT of the chosen fields is written to Firestore under the hash of a random token.
/// A static page on Firebase Hosting reads that one document (rules allow a single `get` while it is valid and not revoked).
/// The token itself is never stored; only its hash is. Create a new passport to share newer records.
class PassportRepository {
  PassportRepository(this._db);
  final FirebaseFirestore _db;

  static const provenance = {'manual': 'Owner entered', 'ai_scan': 'Scanned and confirmed', 'technician': 'Garage entered'};

  Future<({String link, String hash})> create({
    required String uid, required Vehicle v, required List<ServiceRecord> records,
    required List<String> fields, required int days, String? ownerName,
  }) async {
    final rnd = Random.secure();
    final token = base64Url.encode(List<int>.generate(32, (_) => rnd.nextInt(256))).replaceAll('=', '');
    final hash = sha256Hex(token);
    final rows = <Map<String, dynamic>>[];
    for (final r in records.where((r) => r.verifiedByOwner && r.type != 'fuel')) { // flags are never shared
      rows.add({
        'type': r.type,
        'provenance': provenance[r.source] ?? 'Owner entered',
        if (fields.contains('serviceDates')) 'date': fmtDate(r.date),
        if (fields.contains('odometer')) 'odometerKm': r.odometerKm.round(),
        if (fields.contains('workshop') && r.workshop.isNotEmpty) 'workshop': r.workshop,
        if (fields.contains('parts') && r.items.isNotEmpty) 'parts': r.items.map((i) => i.name).join(', '),
        if (fields.contains('costs')) 'cost': fmtMoney(r.totalCost, r.currency),
      });
    }
    await _db.doc('passports/$hash').set({
      'ownerUid': uid, 'vehicleId': v.id, 'visibleFields': fields,
      'vehicle': v.subtitle,
      if (fields.contains('regNo')) 'regNo': v.regNo,
      if (fields.contains('ownerName') && ownerName != null) 'ownerName': ownerName,
      'rows': rows.take(150).toList(),
      'expiresAt': Timestamp.fromDate(DateTime.now().add(Duration(days: days))),
      'revoked': false, 'createdAt': FieldValue.serverTimestamp(),
    });
    final project = Firebase.app().options.projectId;
    return (link: 'https://$project.web.app/p/$token', hash: hash);
  }

  Future<List<PassportInfo>> list(String uid) async {
    final s = await _db.collection('passports').where('ownerUid', isEqualTo: uid).orderBy('createdAt', descending: true).limit(50).get();
    return s.docs.map((d) {
      final m = d.data();
      return PassportInfo(hash: d.id, vehicleId: m['vehicleId'] ?? '', fields: ((m['visibleFields'] as List?) ?? const []).cast<String>(), expiresAt: asDate(m['expiresAt']), revoked: m['revoked'] == true);
    }).toList();
  }

  /// Effective on the viewer's next page load.
  Future<void> revoke(String hash) => _db.doc('passports/$hash').update({'revoked': true});
}

final passportRepoProvider = Provider<PassportRepository>((ref) => PassportRepository(ref.watch(firestoreProvider)));
final passportsProvider = FutureProvider.autoDispose<List<PassportInfo>>((ref) {
  final uid = ref.watch(uidProvider);
  return uid == null ? Future.value(const <PassportInfo>[]) : ref.watch(passportRepoProvider).list(uid);
});
