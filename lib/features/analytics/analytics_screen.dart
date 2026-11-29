import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../planner/planner_screen.dart';
import '../records/records_repository.dart';
import 'analytics_logic.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(currentVehicleProvider);
    final cur = ref.watch(currencyProvider);
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Spending & ownership cost')),
      body: v == null
          ? const EmptyState(icon: Icons.insights_rounded, title: 'Add a vehicle first')
          : ref.watch(timelineProvider(v.id)).when(
                loading: () => const SkeletonList(),
                error: (e, _) => ErrorView(e),
                data: (recs) {
                  if (recs.isEmpty) return const EmptyState(icon: Icons.insights_rounded, title: 'No spending yet', message: 'Add records to see trends, cost per km and a 12-month forecast.');
                  final now = DateTime.now();
                  final months = monthlySpend(recs, now);
                  final cats = categoryBreakdown(recs);
                  final cpk = costPerKm(recs, v.odometerKm);
                  final scheds = ref.watch(schedulesProvider(v.id)).valueOrNull ?? const [];
                  final f = forecast12(recs, [for (final s in scheds) (key: s.key, due: s.nextDueDate)], now);
                  final maxY = months.map((m) => m.total).fold<double>(0, (a, b) => a > b ? a : b);
                  return ListView(padding: const EdgeInsets.all(16), children: [
                    Row(children: [
                      Expanded(child: _Stat('Total owner spend', fmtMoney(totalSpend(recs), cur))),
                      const SizedBox(width: 8),
                      Expanded(child: _Stat('Cost per km', cpk == null ? 'n/a' : '$cur ${cpk.toStringAsFixed(1)}')),
                    ]),
                    AppCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Monthly spend (last 12 months)', style: t.textTheme.titleSmall),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 200,
                          child: BarChart(BarChartData(
                            maxY: maxY == 0 ? 1 : maxY * 1.2,
                            gridData: const FlGridData(show: false),
                            borderData: FlBorderData(show: false),
                            titlesData: FlTitlesData(
                              leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, getTitlesWidget: (x, _) => Text(fmtShortMonth(months[x.toInt()].month), style: t.textTheme.labelSmall))),
                            ),
                            barGroups: [for (var i = 0; i < months.length; i++) BarChartGroupData(x: i, barRods: [BarChartRodData(toY: months[i].total, color: t.colorScheme.primary, width: 12, borderRadius: BorderRadius.circular(4))])],
                          )),
                        ),
                      ]),
                    ),
                    AppCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('By category', style: t.textTheme.titleSmall),
                        for (final e in cats.entries)
                          ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(e.key[0].toUpperCase() + e.key.substring(1)), trailing: Text(fmtMoney(e.value, cur)), subtitle: LinearProgressIndicator(value: totalSpend(recs) == 0 ? 0 : e.value / totalSpend(recs), minHeight: 6, borderRadius: BorderRadius.circular(6))),
                      ]),
                    ),
                    AppCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [Text('Next 12 months forecast', style: t.textTheme.titleSmall), const Spacer(), const Chip(label: Text('Estimate'))]),
                        const SizedBox(height: 6),
                        Text(fmtMoney(f.total, cur), style: t.textTheme.headlineSmall),
                        Text('Scheduled services ${fmtMoney(f.scheduled, cur)} + unscheduled repairs ${fmtMoney(f.unscheduledPerMonth * 12, cur)}', style: t.textTheme.bodySmall),
                        const SizedBox(height: 8),
                        for (final e in f.perComponent.entries) Text('${componentLabels[e.key] ?? e.key}: ${fmtMoney(e.value, cur)}'),
                        const SizedBox(height: 8),
                        const AiNotice('Uses the median of your past costs per component; default prices are used when you have no history.'),
                      ]),
                    ),
                  ]);
                },
              ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: Theme.of(context).textTheme.bodySmall), const SizedBox(height: 4), Text(value, style: Theme.of(context).textTheme.titleMedium)]));
}
