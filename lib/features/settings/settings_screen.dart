import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../auth/auth_repository.dart';
import 'account_repository.dart';

final themeModeProvider = StateProvider<ThemeMode>((ref) {
  final m = ref.watch(userDocProvider).valueOrNull?['themeMode'] as String?;
  return switch (m) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
});

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _save(WidgetRef ref, Map<String, dynamic> data) => ref
      .read(firestoreProvider)
      .doc('users/${ref.read(uidProvider)}')
      .set(data, SetOptions(merge: true));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(userDocProvider).valueOrNull ?? const {};
    final mode = ref.watch(themeModeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Preferences',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                const Text('Distance unit'),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'km', label: Text('km')),
                    ButtonSegment(value: 'mi', label: Text('miles')),
                  ],
                  selected: {(doc['distanceUnit'] ?? 'km') as String},
                  onSelectionChanged: (s) =>
                      _save(ref, {'distanceUnit': s.first}),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: (doc['currency'] ?? 'LKR') as String,
                  decoration: const InputDecoration(labelText: 'Currency'),
                  items: [
                    for (final c in const ['LKR', 'USD', 'EUR', 'GBP', 'INR'])
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (c) => _save(ref, {'currency': c}),
                ),
                const SizedBox(height: 12),
                const Text('Theme'),
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('System'),
                    ),
                    ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                    ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                  ],
                  selected: {mode},
                  onSelectionChanged: (s) {
                    ref.read(themeModeProvider.notifier).state = s.first;
                    _save(ref, {'themeMode': s.first.name});
                  },
                ),
              ],
            ),
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Privacy & AI',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Receipt photos and your questions are sent to Google Gemini (through Firebase) to extract fields and answer questions. Names and phone numbers are not put in prompts. Sharing a passport is always opt-in.',
                ),
                const SizedBox(height: 8),
                const AiNotice(aiDisclaimer),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.download_rounded),
            title: const Text('Export my data'),
            onTap: () async {
              final json = await ref
                  .read(accountRepoProvider)
                  .exportJson(ref.read(uidProvider)!);
              await Share.share(json, subject: 'GearLog data export');
            },
          ),
          ListTile(
            leading: const Icon(Icons.logout_rounded),
            title: const Text('Sign out'),
            onTap: () => ref.read(authRepoProvider).signOut(),
          ),
          ListTile(
            leading: Icon(
              Icons.delete_forever_rounded,
              color: Theme.of(context).colorScheme.error,
            ),
            title: Text(
              'Delete account and all data',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Delete everything?'),
                  content: const Text(
                    'Your vehicles, records, files and shared passports will be permanently deleted.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (ok != true) return;
              try {
                await ref
                    .read(accountRepoProvider)
                    .deleteEverything(ref.read(uidProvider)!);
              } catch (_) {
                if (context.mounted)
                  showSnack(
                    context,
                    'Your data was removed, but the sign-in could not be deleted. Sign in again and repeat to finish.',
                  );
              }
              await ref.read(authRepoProvider).signOut();
            },
          ),
        ],
      ),
    );
  }
}
