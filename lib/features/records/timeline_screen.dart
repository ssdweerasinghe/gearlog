import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import 'records_repository.dart';
import 'service_record.dart';

class TimelineScreen extends ConsumerStatefulWidget {
  const TimelineScreen({super.key});
  @override
  ConsumerState<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends ConsumerState<TimelineScreen> {
  String _query = '';
  String? _type;

  static const _icons = {
    'service': Icons.build_circle_rounded,
    'repair': Icons.handyman_rounded,
    'fuel': Icons.local_gas_station_rounded,
    'insurance': Icons.verified_user_rounded,
    'other': Icons.receipt_long_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final vehicle = ref.watch(currentVehicleProvider);
    final currency = ref.watch(currencyProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Timeline')),
      floatingActionButton: vehicle == null
          ? null
          : FloatingActionButton.extended(onPressed: () => context.push('/record/new'), icon: const Icon(Icons.add_rounded), label: const Text('Add record')),
      body: vehicle == null
          ? EmptyState(icon: Icons.directions_car_rounded, title: 'Add your first vehicle', actionLabel: 'Add vehicle', onAction: () => context.push('/vehicles/add'))
          : ref.watch(timelineProvider(vehicle.id)).when(
                loading: () => const SkeletonList(),
                error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(timelineProvider(vehicle.id))),
                data: (all) {
                  final q = _query.toLowerCase();
                  final list = all.where((r) {
                    if (_type != null && r.type != _type) return false;
                    if (q.isEmpty) return true;
                    return r.workshop.toLowerCase().contains(q) ||
                        r.notes.toLowerCase().contains(q) ||
                        r.items.any((i) => i.name.toLowerCase().contains(q));
                  }).toList();
                  return Column(children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: SearchBar(hintText: 'Search workshop, parts, notes', leading: const Icon(Icons.search_rounded), onChanged: (v) => setState(() => _query = v)),
                    ),
                    SizedBox(
                      height: 52,
                      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
                        for (final t in [null, 'service', 'repair', 'fuel', 'insurance', 'other'])
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                            child: ChoiceChip(label: Text(t == null ? 'All' : t[0].toUpperCase() + t.substring(1)), selected: _type == t, onSelected: (_) => setState(() => _type = t)),
                          ),
                      ]),
                    ),
                    Expanded(
                      child: list.isEmpty
                          ? EmptyState(icon: Icons.receipt_long_rounded, title: all.isEmpty ? 'No records yet' : 'No matches', message: all.isEmpty ? 'Scan a receipt or add a record to start your history.' : null)
                          : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 96), children: _grouped(list, currency)),
                    ),
                  ]);
                },
              ),
    );
  }

  List<Widget> _grouped(List<ServiceRecord> list, String currency) {
    final out = <Widget>[];
    String? month;
    for (final r in list) {
      final m = fmtMonth(r.date);
      if (m != month) {
        month = m;
        out.add(Padding(padding: const EdgeInsets.only(top: 16, bottom: 4), child: Text(m, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary))));
      }
      out.add(AppCard(
        onTap: () => context.push('/record/${r.id}'),
        child: Row(children: [
          Icon(_icons[r.type] ?? Icons.receipt_long_rounded, size: 32),
          const SizedBox(width: 14),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.items.isNotEmpty ? r.items.map((i) => i.name).take(2).join(', ') : (r.type[0].toUpperCase() + r.type.substring(1)), maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
            Text('${fmtDate(r.date)} · ${fmtKm(r.odometerKm)}${r.workshop.isEmpty ? '' : ' · ${r.workshop}'}', maxLines: 1, overflow: TextOverflow.ellipsis),
          ])),
          if (r.isFlagged) const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.flag_rounded, color: Color(0xFFB26A00), semanticLabel: 'Needs review')),
          Text(fmtMoney(r.totalCost, r.currency.isEmpty ? currency : r.currency), style: Theme.of(context).textTheme.labelLarge),
        ]),
      ));
    }
    return out;
  }
}
