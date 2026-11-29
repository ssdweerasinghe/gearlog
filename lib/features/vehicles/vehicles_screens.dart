import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import 'vehicle.dart';
import 'vehicles_repository.dart';

class VehiclesScreen extends ConsumerWidget {
  const VehiclesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicles = ref.watch(vehiclesProvider);
    final selected = ref.watch(currentVehicleProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My vehicles')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/vehicles/add'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add vehicle'),
      ),
      body: vehicles.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(vehiclesProvider)),
        data: (list) => list.isEmpty
            ? EmptyState(
                icon: Icons.directions_car_rounded,
                title: 'Add your first vehicle',
                message: 'Create a profile to start tracking services.',
                actionLabel: 'Add vehicle',
                onAction: () => context.push('/vehicles/add'))
            : ListView(padding: const EdgeInsets.all(16), children: [
                for (final v in list)
                  AppCard(
                    onTap: () => ref.read(selectedVehicleIdProvider.notifier).state = v.id,
                    child: Row(children: [
                      const Icon(Icons.directions_car_filled_rounded, size: 36),
                      const SizedBox(width: 16),
                      Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(v.title, style: Theme.of(context).textTheme.titleMedium),
                        Text('${v.subtitle} · ${v.regNo}'),
                        Text(fmtKm(v.odometerKm)),
                      ])),
                      if (selected?.id == v.id) const Chip(label: Text('Selected')),
                      PopupMenuButton<String>(
                        onSelected: (a) async {
                          final uid = ref.read(uidProvider)!;
                          if (a == 'edit') context.push('/vehicles/edit', extra: v);
                          if (a == 'archive') {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (c) => AlertDialog(
                                title: const Text('Archive vehicle?'),
                                content: const Text('It will be hidden but its history is kept.'),
                                actions: [
                                  TextButton(onPressed: () => c.pop(false), child: const Text('Cancel')),
                                  FilledButton(onPressed: () => c.pop(true), child: const Text('Archive')),
                                ],
                              ),
                            );
                            if (ok == true) await ref.read(vehiclesRepoProvider).archiveVehicle(uid, v.id);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'archive', child: Text('Archive')),
                        ],
                      ),
                    ]),
                  ),
                const SizedBox(height: 80),
              ]),
      ),
    );
  }
}

class VehicleFormScreen extends ConsumerStatefulWidget {
  const VehicleFormScreen({super.key, this.existing});
  final Vehicle? existing;
  @override
  ConsumerState<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends ConsumerState<VehicleFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _nick = TextEditingController(text: widget.existing?.nickname);
  late final _reg = TextEditingController(text: widget.existing?.regNo);
  late final _make = TextEditingController(text: widget.existing?.make);
  late final _model = TextEditingController(text: widget.existing?.model);
  late final _year = TextEditingController(text: widget.existing?.year.toString());
  late final _odo = TextEditingController(text: widget.existing?.odometerKm.round().toString());
  late final _monthly = TextEditingController(text: (widget.existing?.avgKmPerMonth ?? 1000).round().toString());
  late String _fuel = widget.existing?.fuelType ?? 'Petrol';
  late final Set<String> _conditions = {...?widget.existing?.conditions};
  bool _busy = false;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final uid = ref.read(uidProvider)!;
    final repo = ref.read(vehiclesRepoProvider);
    final v = Vehicle(
      id: widget.existing?.id ?? '',
      nickname: _nick.text.trim(),
      regNo: _reg.text.trim().toUpperCase(),
      make: _make.text.trim(),
      model: _model.text.trim(),
      year: int.parse(_year.text),
      fuelType: _fuel,
      odometerKm: double.parse(_odo.text),
      avgKmPerMonth: double.parse(_monthly.text),
      conditions: _conditions.toList(),
    );
    try {
      if (widget.existing == null) {
        final id = await repo.addVehicle(uid, v);
        ref.read(selectedVehicleIdProvider.notifier).state = id;
      } else {
        await repo.updateVehicle(uid, v);
      }
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) showSnack(context, 'Could not save the vehicle. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _req(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit vehicle' : 'Add vehicle')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(controller: _nick, decoration: const InputDecoration(labelText: 'Nickname (optional)', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextFormField(
              controller: _reg,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Registration number', border: OutlineInputBorder()),
              validator: _req),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextFormField(controller: _make, decoration: const InputDecoration(labelText: 'Make', border: OutlineInputBorder()), validator: _req)),
            const SizedBox(width: 12),
            Expanded(child: TextFormField(controller: _model, decoration: const InputDecoration(labelText: 'Model', border: OutlineInputBorder()), validator: _req)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextFormField(
                controller: _year,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Year', border: OutlineInputBorder()),
                validator: (v) {
                  final y = int.tryParse(v ?? '');
                  return (y == null || y < 1950 || y > DateTime.now().year + 1) ? 'Enter a valid year' : null;
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _fuel,
                decoration: const InputDecoration(labelText: 'Fuel', border: OutlineInputBorder()),
                items: [for (final f in fuelTypes) DropdownMenuItem(value: f, child: Text(f))],
                onChanged: (v) => setState(() => _fuel = v ?? _fuel),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          TextFormField(
            controller: _odo,
            enabled: !editing, // odometer changes go through "Update odometer" so it can never decrease
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
                labelText: 'Current odometer (km)',
                border: const OutlineInputBorder(),
                helperText: editing ? 'Use "Update odometer" on the home screen' : null),
            validator: (v) => (double.tryParse(v ?? '') == null || double.parse(v!) < 0) ? 'Enter a valid distance' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _monthly,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Average km per month', border: OutlineInputBorder(), helperText: 'Used until enough history exists'),
            validator: (v) => (double.tryParse(v ?? '') == null) ? 'Enter a number' : null,
          ),
          const SizedBox(height: 20),
          Text('Driving conditions', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Text('Severe use shortens service intervals (never below half).', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final e in conditionLabels.entries)
              FilterChip(
                label: Text(e.value),
                selected: _conditions.contains(e.key),
                onSelected: (s) => setState(() => s ? _conditions.add(e.key) : _conditions.remove(e.key)),
              ),
          ]),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(editing ? 'Save changes' : 'Add vehicle'),
          ),
        ]),
      ),
    );
  }
}
