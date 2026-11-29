import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/format.dart';
import '../records/service_record.dart';
import '../vehicles/vehicle.dart';

/// On-device service history PDF (Report 8.13). Review flags are never included.
Future<Uint8List> buildHistoryPdf(Vehicle v, List<ServiceRecord> records, {bool includeCosts = false}) async {
  final doc = pw.Document();
  final rows = [...records]..sort((a, b) => b.date.compareTo(a.date));
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    build: (_) => [
      pw.Text('GearLog Service History', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 4),
      pw.Text('${v.subtitle}  ·  ${v.regNo}  ·  ${fmtKm(v.odometerKm)}'),
      pw.Text('Generated ${fmtDate(DateTime.now())}. Owner-maintained history, not an official registry.', style: const pw.TextStyle(fontSize: 9)),
      pw.SizedBox(height: 12),
      pw.TableHelper.fromTextArray(
        headers: ['Date', 'Odometer', 'Type', 'Workshop', 'Items', 'Source', if (includeCosts) 'Cost'],
        data: [
          for (final r in rows)
            [fmtDate(r.date), fmtKm(r.odometerKm), r.type, r.workshop, r.items.map((i) => i.name).join(', '), r.provenanceLabel, if (includeCosts) fmtMoney(r.totalCost, r.currency)],
        ],
        headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
        cellStyle: const pw.TextStyle(fontSize: 9),
      ),
    ],
  ));
  return doc.save();
}

Future<void> sharePdfHistory(Vehicle v, List<ServiceRecord> records, {bool includeCosts = false}) async {
  final bytes = await buildHistoryPdf(v, records, includeCosts: includeCosts);
  await Printing.sharePdf(bytes: bytes, filename: 'gearlog_${v.regNo.isEmpty ? v.id : v.regNo}.pdf');
}
