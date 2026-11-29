import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/files_repository.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../scanner/receipt_draft.dart';
import 'records_repository.dart';
import 'service_record.dart';

class _ItemRow {
  _ItemRow({String name = '', this.key = 'other', double cost = 0})
      : name = TextEditingController(text: name),
        cost = TextEditingController(text: cost == 0 ? '' : cost.round().toString());
  final TextEditingController name;
  final TextEditingController cost;
  String key;
}

/// Add/edit a record. When `scan` is set this is the "Confirm draft" screen (Report 11.2):
/// low-confidence fields are highlighted, the original image is shown, nothing is saved until Save.
class RecordFormScreen extends ConsumerStatefulWidget {
  const RecordFormScreen({super.key, this.existing, this.scan});
  final ServiceRecord? existing;
  final ScanResult? scan;
  @override
  ConsumerState<RecordFormScreen> createState() => _RecordFormScreenState();
}

class _RecordFormScreenState extends ConsumerState<RecordFormScreen> {
  final _form = GlobalKey<FormState>();
  late String _type;
  late DateTime _date;
  late final TextEditingController _odo;
  late final TextEditingController _total;
  late final TextEditingController _workshop;
  late final TextEditingController _notes;
  late final TextEditingController _invoice;
  final List<_ItemRow> _items = [];
  bool _busy = false;

