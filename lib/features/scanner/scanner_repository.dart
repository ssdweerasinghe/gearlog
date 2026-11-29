import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../core/ai_service.dart';
import '../../core/constants.dart';
import 'receipt_draft.dart';

class ScannerRepository {
  ScannerRepository(this._ai);
  final AiService _ai;

  /// Quick, private, offline text preview (ML Kit). Used as a fallback if the AI call fails.
  Future<String> localPreview(String path) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      return (await recognizer.processImage(InputImage.fromFilePath(path))).text;
    } finally {
      await recognizer.close();
    }
  }

  Future<ReceiptDraft> extract(Uint8List jpeg, double lastKnownOdometerKm) async {
    final raw = await _ai.extractReceipt(jpeg, componentLabels.keys.join(', '));
    return validateDraft(raw, now: DateTime.now(), lastKnownOdometerKm: lastKnownOdometerKm);
  }
}

final scannerRepoProvider = Provider<ScannerRepository>((ref) => ScannerRepository(ref.watch(aiServiceProvider)));
