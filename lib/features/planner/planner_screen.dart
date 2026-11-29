import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/notifications.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../records/records_repository.dart';
import '../records/service_record.dart';
import 'schedule.dart';

final schedulesProvider = StreamProvider.family<List<ScheduleItem>, String>((ref, vid) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(firestoreProvider).collection('users/$uid/vehicles/$vid/schedules').snapshots().map(
        (s) => (s.docs.map((d) => ScheduleItem.fromMap(d.id, d.data())).toList()
          ..sort((a, b) {
            final r = a.statusRank.compareTo(b.statusRank);
            return r != 0 ? r : b.wear.compareTo(a.wear);
          })),
      );
});

class PlannerScreen extends ConsumerWidget {
  const PlannerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(currentVehicleProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Maintenance planner')),
      body: v == null
          ? const EmptyState(icon: Icons.directions_car_rounded, title: 'Add a vehicle first')
          : ref.watch(schedulesProvider(v.id)).when(
                loading: () => const SkeletonList(),
                error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(schedulesProvider(v.id))),
                data: (items) {
                  // Offline fallback reminders (Report 8.6).
                  ref.read(notificationsProvider).scheduleDueReminders(v.title, items);
                  if (items.isEmpty) return const EmptyState(icon: Icons.build_circle_outlined, title: 'Planner is getting ready', message: 'Schedules are created from default intervals when a vehicle is added. Pull back later if you were offline.');
                  return ListView(padding: const EdgeInsets.all(16), children: [
                    const AiNotice('All dates are estimates from distance, elapsed time and your driving conditions. Follow your manual and a qualified mechanic.'),
                    const SizedBox(height: 8),
                    for (final s in items) _ScheduleTile(item: s),
                  ]);
                },
              ),
    );
  }
}

class _ScheduleTile extends ConsumerWidget {
  const _ScheduleTile({required this.item});
  final ScheduleItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final style = StatusStyle.of(item.status, t.brightness);
    final unit = ref.watch(distanceUnitProvider);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(item.label, style: t.textTheme.titleMedium)), StatusChip(item.status)]),
        const SizedBox(height: 10),
        Semantics(
          label: 'Wear ${(item.wear * 100).round()} percent',
          child: LinearProgressIndicator(value: item.wear.clamp(0, 1).toDouble(), minHeight: 8, borderRadius: BorderRadius.circular(8), color: style.color),
        ),
        const SizedBox(height: 8),
        if (item.nextDueDate != null) Text('Next: ${fmtDate(item.nextDueDate!)}${item.nextDueKm != null ? ' or ${fmtKm(item.nextDueKm!, unit)}' : ''}  (${estimateLabel2()})'),
        if (item.explanation.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(item.explanation, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant))),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (item.status != 'ok') TextButton(onPressed: () => ref.read(notificationsProvider).snooze(item), child: const Text('Snooze 7 days')),
          FilledButton.tonal(onPressed: () => _markDone(context, ref), child: const Text('Mark as done')),
        ]),
      ]),
    );
  }

  String estimateLabel2() => 'estimate';

  Future<void> _markDone(BuildContext context, WidgetRef ref) async {
    final v = ref.read(currentVehicleProvider)!;
    final uid = ref.read(uidProvider)!;
    final odo = TextEditingController(text: v.odometerKm.round().toString());
    final cost = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${item.label} done'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: odo, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Odometer (km)')),
          TextField(controller: cost, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cost (optional)')),
        ]),
        actions: [TextButton(onPressed: () => c.pop(false), child: const Text('Cancel')), FilledButton(onPressed: () => c.pop(true), child: const Text('Save'))],
      ),
    );
    if (ok != true) return;
    final km = double.tryParse(odo.text);
    if (km == null || km < 0) return;
    final c = double.tryParse(cost.text) ?? 0;
    await ref.read(recordsRepoProvider).add(
          uid,
          v,
          ServiceRecord(type: 'service', date: DateTime.now(), odometerKm: km, totalCost: c, currency: ref.read(currencyProvider), items: [RecordItem(name: item.label, componentKey: item.key, cost: c)]),
        );
    if (context.mounted) showSnack(context, '${item.label} logged. Planner will recalculate.');
  }
}

// Kept for tests/widgets that want to build a Timestamp-free schedule map.
Map<String, dynamic> scheduleToMap(ScheduleItem s) => {
      'label': s.label,
      'status': s.status,
      'wear': s.wear,
      if (s.nextDueDate != null) 'nextDueDate': Timestamp.fromDate(s.nextDueDate!),
    };
