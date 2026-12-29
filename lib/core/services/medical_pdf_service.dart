import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../data/models/models.dart';

/// Generates a clean 7/30-day medical nutrition summary PDF for doctors/nutritionists.
class MedicalPdfService {
  const MedicalPdfService();

  Future<Uint8List> buildSummaryPdf({
    required UserProfile profile,
    required String activePatternName,
    required List<String> constraintLabels,
    required List<WeeklyProgress> progressEntries,
    required DailySummary? todaySummary,
    required int rangeDays,
  }) async {
    final doc = pw.Document();
    final now = DateTime.now();
    final dateLabel =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';

    final avgAdherence = progressEntries.isEmpty
        ? 0
        : (progressEntries.fold<double>(0, (s, p) => s + p.adherencePct) /
                progressEntries.length)
            .round();
    final avgCalories = progressEntries.isEmpty
        ? (todaySummary?.consumedCalories.round() ?? profile.targetCalories)
        : (progressEntries.fold<int>(0, (s, p) => s + p.avgCaloriesKcal) /
                progressEntries.length)
            .round();

    final primary = PdfColor.fromHex('#314C3B');
    final muted = PdfColor.fromHex('#56725C');
    final surface = PdfColor.fromHex('#F7F3EA');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: primary,
              borderRadius: pw.BorderRadius.circular(12),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'CapyMeal - Laporan Ringkas Gizi',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Periode $rangeDays Hari Terakhir | Dicetak $dateLabel',
                      style: const pw.TextStyle(
                        color: PdfColors.grey300,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
                pw.Text(
                  activePatternName,
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: surface,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Profil & Target Gizi Pengguna',
                  style: pw.TextStyle(
                    color: primary,
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text('Nama: ${profile.fullName} (${profile.email})'),
                pw.Text(
                  'Biometrik: Tinggi ${profile.heightCm.round()} cm | Berat Saat Ini ${profile.currentWeightKg.toStringAsFixed(1)} kg | Target ${profile.targetWeightKg.toStringAsFixed(1)} kg',
                ),
                pw.Text(
                  'Target Harian: ${profile.targetCalories} kkal (Protein ${profile.targetProteinG}g, Karbo ${profile.targetCarbsG}g, Lemak ${profile.targetFatG}g)',
                ),
                pw.Text(
                  'Pantangan & Kondisi: ${constraintLabels.isEmpty ? 'Tidak ada' : constraintLabels.join(', ')}',
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Row(
            children: [
              _statBox('Rata-rata Asupan', '$avgCalories kkal/hr', primary),
              pw.SizedBox(width: 10),
              _statBox('Tingkat Kepatuhan', '$avgAdherence%', primary),
              pw.SizedBox(width: 10),
              _statBox(
                'Sisa Hari Ini',
                '${todaySummary?.remainingCalories ?? profile.targetCalories} kkal',
                primary,
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Riwayat Tren Mingguan',
            style: pw.TextStyle(
              color: primary,
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
            ),
            headerDecoration: pw.BoxDecoration(color: primary),
            cellStyle: const pw.TextStyle(fontSize: 10),
            headers: const [
              'Minggu',
              'Berat (kg)',
              'Rata-rata Kalori',
              'Kepatuhan',
            ],
            data: progressEntries
                .map(
                  (p) => [
                    p.weekStartDate,
                    p.recordedWeightKg.toStringAsFixed(1),
                    '${p.avgCaloriesKcal} kkal',
                    '${p.adherencePct.round()}%',
                  ],
                )
                .toList(),
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            'Catatan: Dokumen ini merupakan ringkasan catatan pola makan mandiri dari CapyMeal untuk membantu konsultasi dengan dokter atau ahli gizi.',
            style: pw.TextStyle(color: muted, fontSize: 9),
          ),
        ],
      ),
    );

    return doc.save();
  }

  Future<void> shareSummaryPdf({
    required Uint8List bytes,
    required int rangeDays,
  }) async {
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'CapyMeal_Laporan_Gizi_${rangeDays}Hari.pdf',
    );
  }

  pw.Widget _statBox(String label, String value, PdfColor primary) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey400),
          borderRadius: pw.BorderRadius.circular(8),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
