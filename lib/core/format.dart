import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

DateTime asDate(dynamic v) {
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  if (v is String) return DateTime.tryParse(v) ?? DateTime.now();
  return DateTime.now();
}

String fmtDate(DateTime d) => DateFormat('d MMM yyyy').format(d);
String fmtMonth(DateTime d) => DateFormat('MMMM yyyy').format(d);
String fmtShortMonth(DateTime d) => DateFormat('MMM').format(d);

String fmtMoney(num v, [String currency = 'LKR']) =>
    '$currency ${NumberFormat.decimalPattern().format(v.round())}';

String fmtKm(num v, [String unit = 'km']) => '${NumberFormat.decimalPattern().format(v.round())} $unit';
