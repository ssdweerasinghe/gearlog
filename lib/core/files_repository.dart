import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import 'providers.dart';

/// Shrinks a photo until it fits comfortably inside one Firestore document (1 MiB limit).
Uint8List compressForStorage(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return bytes;
  Uint8List out = bytes;
  for (final (edge, quality) in [(1600, 75), (1400, 65), (1200, 60), (1000, 55), (800, 50)]) {
    final longEdge = math.max(decoded.width, decoded.height);
    final r = longEdge > edge ? (decoded.width >= decoded.height ? img.copyResize(decoded, width: edge) : img.copyResize(decoded, height: edge)) : decoded;
    out = Uint8List.fromList(img.encodeJpg(r, quality: quality));
    if (out.length < 750000) break;
  }
  return out;
}

/// Free-plan replacement for Cloud Storage (which now requires Blaze):
/// compressed images are stored as Firestore blobs under the vehicle.
class FilesRepository {
  FilesRepository(this._db);
  final FirebaseFirestore _db;

  Future<Uint8List> prepare(Uint8List raw) => compute(compressForStorage, raw);

  Future<String> put(String uid, String vid, Uint8List bytes) async {
    if (bytes.length > 900000) throw StateError('Image too large');
    final ref = await _db.collection('users/$uid/vehicles/$vid/files').add({
      'bytes': Blob(bytes), 'mime': 'image/jpeg', 'size': bytes.length, 'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<Uint8List?> get(String uid, String vid, String id) async {
    final d = await _db.doc('users/$uid/vehicles/$vid/files/$id').get();
    final b = d.data()?['bytes'];
    return b is Blob ? b.bytes : null;
  }
}

final filesRepoProvider = Provider<FilesRepository>((ref) => FilesRepository(ref.watch(firestoreProvider)));
