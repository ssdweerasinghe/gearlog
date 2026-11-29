import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/files_repository.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import 'receipt_draft.dart';
import 'scanner_repository.dart';

enum _Stage { idle, working, failed }

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});
  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  _Stage _stage = _Stage.idle;
  String _status = '';
  String _fallbackText = '';
  String? _failedPath;
  int _token = 0; // lets the user cancel an in-flight scan

  Future<void> _start(String path) async {
    final vehicle = ref.read(currentVehicleProvider);
    if (vehicle == null) return;
    final my = ++_token;
    final repo = ref.read(scannerRepoProvider);
    setState(() {
      _stage = _Stage.working;
      _status = 'Preparing your photo';
      _failedPath = path;
      _fallbackText = '';
    });
    try {
      try {
        _fallbackText = await repo.localPreview(path); // fast, on-device
      } catch (_) {}
      if (my != _token) return;
      final bytes = await ref.read(filesRepoProvider).prepare(await File(path).readAsBytes());
      if (my != _token) return;
      setState(() => _status = 'AI is reading your receipt');
      final draft = await repo.extract(bytes, vehicle.odometerKm);
      if (my != _token || !mounted) return;
      setState(() => _stage = _Stage.idle);
      context.push('/scan/confirm', extra: ScanResult(draft: draft, bytes: bytes));
    } catch (e) {
      if (my != _token || !mounted) return;
      setState(() => _stage = _Stage.failed); // calm failure: manual path + retry, nothing lost
    }
  }

  Future<void> _pick(ImageSource s) async {
    final f = await ImagePicker().pickImage(source: s, maxWidth: 3000, imageQuality: 92);
    if (f != null) await _start(f.path);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final vehicle = ref.watch(currentVehicleProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Scan receipt')),
      body: vehicle == null
          ? EmptyState(icon: Icons.directions_car_rounded, title: 'Add a vehicle first', actionLabel: 'Add vehicle', onAction: () => context.push('/vehicles/add'))
          : Padding(
              padding: const EdgeInsets.all(20),
              child: switch (_stage) {
                _Stage.working => Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 20),
                      Text(_status, style: t.textTheme.titleMedium),
                      const SizedBox(height: 16),
                      TextButton(onPressed: () => setState(() {
                            _token++;
                            _stage = _Stage.idle;
                          }), child: const Text('Cancel')),
                    ]),
                  ),
                _Stage.failed => ListView(children: [
                    const EmptyState(icon: Icons.document_scanner_outlined, title: "Couldn't read that automatically", message: 'You can enter the details yourself or try again with a clearer photo.'),
                    if (_fallbackText.trim().isNotEmpty)
                      AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Text found on the photo', style: t.textTheme.titleSmall),
                        const SizedBox(height: 8),
                        SelectableText(_fallbackText),
                      ])),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: () => context.push('/record/new'), child: const Text('Enter manually')),
                    const SizedBox(height: 8),
                    OutlinedButton(onPressed: () => _failedPath == null ? null : _start(_failedPath!), child: const Text('Try again')),
                    TextButton(onPressed: () => setState(() => _stage = _Stage.idle), child: const Text('Back')),
                  ]),
                _Stage.idle => ListView(children: [
                    Icon(Icons.document_scanner_rounded, size: 72, color: t.colorScheme.primary),
                    const SizedBox(height: 12),
                    Text('Capture, don\'t type', textAlign: TextAlign.center, style: t.textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text('Photograph a receipt, invoice or service sheet. GearLog pre-fills the record and you confirm it.', textAlign: TextAlign.center, style: t.textTheme.bodyMedium),
                    const SizedBox(height: 24),
                    FilledButton.icon(onPressed: () => _pick(ImageSource.camera), icon: const Icon(Icons.photo_camera_rounded), label: const Text('Take a photo')),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(onPressed: () => _pick(ImageSource.gallery), icon: const Icon(Icons.photo_library_rounded), label: const Text('Choose from gallery')),
                    const SizedBox(height: 20),
                    const AiNotice('Tips: flat surface, good light, whole receipt in frame, odometer reading visible if printed.'),
                    const SizedBox(height: 8),
                    const AiNotice('The photo is sent to Google Gemini to read it. It is stored only if you confirm the record. Always check the values before saving.'),
                  ]),
              },
            ),
    );
  }
}
