import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../planner/planner_screen.dart';
import '../vehicles/vehicles_repository.dart';

class AlertItem {
  const AlertItem(this.id, this.kind, this.message, this.severity);
  final String id, kind, message, severity;
}

final alertsProvider = StreamProvider<List<AlertItem>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(firestoreProvider).collection('users/$uid/alerts').where('status', isEqualTo: 'open').orderBy('createdAt', descending: true).limit(20).snapshots().map(
        (s) => s.docs.map((d) => AlertItem(d.id, d['kind'] ?? '', d['message'] ?? '', d['severity'] ?? 'low')).toList(),
      );
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicles = ref.watch(vehiclesProvider);
    final v = ref.watch(currentVehicleProvider);
    final t = Theme.of(context);
    final unit = ref.watch(distanceUnitProvider);
    return Scaffold(
      appBar: AppBar(
        title: vehicles.valueOrNull != null && vehicles.value!.length > 1
            ? DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: v?.id,
                  items: [for (final x in vehicles.value!) DropdownMenuItem(value: x.id, child: Text(x.title))],
                  onChanged: (id) => ref.read(selectedVehicleIdProvider.notifier).state = id,
                ),
              )
            : const Text('GearLog'),
        actions: [
          Consumer(builder: (_, ref, __) {
            final n = ref.watch(alertsProvider).valueOrNull?.length ?? 0;
            return IconButton(tooltip: 'Alerts', onPressed: () => _alerts(context, ref), icon: Badge(isLabelVisible: n > 0, label: Text('$n'), child: const Icon(Icons.notifications_rounded)));
          }),
        ],
      ),
      body: vehicles.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(vehiclesProvider)),
        data: (_) => v == null
            ? EmptyState(icon: Icons.directions_car_rounded, title: 'Add your first vehicle', message: 'Create a profile to track services, scan receipts and get reminders.', actionLabel: 'Add vehicle', onAction: () => context.push('/vehicles/add'))
            : ListView(padding: const EdgeInsets.all(16), children: [
                _VehicleCard(vehicleTitle: v.title, subtitle: '${v.subtitle} · ${v.regNo}', odometer: fmtKm(v.odometerKm, unit), schedulesAsync: ref.watch(schedulesProvider(v.id))),
                const SizedBox(height: 4),
                Row(children: [
                  Expanded(child: _Quick(Icons.document_scanner_rounded, 'Scan', () => context.go('/scan'))),
                  Expanded(child: _Quick(Icons.add_circle_outline_rounded, 'Add record', () => context.push('/record/new'))),
                  Expanded(child: _Quick(Icons.speed_rounded, 'Odometer', () => _odometer(context, ref))),
                  Expanded(child: _Quick(Icons.chat_rounded, 'Ask', () => context.go('/assistant'))),
                ]),
                const SizedBox(height: 8),
                Row(children: [Text('Coming up', style: t.textTheme.titleMedium), const Spacer(), TextButton(onPressed: () => context.push('/planner'), child: const Text('Planner'))]),
                ref.watch(schedulesProvider(v.id)).when(
                      loading: () => const LinearProgressIndicator(),
                      error: (e, _) => const Text('Could not load the planner.'),
                      data: (items) => items.isEmpty
                          ? const Text('Your planner will appear here shortly.')
                          : Column(children: [
                              for (final s in items.take(3))
                                AppCard(onTap: () => context.push('/planner'), child: Row(children: [
                                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(s.label, style: t.textTheme.titleSmall), if (s.nextDueDate != null) Text('${fmtDate(s.nextDueDate!)} (estimate)')])),
                                  StatusChip(s.status),
                                ])),
                            ]),
                    ),
              ]),
      ),
    );
  }

  Future<void> _odometer(BuildContext context, WidgetRef ref) async {
    final v = ref.read(currentVehicleProvider)!;
    final ctrl = TextEditingController(text: v.odometerKm.round().toString());
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(title: const Text('Update odometer'), content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Current reading (km)')), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save'))]),
    );
    if (ok != true) return;
    final km = double.tryParse(ctrl.text);
    if (km == null) return;
    try {
      await ref.read(vehiclesRepoProvider).updateOdometer(ref.read(uidProvider)!, v, km);
    } on OdometerException catch (e) {
      if (context.mounted) showSnack(context, e.message);
    }
  }

  void _alerts(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => Consumer(builder: (context, ref, _) {
        final list = ref.watch(alertsProvider).valueOrNull ?? const [];
        return list.isEmpty
            ? const SizedBox(height: 160, child: Center(child: Text('No open alerts')))
            : ListView(shrinkWrap: true, children: [
                for (final a in list)
                  ListTile(
                    leading: Icon(a.kind == 'anomaly' ? Icons.flag_rounded : (a.kind == 'expiry' ? Icons.event_busy_rounded : Icons.build_rounded)),
                    title: Text(a.message),
                    trailing: IconButton(tooltip: 'Dismiss', icon: const Icon(Icons.close_rounded), onPressed: () => ref.read(firestoreProvider).doc('users/${ref.read(uidProvider)}/alerts/${a.id}').update({'status': 'dismissed'})),
                  ),
              ]);
      }),
    );
  }
}

class _Quick extends StatelessWidget {
  const _Quick(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Column(children: [Icon(icon, size: 28, color: Theme.of(context).colorScheme.primary), const SizedBox(height: 4), Text(label, style: Theme.of(context).textTheme.labelMedium)])),
      );
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({required this.vehicleTitle, required this.subtitle, required this.odometer, required this.schedulesAsync});
  final String vehicleTitle, subtitle, odometer;
  final AsyncValue<List<dynamic>> schedulesAsync;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final items = schedulesAsync.valueOrNull ?? const [];
    final overdue = items.where((s) => s.status == 'overdue').length;
    final soon = items.where((s) => s.status == 'soon').length;
    final overall = overdue > 0 ? 'overdue' : (soon > 0 ? 'soon' : 'ok');
    final style = StatusStyle.of(overall, t.brightness);
    final healthy = items.isEmpty ? 1.0 : (items.length - overdue - soon) / items.length;
    return AppCard(
      child: Row(children: [
        Semantics(
          label: 'Vehicle health ${style.label}',
          child: SizedBox(
            width: 84,
            height: 84,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(child: CircularProgressIndicator(value: healthy, strokeWidth: 8, color: style.color, backgroundColor: style.color.withValues(alpha: 0.15))),
              Icon(style.icon, color: style.color, size: 32),
            ]),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(vehicleTitle, style: t.textTheme.titleLarge),
          Text(subtitle),
          Text(odometer, style: t.textTheme.titleMedium),
          const SizedBox(height: 6),
          StatusChip(overall),
          if (overdue + soon > 0) Padding(padding: const EdgeInsets.only(top: 4), child: Text('$overdue overdue · $soon due soon', style: t.textTheme.bodySmall)),
        ])),
      ]),
    );
  }
}
