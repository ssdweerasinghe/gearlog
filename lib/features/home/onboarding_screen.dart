import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/notifications.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _page = PageController();
  int _i = 0;

  static const _cards = [
    (Icons.document_scanner_rounded, 'Capture, don\'t type', 'Photograph a receipt. GearLog reads it and you confirm one tap.'),
    (Icons.build_circle_rounded, 'Know what\'s due next', 'Distance and time are tracked together, adjusted for how you drive.'),
    (Icons.qr_code_2_rounded, 'Prove your history', 'Share a read-only, revocable service passport when you sell.'),
  ];

  Future<void> _finish() async {
    await ref.read(notificationsProvider).requestPermission(); // asked at the right moment
    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => context.go('/home'), child: const Text('Skip'))),
          Expanded(
            child: PageView(controller: _page, onPageChanged: (i) => setState(() => _i = i), children: [
              for (final c in _cards)
                Padding(padding: const EdgeInsets.all(32), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(c.$1, size: 120, color: t.colorScheme.primary),
                  const SizedBox(height: 24),
                  Text(c.$2, style: t.textTheme.headlineSmall, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  Text(c.$3, style: t.textTheme.bodyLarge, textAlign: TextAlign.center),
                ])),
            ]),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 0; i < _cards.length; i++) Container(margin: const EdgeInsets.all(4), width: i == _i ? 20 : 8, height: 8, decoration: BoxDecoration(color: i == _i ? t.colorScheme.primary : t.colorScheme.outlineVariant, borderRadius: BorderRadius.circular(8)))]),
          Padding(
            padding: const EdgeInsets.all(24),
            child: SizedBox(width: double.infinity, child: FilledButton(onPressed: _i == _cards.length - 1 ? _finish : () => _page.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut), child: Text(_i == _cards.length - 1 ? 'Get started' : 'Next'))),
          ),
        ]),
      ),
    );
  }
}
