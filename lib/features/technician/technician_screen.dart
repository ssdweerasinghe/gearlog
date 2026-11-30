import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../passport/passport_repository.dart';
import '../records/records_repository.dart';
import '../records/service_record.dart';

final pendingRequestsProvider = StreamProvider<List<QueryDocumentSnapshot<Map<String, dynamic>>>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(firestoreProvider).collection('users/$uid/technicianRequests').where('status', isEqualTo: 'pending').snapshots().map((s) => s.docs);
});

/// Owner approvals + garage entry. No server needed: Security Rules check the owner-issued code.
class TechnicianScreen extends ConsumerWidget {
  const TechnicianScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(title: const Text('Garage entries'), bottom: const TabBar(tabs: [Tab(text: 'Owner'), Tab(text: "I'm a technician")])),
          body: const TabBarView(children: [_OwnerTab(), _TechTab()]),
        ),
      );
}

class _OwnerTab extends ConsumerStatefulWidget {
  const _OwnerTab();
  @override
  ConsumerState<_OwnerTab> createState() => _OwnerTabState();
}

class _OwnerTabState extends ConsumerState<_OwnerTab> {
  String? _code;

  Future<void> _create() async {
    final v = ref.read(currentVehicleProvider)!;
    final uid = ref.read(uidProvider)!;
    const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    final rnd = Random.secure();
    final code = List.generate(8, (_) => alphabet[rnd.nextInt(alphabet.length)]).join();
    await ref.read(firestoreProvider).doc('technicianCodes/${sha256Hex(code)}').set({
      'ownerUid': uid, 'vehicleId': v.id, 'expiresAt': Timestamp.fromDate(DateTime.now().add(const Duration(hours: 24))),
    });
    setState(() => _code = code);
  }

  Future<void> _approve(QueryDocumentSnapshot<Map<String, dynamic>> d) async {
    final v = ref.read(currentVehicleProvider)!;
    final uid = ref.read(uidProvider)!;
    final m = d.data();
    final rec = ServiceRecord(
      type: 'service', date: asDate(m['date']), odometerKm: (m['odometerKm'] as num).toDouble(), totalCost: (m['totalCost'] as num?)?.toDouble() ?? 0,
      currency: m['currency'] ?? 'LKR', workshop: m['workshop'] ?? '', source: 'technician', verifiedByOwner: true,
      items: ((m['items'] as List?) ?? const []).map((e) => RecordItem.fromMap(Map<String, dynamic>.from(e as Map))).toList(),
    );
    await ref.read(recordsRepoProvider).add(uid, v, rec);
    await d.reference.update({'status': 'approved'});
  }

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(currentVehicleProvider);
    final pending = ref.watch(pendingRequestsProvider).valueOrNull ?? const [];
    return ListView(padding: const EdgeInsets.all(16), children: [
      const AiNotice('A garage can submit a service entry only with your short-lived code. It joins your history only after you approve it.'),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: v == null ? null : _create, icon: const Icon(Icons.key_rounded), label: const Text('Create garage code (24 h)')),
      if (_code != null) AppCard(child: Center(child: SelectableText(_code!, style: Theme.of(context).textTheme.headlineMedium))),
      const SizedBox(height: 16),
      Text('Pending approvals', style: Theme.of(context).textTheme.titleMedium),
      if (pending.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('Nothing waiting for approval.')),
      for (final d in pending)
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${d['workshop']} · ${fmtDate(asDate(d['date']))}', style: Theme.of(context).textTheme.titleSmall),
            Text('${fmtKm(d['odometerKm'] as num)} · ${fmtMoney(d['totalCost'] as num, d['currency'] ?? 'LKR')}'),
            Text(((d['items'] as List?) ?? const []).map((e) => e['name']).join(', ')),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => d.reference.update({'status': 'rejected'}), child: const Text('Reject')),
              FilledButton(onPressed: () => _approve(d), child: const Text('Approve')),
            ]),
          ]),
        ),
    ]);
  }
}

class _TechTab extends ConsumerStatefulWidget {
  const _TechTab();
  @override
  ConsumerState<_TechTab> createState() => _TechTabState();
}

class _TechTabState extends ConsumerState<_TechTab> {
  final _code = TextEditingController();
  final _workshop = TextEditingController();
  final _odo = TextEditingController();
  final _cost = TextEditingController();
  final _items = TextEditingController();
  DateTime _date = DateTime.now();
  bool _busy = false;

  Future<void> _submit() async {
    final uid = ref.read(uidProvider);
    final odo = double.tryParse(_odo.text);
    if (uid == null || odo == null || odo < 0) {
      showSnack(context, 'Enter a valid odometer reading.');
      return;
    }
    setState(() => _busy = true);
    try {
      final db = ref.read(firestoreProvider);
      final hash = sha256Hex(_code.text.trim().toUpperCase());
      final code = (await db.doc('technicianCodes/$hash').get()).data();
      if (code == null || asDate(code['expiresAt']).isBefore(DateTime.now())) {
        showSnack(context, 'Code is invalid or expired.');
        return;
      }
      await db.collection('users/${code['ownerUid']}/technicianRequests').add({
        'codeHash': hash, 'submittedBy': uid, 'status': 'pending', 'vehicleId': code['vehicleId'],
        'date': Timestamp.fromDate(_date), 'odometerKm': odo, 'totalCost': double.tryParse(_cost.text) ?? 0, 'currency': 'LKR',
        'workshop': _workshop.text.trim(),
        'items': [for (final s in _items.text.split(',')) if (s.trim().isNotEmpty) {'name': s.trim(), 'componentKey': 'other', 'qty': 1, 'cost': 0}],
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) showSnack(context, 'Submitted. The owner must approve it.');
    } catch (_) {
      if (mounted) showSnack(context, 'Could not submit. Check the code and your connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _code, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: "Owner's garage code", border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _workshop, decoration: const InputDecoration(labelText: 'Workshop', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _odo, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Odometer (km)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _items, decoration: const InputDecoration(labelText: 'Work done (comma separated)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _cost, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Total cost', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: () async { final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime.now()); if (d != null) setState(() => _date = d); }, icon: const Icon(Icons.event_rounded), label: Text(fmtDate(_date))),
        const SizedBox(height: 16),
        FilledButton(onPressed: _busy ? null : _submit, child: const Text('Submit for owner approval')),
      ]);
}
