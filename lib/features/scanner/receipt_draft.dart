import 'dart:typed_data';

import '../../core/constants.dart';
import '../records/service_record.dart';

/// What `extractReceipt` returns (Report 9.1): a DRAFT that is never saved until the owner confirms.
class ReceiptDraft {
  const ReceiptDraft({
    required this.documentType,
    this.date,
    this.odometerKm,
    this.workshop,
    this.invoiceNo,
    this.items = const [],
    this.totalCost,
    this.currency,
    this.confidence = const {},
    this.warnings = const [],
    this.lowConfidence = const [],
  });

  final String documentType;
  final DateTime? date;
  final double? odometerKm;
  final String? workshop;
  final String? invoiceNo;
  final List<RecordItem> items;
  final double? totalCost;
  final String? currency;
  final Map<String, dynamic> confidence;
  final List<String> warnings;
  final List<String> lowConfidence;

  factory ReceiptDraft.fromMap(Map<String, dynamic> m) => ReceiptDraft(
        documentType: (m['documentType'] ?? 'other') as String,
        date: m['date'] == null ? null : DateTime.tryParse(m['date'] as String),
        odometerKm: (m['odometerKm'] as num?)?.toDouble(),
        workshop: m['workshop'] as String?,
        invoiceNo: m['invoiceNo'] as String?,
        items: ((m['items'] as List?) ?? const []).map((e) => RecordItem.fromMap(Map<String, dynamic>.from(e as Map))).toList(),
        totalCost: (m['totalCost'] as num?)?.toDouble(),
        currency: m['currency'] as String?,
        confidence: Map<String, dynamic>.from((m['confidence'] as Map?) ?? const {}),
        warnings: ((m['warnings'] as List?) ?? const []).cast<String>(),
        lowConfidence: ((m['lowConfidence'] as List?) ?? const []).cast<String>(),
      );

  String get recordType => switch (documentType) {
        'service_invoice' => 'service',
        'fuel_receipt' => 'fuel',
        'insurance' => 'insurance',
        _ => 'other',
      };
}

/// Free-plan version of the Report 9.1 server-side checks: unknown components become "other",
/// future dates, lower odometer and mismatched totals raise warnings, low confidence is highlighted.
ReceiptDraft validateDraft(Map<String, dynamic> raw, {required DateTime now, required double lastKnownOdometerKm}) {
  final warnings = <String>[];
  final items = ((raw['items'] as List?) ?? const []).map((e) {
    final m = Map<String, dynamic>.from(e as Map);
    final key = componentLabels.containsKey(m['componentKey']) ? m['componentKey'] : 'other';
    return RecordItem(name: '${m['name'] ?? ''}', componentKey: key as String, qty: (m['qty'] as num?)?.toDouble() ?? 1, cost: (m['cost'] as num?)?.toDouble() ?? 0);
  }).toList();
  var date = raw['date'] == null ? null : DateTime.tryParse('${raw['date']}');
  if (raw['date'] != null && date == null) warnings.add('Date could not be read.');
  if (date != null && date.isAfter(now)) warnings.add('Date is in the future.');
  final odo = (raw['odometerKm'] as num?)?.toDouble();
  if (odo != null && odo < lastKnownOdometerKm) warnings.add('Odometer is lower than the last known value.');
  final total = (raw['totalCost'] as num?)?.toDouble();
  if (total != null && items.isNotEmpty) {
    final sum = items.fold<double>(0, (a, i) => a + i.cost * (i.qty == 0 ? 1 : i.qty));
    if ((sum - total).abs() > (total * 0.02 < 1 ? 1 : total * 0.02)) warnings.add('Total differs from the sum of items.');
  }
  final conf = Map<String, dynamic>.from((raw['confidence'] as Map?) ?? const {});
  final low = [for (final e in conf.entries) if (e.value is num && (e.value as num) < 0.7) e.key];
  return ReceiptDraft(
    documentType: '${raw['documentType'] ?? 'other'}', date: date, odometerKm: odo, workshop: raw['workshop'] as String?,
    invoiceNo: raw['invoiceNo'] as String?, items: items, totalCost: total, currency: raw['currency'] as String?,
    confidence: conf, warnings: warnings, lowConfidence: low,
  );
}

/// A DRAFT plus the compressed photo. Nothing is stored until the owner confirms.
class ScanResult {
  const ScanResult({required this.draft, required this.bytes});
  final ReceiptDraft draft;
  final Uint8List bytes;
}
