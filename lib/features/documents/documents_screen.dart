import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants.dart';
import '../../core/files_repository.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';

class VaultDoc {
  const VaultDoc(this.id, this.type, this.number, this.expiry, this.fileId);
  final String id, type, number;
  final DateTime expiry;
  final String? fileId;
  int get daysLeft => expiry.difference(DateTime.now()).inDays;
}

final documentsProvider = StreamProvider.family<List<VaultDoc>, String>((ref, vid) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(firestoreProvider).collection('users/$uid/vehicles/$vid/documents').orderBy('expiryDate').snapshots().map(
        (s) => s.docs.map((d) => VaultDoc(d.id, d.data()['type'] ?? '', d.data()['number'] ?? '', asDate(d.data()['expiryDate']), d.data()['fileId'] as String?)).toList(),
      );
});

class DocumentsScreen extends ConsumerWidget {
  const DocumentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(currentVehicleProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Documents')),
      floatingActionButton: v == null ? null : FloatingActionButton.extended(onPressed: () => _add(context, ref), icon: const Icon(Icons.add_rounded), label: const Text('Add document')),
      body: v == null
          ? const EmptyState(icon: Icons.folder_rounded, title: 'Add a vehicle first')
          : ref.watch(documentsProvider(v.id)).when(
                loading: () => const SkeletonList(count: 3),
                error: (e, _) => ErrorView(e),
                data: (docs) => docs.isEmpty
                    ? const EmptyState(icon: Icons.folder_open_rounded, title: 'No documents yet', message: 'Store insurance, licence and revenue licence with expiry alerts at 30, 14 and 3 days.')
                    : ListView(padding: const EdgeInsets.all(16), children: [
                        for (final d in docs)
                          AppCard(
                            child: Row(children: [
                              const Icon(Icons.description_rounded, size: 32),
                              const SizedBox(width: 12),
                              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(d.type, style: Theme.of(context).textTheme.titleSmall), Text('${d.number.isEmpty ? '' : '${d.number} · '}Expires ${fmtDate(d.expiry)}')])),
                              StatusChip(d.daysLeft < 0 ? 'overdue' : (d.daysLeft <= 30 ? 'soon' : 'ok')),
                              IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline_rounded), onPressed: () => ref.read(firestoreProvider).doc('users/${ref.read(uidProvider)}/vehicles/${v.id}/documents/${d.id}').delete()),
                            ]),
                          ),
                      ]),
              ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final v = ref.read(currentVehicleProvider)!;
    final uid = ref.read(uidProvider)!;
    String type = documentTypes.first;
    final number = TextEditingController();
    DateTime expiry = DateTime.now().add(const Duration(days: 365));
    XFile? photo;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Add document'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(initialValue: type, items: [for (final d in documentTypes) DropdownMenuItem(value: d, child: Text(d))], onChanged: (x) => set(() => type = x ?? type)),
              TextField(controller: number, decoration: const InputDecoration(labelText: 'Number (optional)')),
              const SizedBox(height: 12),
              OutlinedButton.icon(onPressed: () async { final d = await showDatePicker(context: c, initialDate: expiry, firstDate: DateTime(2000), lastDate: DateTime(2100)); if (d != null) set(() => expiry = d); }, icon: const Icon(Icons.event_rounded), label: Text('Expires ${fmtDate(expiry)}')),
              OutlinedButton.icon(onPressed: () async { final p = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 2000, imageQuality: 85); if (p != null) set(() => photo = p); }, icon: const Icon(Icons.photo_camera_rounded), label: Text(photo == null ? 'Add photo' : 'Photo added')),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save'))],
        ),
      ),
    );
    if (ok != true) return;
    String? path;
    if (photo != null) {
      final files = ref.read(filesRepoProvider);
      path = await files.put(uid, v.id, await files.prepare(await photo!.readAsBytes()));
    }
    await ref.read(firestoreProvider).collection('users/$uid/vehicles/${v.id}/documents').add({
      'type': type, 'number': number.text.trim(), 'expiryDate': Timestamp.fromDate(expiry), 'fileId': path, 'remindDaysBefore': [30, 14, 3], 'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
