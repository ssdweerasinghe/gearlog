import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import 'assistant_repository.dart';

class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});
  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;
  String? _pending;

  Future<void> _send() async {
    final v = ref.read(currentVehicleProvider);
    final text = _ctrl.text.trim();
    if (v == null || text.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _pending = text;
    });
    _ctrl.clear();
    try {
      await ref.read(assistantRepoProvider).ask(v, ref.read(chatIdProvider), text);
    } on RateLimitException catch (e) {
      if (mounted) showSnack(context, e.message);
      _ctrl.text = text; // no lost input
    } catch (_) {
      if (mounted) showSnack(context, 'The assistant is unavailable. Please try again.');
      _ctrl.text = text;
    } finally {
      if (mounted) setState(() {
        _sending = false;
        _pending = null;
      });
    }
  }

  void _sources(ChatMessage m) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => ListView(shrinkWrap: true, padding: const EdgeInsets.all(16), children: [
        Text('Sources', style: Theme.of(context).textTheme.titleMedium),
        for (final s in m.sources)
          ListTile(
            leading: Icon(s['kind'] == 'manual' ? Icons.menu_book_rounded : Icons.receipt_long_rounded),
            title: Text('[${s['label']}] ${s['title'] ?? ''}'),
            subtitle: Text(s['kind'] == 'manual' ? 'Owner\'s manual, page ${s['page'] ?? '?'}' : 'Your record, ${s['date'] ?? ''}'),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(currentVehicleProvider);
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('GearLog Assistant'), actions: [
        IconButton(tooltip: 'New chat', icon: const Icon(Icons.add_comment_rounded), onPressed: () => ref.read(chatIdProvider.notifier).state = 'chat_${DateTime.now().millisecondsSinceEpoch}'),
      ]),
      body: v == null
          ? const EmptyState(icon: Icons.directions_car_rounded, title: 'Add a vehicle first', message: 'The assistant answers from your vehicle\'s manual and history.')
          : Column(children: [
              Expanded(
                child: ref.watch(messagesProvider(v.id)).when(
                      loading: () => const SkeletonList(count: 3),
                      error: (e, _) => ErrorView(e),
                      data: (msgs) => msgs.isEmpty && _pending == null
                          ? ListView(padding: const EdgeInsets.all(24), children: [
                              const SizedBox(height: 24),
                              Icon(Icons.smart_toy_rounded, size: 56, color: t.colorScheme.primary),
                              const SizedBox(height: 12),
                              Text('Ask about ${v.title}', textAlign: TextAlign.center, style: t.textTheme.titleMedium),
                              const SizedBox(height: 16),
                              for (final q in const ['When should I change the brake pads?', 'Why is my engine warning light on?', 'What does my service history say about the last oil change?'])
                                Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: ActionChip(label: Text(q), onPressed: () { _ctrl.text = q; _send(); })),
                              const SizedBox(height: 16),
                              const AiNotice(aiDisclaimer),
                            ])
                          : ListView(controller: _scroll, padding: const EdgeInsets.all(12), children: [
                              for (final m in msgs) _bubble(m),
                              if (_pending != null) _bubble(ChatMessage(id: 'p', role: 'user', text: _pending!)),
                              if (_sending) const Padding(padding: EdgeInsets.all(12), child: Row(children: [SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 10), Text('Thinking')])),
                            ]),
                    ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  child: Row(children: [
                    Expanded(child: TextField(controller: _ctrl, maxLength: 1000, minLines: 1, maxLines: 4, textInputAction: TextInputAction.send, onSubmitted: (_) => _send(), decoration: InputDecoration(hintText: 'Ask a vehicle question', counterText: '', border: OutlineInputBorder(borderRadius: BorderRadius.circular(24))))),
                    const SizedBox(width: 8),
                    IconButton.filled(tooltip: 'Send', onPressed: _sending ? null : _send, icon: const Icon(Icons.send_rounded)),
                  ]),
                ),
              ),
            ]),
    );
  }

  Widget _bubble(ChatMessage m) {
    final t = Theme.of(context);
    final user = m.role == 'user';
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.86),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: user ? t.colorScheme.primaryContainer : t.colorScheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (m.urgency != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: Chip(label: Text('Urgency: ${m.urgency}'), avatar: Icon(m.urgency == 'URGENT' ? Icons.error_rounded : (m.urgency == 'SOON' ? Icons.schedule_rounded : Icons.check_circle_rounded), size: 18))),
          SelectableText(m.text),
          if (!user) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, children: [
              for (final s in m.sources.take(4)) ActionChip(label: Text('${s['label']}'), onPressed: () => _sources(m)),
            ]),
            const AiNotice(aiDisclaimer),
            Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: 'Helpful', icon: const Icon(Icons.thumb_up_alt_outlined, size: 18), onPressed: () => ref.read(assistantRepoProvider).rate(ref.read(currentVehicleProvider)!.id, ref.read(chatIdProvider), m.id, true)),
              IconButton(tooltip: 'Not helpful', icon: const Icon(Icons.thumb_down_alt_outlined, size: 18), onPressed: () => ref.read(assistantRepoProvider).rate(ref.read(currentVehicleProvider)!.id, ref.read(chatIdProvider), m.id, false)),
            ]),
          ],
        ]),
      ),
    );
  }
}
