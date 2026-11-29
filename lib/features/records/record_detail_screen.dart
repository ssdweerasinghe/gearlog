import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/files_repository.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import 'records_repository.dart';

class RecordDetailScreen extends ConsumerWidget {
  const RecordDetailScreen({super.key, required this.recordId});
  final String recordId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(currentVehicleProvider);
    final uid = ref.watch(uidProvider);
    if (v == null || uid == null) return const Scaffold(body: SizedBox());
    final record = ref
        .watch(timelineProvider(v.id))
        .valueOrNull
        ?.where((r) => r.id == recordId)
        .firstOrNull;
    if (record == null)
      return Scaffold(appBar: AppBar(), body: const SkeletonList(count: 3));
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(record.type[0].toUpperCase() + record.type.substring(1)),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_rounded),
            onPressed: () =>
                context.push('/record/$recordId/edit', extra: record),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Delete record?'),
                  content: const Text('This cannot be undone.'),
                  actions: [
                    TextButton(
                      onPressed: () => c.pop(false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => c.pop(true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (ok == true) {
                await ref.read(recordsRepoProvider).delete(uid, v, record.id);
                if (context.mounted) context.pop();
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (record.isFlagged)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.flag_rounded, color: Color(0xFFB26A00)),
                      const SizedBox(width: 8),
                      Text('Please review', style: t.textTheme.titleSmall),
                    ],
                  ),
                  for (final f in record.flags)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(f['message'] as String? ?? ''),
                    ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton(
                      onPressed: () => ref
                          .read(recordsRepoProvider)
                          .acknowledgeFlags(uid, v.id, record),
                      child: const Text('This is correct'),
                    ),
                  ),
                ],
              ),
            ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        fmtDate(record.date),
                        style: t.textTheme.titleMedium,
                      ),
                    ),
                    Chip(label: Text(record.provenanceLabel)),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Odometer: ${fmtKm(record.odometerKm)}'),
                Text('Total: ${fmtMoney(record.totalCost, record.currency)}'),
                if (record.workshop.isNotEmpty)
                  Text('Workshop: ${record.workshop}'),
                if (record.invoiceNo != null)
                  Text('Invoice: ${record.invoiceNo}'),
                if (record.notes.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(record.notes),
                ],
              ],
            ),
          ),
          if (record.items.isNotEmpty)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Items & parts', style: t.textTheme.titleSmall),
                  for (final i in record.items)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(i.name),
                      subtitle: Text(
                        componentLabels[i.componentKey] ?? 'Other',
                      ),
                      trailing: Text(fmtMoney(i.cost, record.currency)),
                    ),
                ],
              ),
            ),
          for (final path in record.attachments) _Attachment(path: path),
        ],
      ),
    );
  }
}

class _Attachment extends ConsumerWidget {
  const _Attachment({required this.path});
  final String path; // Firestore file id

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(uidProvider)!;
    final vid = ref.watch(currentVehicleProvider)!.id;
    return FutureBuilder(
      future: ref.read(filesRepoProvider).get(uid, vid, path),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done)
          return const SizedBox(
            height: 120,
            child: Center(child: CircularProgressIndicator()),
          );
        final bytes = snap.data;
        if (bytes == null) return const SizedBox.shrink();
        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.memory(bytes, fit: BoxFit.cover),
        );
      },
    );
  }
}
