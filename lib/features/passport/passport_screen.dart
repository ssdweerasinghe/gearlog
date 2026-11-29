import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../export/pdf_export.dart';
import '../records/records_repository.dart';
import 'passport_repository.dart';

const _fieldLabels = {
  'serviceDates': 'Service dates',
  'odometer': 'Odometer readings',
  'workshop': 'Workshop names',
  'parts': 'Parts replaced',
  'costs': 'Costs',
  'regNo': 'Full registration number',
  'ownerName': 'My name',
};
const _defaultOn = {'serviceDates', 'odometer', 'workshop', 'parts'}; // costs, regNo, name are opt-in

class PassportScreen extends ConsumerStatefulWidget {
  const PassportScreen({super.key});
  @override
  ConsumerState<PassportScreen> createState() => _PassportScreenState();
}

class _PassportScreenState extends ConsumerState<PassportScreen> {
  final Set<String> _fields = {..._defaultOn};
  int _days = 7;
  String? _link;
  bool _busy = false;

  Future<void> _create() async {
    final v = ref.read(currentVehicleProvider);
    if (v == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Share this history?'),
        content: Text('Anyone with the link or QR can see: ${_fields.map((f) => _fieldLabels[f]).join(', ')} for $_days days, read-only. You can revoke it at any time.'),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Create link'))],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final uid = ref.read(uidProvider)!;
      final recs = ref.read(timelineProvider(v.id)).valueOrNull ?? const [];
      final name = ref.read(authStateProvider).valueOrNull?.displayName;
      final r = await ref.read(passportRepoProvider).create(uid: uid, v: v, records: recs, fields: _fields.toList(), days: _days, ownerName: name);
      setState(() => _link = r.link);
      ref.invalidate(passportsProvider);
    } catch (_) {
      if (mounted) showSnack(context, 'Could not create the passport. Check your connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(currentVehicleProvider);
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Digital Service Passport')),
      body: v == null
          ? const EmptyState(icon: Icons.qr_code_2_rounded, title: 'Add a vehicle first')
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text('Share ${v.title}\'s history', style: t.textTheme.titleMedium),
              const SizedBox(height: 4),
              const AiNotice('Read-only, time-limited, revocable. It shows a snapshot of your history as of now (create a new one later to share newer records). Review flags are never shared. Not an official registry.'),
              const SizedBox(height: 12),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('What viewers can see', style: t.textTheme.titleSmall),
                  for (final e in _fieldLabels.entries)
                    SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(e.value), subtitle: _defaultOn.contains(e.key) ? null : const Text('Off by default'), value: _fields.contains(e.key), onChanged: (on) => setState(() => on ? _fields.add(e.key) : _fields.remove(e.key))),
                ]),
              ),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Link expires after', style: t.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(segments: const [ButtonSegment(value: 1, label: Text('1 day')), ButtonSegment(value: 7, label: Text('7 days')), ButtonSegment(value: 30, label: Text('30 days'))], selected: {_days}, onSelectionChanged: (s) => setState(() => _days = s.first)),
                ]),
              ),
              FilledButton.icon(onPressed: _busy ? null : _create, icon: const Icon(Icons.qr_code_2_rounded), label: Text(_busy ? 'Creating' : 'Create passport')),
              if (_link != null) ...[
                const SizedBox(height: 16),
                AppCard(
                  child: Column(children: [
                    Container(color: Colors.white, padding: const EdgeInsets.all(12), child: QrImageView(data: _link!, size: 220)),
                    const SizedBox(height: 8),
                    SelectableText(_link!, textAlign: TextAlign.center),
                    const SizedBox(height: 4),
                    const Text('This link is shown once. Share it now.', style: TextStyle(fontStyle: FontStyle.italic)),
                    Wrap(spacing: 8, children: [
                      OutlinedButton.icon(onPressed: () => Clipboard.setData(ClipboardData(text: _link!)), icon: const Icon(Icons.copy_rounded), label: const Text('Copy')),
                      OutlinedButton.icon(onPressed: () => Share.share('GearLog service passport for ${v.title}: $_link'), icon: const Icon(Icons.share_rounded), label: const Text('Share')),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final recs = ref.read(timelineProvider(v.id)).valueOrNull ?? const [];
                          await sharePdfHistory(v, recs, includeCosts: _fields.contains('costs'));
                        },
                        icon: const Icon(Icons.picture_as_pdf_rounded),
                        label: const Text('PDF copy'),
                      ),
                    ]),
                  ]),
                ),
              ],
              const SizedBox(height: 16),
              Text('My passports', style: t.textTheme.titleMedium),
              ref.watch(passportsProvider).when(
                    loading: () => const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator()),
                    error: (e, _) => const Text('Could not load passports.'),
                    data: (list) => list.isEmpty
                        ? const Padding(padding: EdgeInsets.all(8), child: Text('No passports yet.'))
                        : Column(children: [
                            for (final p in list)
                              AppCard(
                                child: Row(children: [
                                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(p.active ? 'Active' : (p.revoked ? 'Revoked' : 'Expired'), style: t.textTheme.titleSmall),
                                    Text('Expires ${fmtDate(p.expiresAt)}'),
                                  ])),
                                  if (p.active) FilledButton.tonal(onPressed: () async { await ref.read(passportRepoProvider).revoke(p.hash); ref.invalidate(passportsProvider); }, child: const Text('Revoke')),
                                ]),
                              ),
                          ]),
                  ),
            ]),
    );
  }
}
