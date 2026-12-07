import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class PrescriptionPdf {
  static DateTime? _date(Object? value) {
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    return null;
  }

  static String _dateLabel(DateTime? date) {
    if (date == null) return 'Not recorded';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  static List<Map<String, String>> medicinesFor(Map<String, dynamic> record) {
    final raw = record['medicines'];
    if (raw is Iterable) {
      return raw.whereType<Map>().map((entry) {
        final medicine = Map<String, dynamic>.from(entry);
        final dosage = '${medicine['dosage'] ?? ''}';
        final pattern = dosage.split('-');
        bool doseValue(String key, int index) {
          final explicit = medicine[key];
          if (explicit == true || explicit == 'true') return true;
          if (explicit == false || explicit == 'false') return false;
          if (pattern.length == 3) return (int.tryParse(pattern[index].trim()) ?? 0) > 0;
          return false;
        }
        return {
          'name': '${medicine['name'] ?? ''}',
          'dosage': dosage,
          'frequency': '${medicine['frequency'] ?? ''}',
          'duration': '${medicine['duration'] ?? ''}',
          'instructions': '${medicine['instructions'] ?? ''}',
          'days': '${medicine['days'] ?? ''}',
          'morning': '${doseValue('morning', 0)}',
          'afternoon': '${doseValue('afternoon', 1)}',
          'evening': '${doseValue('evening', 2)}',
        };
      }).toList();
    }

    final legacy = '${record['prescriptionText'] ?? ''}'.trim();
    if (legacy.isEmpty) return [];
    return legacy
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .map((line) => {
              'name': line.trim(),
              'dosage': '',
              'frequency': '',
              'duration': '',
              'instructions': '',
              'days': '',
              'morning': 'false',
              'afternoon': 'false',
              'evening': 'false',
            })
        .toList();
  }

  static Future<Uint8List> build(Map<String, dynamic> record) async {
    final pdf = pw.Document(
      title: 'Prescription - ${record['patientName'] ?? 'Patient'}',
      author: '${record['doctorName'] ?? ''}',
    );
    final medicines = medicinesFor(record);
    final visitDate = _date(record['visitDate']) ?? _date(record['createdAt']);
    Uint8List? signatureBytes;
    final signatureUrl = '${record['doctorSignatureUrl'] ?? ''}'.trim();
    if (signatureUrl.startsWith('https://')) {
      try {
        final response = await http
            .get(Uri.parse(signatureUrl))
            .timeout(const Duration(seconds: 10));
        if (response.statusCode >= 200 && response.statusCode < 300) {
          signatureBytes = response.bodyBytes;
        }
      } catch (_) {
        // Keep the prescription printable if the remote signature image is
        // temporarily unavailable; the signature is also saved in the record.
      }
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 44),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 14),
          child: pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ),
        build: (context) => [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(18),
            decoration: pw.BoxDecoration(
              color: PdfColors.indigo900,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  '${record['clinicName'] ?? 'Clinic'}',
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Text(
                  'Dr. ${record['doctorName'] ?? ''}',
                  style: const pw.TextStyle(color: PdfColors.white, fontSize: 13),
                ),
                if ('${record['doctorRegistrationNumber'] ?? ''}'.trim().isNotEmpty) ...[
                  pw.SizedBox(height: 3),
                  pw.Text(
                    'Medical registration no. ${record['doctorRegistrationNumber']}',
                    style: const pw.TextStyle(color: PdfColors.white, fontSize: 9),
                  ),
                ],
                if ('${record['clinicAddress'] ?? ''}'.trim().isNotEmpty) ...[
                  pw.SizedBox(height: 4),
                  pw.Text(
                    '${record['clinicAddress']}',
                    style: const pw.TextStyle(color: PdfColors.white, fontSize: 10),
                  ),
                ],
              ],
            ),
          ),
          pw.SizedBox(height: 24),
          pw.Text(
            'PRESCRIPTION',
            style: pw.TextStyle(
              color: PdfColors.indigo900,
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.6),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.6),
              1: pw.FlexColumnWidth(2.4),
            },
            children: [
              _detailRow('Patient name', '${record['patientName'] ?? ''}'),
              _detailRow('Mobile number', '${record['patientPhone'] ?? ''}'),
              _detailRow('Visit date', _dateLabel(visitDate)),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Medicines and dose schedule',
            style: pw.TextStyle(
              color: PdfColors.indigo900,
              fontSize: 17,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          if (medicines.isEmpty)
            pw.Text('No medicines recorded.')
          else
          pw.Table(
              border: pw.TableBorder(horizontalInside: const pw.BorderSide(color: PdfColors.grey300, width: 0.6), bottom: const pw.BorderSide(color: PdfColors.grey400, width: 0.8)),
              columnWidths: const {
                0: pw.FlexColumnWidth(2.5),
                1: pw.FlexColumnWidth(1.1),
                2: pw.FlexColumnWidth(1.1),
                3: pw.FlexColumnWidth(1.1),
                4: pw.FlexColumnWidth(1.1),
              },
              children: [
                _medicineRow(
                  ['MEDICINE', 'MORNING', 'AFTERNOON', 'EVENING', 'DAYS'],
                  header: true,
                ),
                for (final medicine in medicines)
                  _medicineRow([
                    medicine['name'] ?? '',
                    medicine['morning'] == 'true',
                    medicine['afternoon'] == 'true',
                    medicine['evening'] == 'true',
                    medicine['days']!.isNotEmpty ? medicine['days']! : medicine['duration']!,
                  ]),
              ],
            ),
          pw.SizedBox(height: 8),
          pw.Text(
            'Ticked boxes show when to take each medicine. Follow the number of days shown.',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          if ('${record['notes'] ?? ''}'.trim().isNotEmpty) ...[
            pw.SizedBox(height: 18),
            pw.Text(
              'Notes / advice',
              style: pw.TextStyle(
                color: PdfColors.indigo900,
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Text('${record['notes']}'),
          ],
          pw.SizedBox(height: 36),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                if (signatureBytes != null)
                  pw.SizedBox(
                    width: 150,
                    height: 48,
                    child: pw.Image(
                      pw.MemoryImage(signatureBytes),
                      fit: pw.BoxFit.contain,
                    ),
                  ),
                pw.Container(width: 150, height: 0.6, color: PdfColors.grey700),
                pw.SizedBox(height: 5),
                pw.Text(
                  "Dr. ${record['doctorName'] ?? ''}",
                  style: const pw.TextStyle(fontSize: 9),
                ),
                if ('${record['doctorRegistrationNumber'] ?? ''}'.trim().isNotEmpty)
                  pw.Text(
                    'Reg. no. ${record['doctorRegistrationNumber']}',
                    style: const pw.TextStyle(fontSize: 8),
                  ),
                pw.Text("Doctor's signature", style: const pw.TextStyle(fontSize: 8)),
              ],
            ),
          ),
        ],
      ),
    );
    return pdf.save();
  }

  static pw.TableRow _detailRow(String label, String value) => pw.TableRow(
        children: [
          _cell(label, header: true),
          _cell(value),
        ],
      );

  static pw.TableRow _medicineRow(List<Object> values, {bool header = false}) =>
      pw.TableRow(
        decoration: header ? const pw.BoxDecoration(color: PdfColors.indigo50) : null,
        children: [
          for (final value in values)
            if (value is bool) _doseMark(value) else _cell(value.toString(), header: header),
        ],
      );

  static pw.Widget _doseMark(bool checked) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 8),
        child: pw.Center(
          child: pw.Container(
          width: 14,
          height: 14,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey700, width: 0.8),
            color: checked ? PdfColors.indigo50 : PdfColors.white,
          ),
          child: checked
              ? pw.Stack(children: [
                  pw.Positioned(left: 2, top: 6, child: pw.Transform.rotate(angle: 0.72, child: pw.Container(width: 2, height: 5, color: PdfColors.indigo900))),
                  pw.Positioned(left: 5, top: 4, child: pw.Transform.rotate(angle: -0.72, child: pw.Container(width: 2, height: 8, color: PdfColors.indigo900))),
                ])
              : null,
          ),
        ),
      );

  static pw.Widget _cell(String value, {bool header = false}) => pw.Padding(
        padding: const pw.EdgeInsets.all(7),
        child: pw.Text(
          value.isEmpty ? '-' : value,
          style: pw.TextStyle(
            fontSize: header ? 9 : 10.5,
            fontWeight: header ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: header ? PdfColors.indigo900 : PdfColors.black,
          ),
        ),
      );

  static String filename(Map<String, dynamic> record) {
    final patient = '${record['patientName'] ?? 'patient'}'
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    return 'prescription-${patient.isEmpty ? 'patient' : patient}.pdf';
  }
}
