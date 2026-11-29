import '../../core/format.dart';

class ScheduleItem {
  const ScheduleItem({
    required this.key,
    required this.label,
    required this.status,
    required this.wear,
    this.nextDueDate,
    this.nextDueKm,
    this.explanation = '',
    this.intervalKm = 0,
    this.intervalMonths = 0,
  });

  final String key;
  final String label;
  final String status;
  final double wear;
  final DateTime? nextDueDate;
  final double? nextDueKm;
  final String explanation;
  final double intervalKm;
  final double intervalMonths;

  int get statusRank => switch (status) { 'overdue' => 0, 'soon' => 1, _ => 2 };

  factory ScheduleItem.fromMap(String id, Map<String, dynamic> m) => ScheduleItem(
        key: id,
        label: (m['label'] ?? id) as String,
        status: (m['status'] ?? 'ok') as String,
        wear: (m['wear'] as num?)?.toDouble() ?? 0,
        nextDueDate: m['nextDueDate'] == null ? null : asDate(m['nextDueDate']),
        nextDueKm: (m['nextDueKm'] as num?)?.toDouble(),
        explanation: (m['explanation'] ?? '') as String,
        intervalKm: (m['intervalKm'] as num?)?.toDouble() ?? 0,
        intervalMonths: (m['intervalMonths'] as num?)?.toDouble() ?? 0,
      );
}