  ReceiptDraft? get _draft => widget.scan?.draft;
  bool _low(String f) => _draft?.lowConfidence.contains(f) ?? false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final d = _draft;
    _type = e?.type ?? d?.recordType ?? 'service';
    _date = e?.date ?? d?.date ?? DateTime.now();
    final vehicle = ref.read(currentVehicleProvider);
    _odo = TextEditingController(text: (e?.odometerKm ?? d?.odometerKm ?? vehicle?.odometerKm ?? 0).round().toString());
    _total = TextEditingController(text: (e?.totalCost ?? d?.totalCost)?.round().toString() ?? '');
    _workshop = TextEditingController(text: e?.workshop ?? d?.workshop ?? '');
    _notes = TextEditingController(text: e?.notes ?? '');
    _invoice = TextEditingController(text: e?.invoiceNo ?? d?.invoiceNo ?? '');
    for (final i in e?.items ?? d?.items ?? const <RecordItem>[]) {
      _items.add(_ItemRow(name: i.name, key: componentLabels.containsKey(i.componentKey) ? i.componentKey : 'other', cost: i.cost));
    }
  }

  @override
  void dispose() {
    for (final c in [_odo, _total, _workshop, _notes, _invoice]) {
      c.dispose();
    }
    for (final i in _items) {
      i.name.dispose();
      i.cost.dispose();
    }
    super.dispose();
  }

  InputDecoration _dec(String label, {bool low = false, String? helper}) => InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        helperText: low ? 'Low confidence: please check' : helper,
        helperStyle: low ? const TextStyle(color: Color(0xFFB26A00), fontWeight: FontWeight.w600) : null,
        enabledBorder: low ? const OutlineInputBorder(borderSide: BorderSide(color: Color(0xFFB26A00), width: 2)) : null,
      );

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final vehicle = ref.read(currentVehicleProvider);
    final uid = ref.read(uidProvider);
    if (vehicle == null || uid == null) return;
    setState(() => _busy = true);
    final e = widget.existing;
    final scan = widget.scan;
    String? fileId;
    try {
      if (scan != null) fileId = await ref.read(filesRepoProvider).put(uid, vehicle.id, scan.bytes);
    } catch (_) {
      if (mounted) showSnack(context, 'Could not store the photo. Saving the record without it.');
    }
    final rec = ServiceRecord(
      id: e?.id ?? '',
      type: _type,
      date: _date,
      odometerKm: double.parse(_odo.text),
      totalCost: double.parse(_total.text.isEmpty ? '0' : _total.text),
      currency: ref.read(currencyProvider),
      workshop: _workshop.text.trim(),
      notes: _notes.text.trim(),
      invoiceNo: _invoice.text.trim().isEmpty ? null : _invoice.text.trim(),
      items: [
        for (final i in _items)
          if (i.name.text.trim().isNotEmpty) RecordItem(name: i.name.text.trim(), componentKey: i.key, cost: double.tryParse(i.cost.text) ?? 0),
      ],
      attachments: [...?e?.attachments, if (fileId != null) fileId],
      source: e?.source ?? (scan != null ? 'ai_scan' : 'manual'),
      aiConfidence: e?.aiConfidence ?? scan?.draft.confidence ?? const {},
      verifiedByOwner: true, // saving IS the owner's confirmation
    );
    try {
      final repo = ref.read(recordsRepoProvider);
      e == null ? await repo.add(uid, vehicle, rec) : await repo.update(uid, vehicle.id, e, rec, vehicle);
      if (mounted) {
        showSnack(context, 'Record saved.');
        context.go('/timeline');
      }
    } catch (err) {
      if (mounted) showSnack(context, 'Could not save. Your entries are still here, try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scan = widget.scan;
    final t = Theme.of(context);
    final title = scan != null ? 'Confirm scanned record' : (widget.existing == null ? 'Add record' : 'Edit record');
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (scan != null) ...[
            ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(scan.bytes, height: 180, width: double.infinity, fit: BoxFit.cover)),
            const SizedBox(height: 8),
            const AiNotice('AI proposed these values. Check them against the photo, then save. Nothing is stored until you confirm.'),
            for (final w in scan.draft.warnings)
              Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [const Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFFB26A00)), const SizedBox(width: 6), Expanded(child: Text(w))])),
            const SizedBox(height: 12),
          ],
          DropdownButtonFormField<String>(
            initialValue: _type,
            decoration: _dec('Type'),
            items: [for (final r in recordTypes) DropdownMenuItem(value: r, child: Text(r[0].toUpperCase() + r.substring(1)))],
            onChanged: (v) => setState(() => _type = v ?? _type),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: () async {
              final p = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(1990), lastDate: DateTime.now().add(const Duration(days: 1)));
              if (p != null) setState(() => _date = p);
            },
            child: InputDecorator(decoration: _dec('Date', low: _low('date')), child: Text(fmtDate(_date))),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _odo,
            keyboardType: TextInputType.number,
            decoration: _dec('Odometer (km)', low: _low('odometerKm')),
            validator: (v) => (double.tryParse(v ?? '') == null || double.parse(v!) < 0) ? 'Enter a valid distance' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _total,
            keyboardType: TextInputType.number,
            decoration: _dec('Total cost (${ref.watch(currencyProvider)})', low: _low('totalCost')),
            validator: (v) => (v != null && v.isNotEmpty && (double.tryParse(v) == null || double.parse(v) < 0)) ? 'Enter a valid amount' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _workshop, decoration: _dec('Workshop / station')),
          const SizedBox(height: 12),
          TextFormField(controller: _invoice, decoration: _dec('Invoice number (optional)')),
          const SizedBox(height: 20),
          Row(children: [
            Text('Items & parts', style: t.textTheme.titleSmall),
            const Spacer(),
            TextButton.icon(onPressed: () => setState(() => _items.add(_ItemRow())), icon: const Icon(Icons.add_rounded), label: const Text('Add item')),
          ]),
          for (var i = 0; i < _items.length; i++)
            AppCard(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Row(children: [
                  Expanded(child: TextFormField(controller: _items[i].name, decoration: _dec('Item'))),
                  IconButton(tooltip: 'Remove item', onPressed: () => setState(() => _items.removeAt(i)), icon: const Icon(Icons.delete_outline_rounded)),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<String>(
                      initialValue: _items[i].key,
                      isExpanded: true,
                      decoration: _dec('Component'),
                      items: [for (final e in componentLabels.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                      onChanged: (v) => setState(() => _items[i].key = v ?? 'other'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(flex: 2, child: TextFormField(controller: _items[i].cost, keyboardType: TextInputType.number, decoration: _dec('Cost'))),
                ]),
              ]),
            ),
          const SizedBox(height: 12),
          TextFormField(controller: _notes, maxLines: 3, decoration: _dec('Notes')),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _busy ? null : _save,
            icon: _busy ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.check_rounded),
            label: Text(scan != null ? 'Confirm and save' : 'Save record'),
          ),
        ]),
      ),
    );
  }
}
