import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/format.dart';

class RecordItem {
  const RecordItem({required this.name, this.componentKey = 'other', this.qty = 1, this.cost = 0});
  final String name;
  final String componentKey;
  final double qty;
  final double cost;

  factory RecordItem.fromMap(Map<String, dynamic> m) => RecordItem(
        name: (m['name'] ?? '') as String,
        componentKey: (m['componentKey'] ?? 'other') as String,
        qty: (m['qty'] as num?)?.toDouble() ?? 1,
        cost: (m['cost'] as num?)?.toDouble() ?? 0,
      );

  Map<String, dynamic> toMap() => {'name': name, 'componentKey': componentKey, 'qty': qty, 'cost': cost};
}

class ServiceRecord {
  const ServiceRecord({
    this.id = '',
    required this.type,
    required this.date,
    required this.odometerKm,
    required this.totalCost,
    this.currency = 'LKR',
    this.workshop = '',
    this.items = const [],
    this.notes = '',
    this.attachments = const [],
    this.source = 'manual',
    this.aiConfidence = const {},
    this.verifiedByOwner = true,
    this.flags = const [],
    this.invoiceNo,
  });

  final String id;
  final String type; // service, repair, fuel, insurance, other
  final DateTime date;
  final double odometerKm;
  final double totalCost;
  final String currency;
  final String workshop;
  final List<RecordItem> items;
  final String notes;
  final List<String> attachments; // Storage paths
  final String source; // manual, ai_scan, technician
  final Map<String, dynamic> aiConfidence;
  final bool verifiedByOwner;
  final List<Map<String, dynamic>> flags;
  final String? invoiceNo;

  bool get isFlagged => flags.isNotEmpty;

  String get provenanceLabel => switch (source) {
        'ai_scan' => 'Scanned and confirmed',
        'technician' => 'Garage entered',
        _ => 'Owner entered',
      };

  factory ServiceRecord.fromMap(String id, Map<String, dynamic> m) => ServiceRecord(
        id: id,
        type: (m['type'] ?? 'service') as String,
        date: asDate(m['date']),
        odometerKm: (m['odometerKm'] as num?)?.toDouble() ?? 0,
        totalCost: (m['totalCost'] as num?)?.toDouble() ?? 0,
        currency: (m['currency'] ?? 'LKR') as String,
        workshop: (m['workshop'] ?? '') as String,
        items: ((m['items'] as List?) ?? const []).map((e) => RecordItem.fromMap((e as Map).cast<String, dynamic>())).toList(),
        notes: (m['notes'] ?? '') as String,
        attachments: ((m['attachments'] as List?) ?? const []).cast<String>(),
        source: (m['source'] ?? 'manual') as String,
        aiConfidence: (m['aiConfidence'] as Map?)?.cast<String, dynamic>() ?? const {},
        verifiedByOwner: (m['verifiedByOwner'] ?? true) as bool,
        flags: ((m['flags'] as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList(),
        invoiceNo: m['invoiceNo'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'type': type,
        'date': Timestamp.fromDate(date),
        'odometerKm': odometerKm,
        'totalCost': totalCost,
        'currency': currency,
        'workshop': workshop,
        'items': items.map((e) => e.toMap()).toList(),
        'notes': notes,
        'attachments': attachments,
        'source': source,
        'aiConfidence': aiConfidence,
        'verifiedByOwner': verifiedByOwner,
        if (invoiceNo != null) 'invoiceNo': invoiceNo,
      };
}
