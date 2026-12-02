import 'dart:typed_data';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class OwnerReportPdfBuilder {
  /// Generate an A4 official financial report PDF matching the Lembaga Bimbel Les Ahe layout.
  static Future<Uint8List> build({
    required String periode,
    required List<Map<String, dynamic>> allPembayaran,
  }) async {
    await initializeDateFormatting('id_ID', null);
    final isAll = periode.trim().isEmpty ||
        periode.trim().toLowerCase() == 'semua' ||
        periode.trim().toLowerCase().contains('semua periode');

    final filtered = allPembayaran.where((item) {
      if (isAll) return true;
      final itemPeriode = item['periode']?.toString().toLowerCase().trim() ?? '';
      return itemPeriode == periode.toLowerCase().trim();
    }).toList();

    double totalSukses = 0;
    double totalPending = 0;
    int countSukses = 0;
    int countPending = 0;

    for (final row in filtered) {
      final nominal = double.tryParse(row['nominal']?.toString() ?? '0') ?? 0;
      final status = row['status_transaksi']?.toString().toLowerCase().trim() ?? '';
      if (status == 'sukses') {
        totalSukses += nominal;
        countSukses++;
      } else if (status == 'pending') {
        totalPending += nominal;
        countPending++;
      }
    }

    final rp = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
    final filterLabel = isAll ? 'Semua Periode' : periode;
    final printDate = DateFormat('dd MMMM yyyy, HH:mm', 'id_ID').format(DateTime.now());
    final doc = pw.Document(title: 'Laporan Keuangan SPP Les Ahe - $filterLabel');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 10),
          child: pw.Text(
            'Halaman ${context.pageNumber} dari ${context.pagesCount}  |  Portal Eksekutif Les Ahe',
            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600),
          ),
        ),
        build: (context) => [
          // Header / Kop Lembaga
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 12),
            decoration: const pw.BoxDecoration(
              border: pw.Border(bottom: pw.BorderSide(width: 2, color: PdfColor.fromInt(0xFF0F172A))),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'LEMBAGA BIMBEL LES AHE',
                      style: pw.TextStyle(
                        fontSize: 17,
                        fontWeight: pw.FontWeight.bold,
                        color: const PdfColor.fromInt(0xFF0F172A),
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      'Laporan Resmi Rekapitulasi Pendapatan & Pembayaran SPP',
                      style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Unit Cibitung - Aplikasi Mobile SPP Les Ahe',
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: pw.BoxDecoration(
                        color: const PdfColor.fromInt(0xFF0F172A),
                        borderRadius: pw.BorderRadius.circular(10),
                      ),
                      child: pw.Text(
                        'Periode: $filterLabel',
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      'Dicetak: $printDate',
                      style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600),
                    ),
                  ],
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 16),

          // Summary KPI Cards
          pw.Row(
            children: [
              _summaryBox(
                title: 'TOTAL PENDAPATAN TERVERIFIKASI',
                value: rp.format(totalSukses),
                bg: const PdfColor.fromInt(0xFFECFDF5),
                border: const PdfColor.fromInt(0xFFA7F3D0),
                valColor: const PdfColor.fromInt(0xFF059669),
              ),
              pw.SizedBox(width: 10),
              _summaryBox(
                title: 'TRANSAKSI SUKSES',
                value: '$countSukses Transaksi',
                bg: const PdfColor.fromInt(0xFFEFF6FF),
                border: const PdfColor.fromInt(0xFFBFDBFE),
                valColor: const PdfColor.fromInt(0xFF1E3A8A),
              ),
              pw.SizedBox(width: 10),
              _summaryBox(
                title: 'PENDING VERIFIKASI',
                value: '$countPending (${rp.format(totalPending)})',
                bg: const PdfColor.fromInt(0xFFFFFBEB),
                border: const PdfColor.fromInt(0xFFFDE68A),
                valColor: const PdfColor.fromInt(0xFFD97706),
              ),
            ],
          ),

          pw.SizedBox(height: 16),

          // Data Table
          if (filtered.isEmpty)
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(20),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Center(
                child: pw.Text(
                  'Tidak ada transaksi tercatat pada periode $filterLabel.',
                  style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
                ),
              ),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.6),
              columnWidths: {
                0: const pw.FixedColumnWidth(24),
                1: const pw.FlexColumnWidth(2.4),
                2: const pw.FlexColumnWidth(1.5),
                3: const pw.FlexColumnWidth(1.3),
                4: const pw.FlexColumnWidth(1.5),
                5: const pw.FlexColumnWidth(1.1),
                6: const pw.FlexColumnWidth(1.5),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF0F172A)),
                  children: [
                    _th('No'),
                    _th('Nama Siswa / ID'),
                    _th('Periode'),
                    _th('Nominal'),
                    _th('Metode'),
                    _th('Status'),
                    _th('Waktu Bayar'),
                  ],
                ),
                ...filtered.asMap().entries.map((entry) {
                  final idx = entry.key + 1;
                  final r = entry.value;
                  final isEven = idx % 2 == 0;
                  final nama = r['nama_murid']?.toString() ?? '-';
                  final nis = r['nis']?.toString() ?? '-';
                  final idBayar = r['id_pembayaran']?.toString() ?? '-';
                  final per = r['periode']?.toString() ?? '-';
                  final nom = double.tryParse(r['nominal']?.toString() ?? '0') ?? 0;
                  final metode = r['metode_bayar']?.toString() ?? '-';
                  final status = (r['status_transaksi']?.toString() ?? '-').toUpperCase();
                  final waktu = _formatWaktu(r['waktu_bayar']?.toString());

                  return pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: isEven ? const PdfColor.fromInt(0xFFF8FAFC) : PdfColors.white,
                    ),
                    children: [
                      _td('$idx', align: pw.TextAlign.center),
                      _td('$nama\n$nis | $idBayar'),
                      _td(per),
                      _td(rp.format(nom), bold: true),
                      _td(metode),
                      _td(
                        status,
                        bold: true,
                        color: status == 'SUKSES'
                            ? const PdfColor.fromInt(0xFF065F46)
                            : (status == 'PENDING'
                                ? const PdfColor.fromInt(0xFF92400E)
                                : const PdfColor.fromInt(0xFF991B1B)),
                      ),
                      _td(waktu),
                    ],
                  );
                }),
              ],
            ),

          pw.SizedBox(height: 28),

          // Official Signature Block
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.Container(
                width: 190,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      'Cibitung, ${DateFormat('dd MMMM yyyy', 'id_ID').format(DateTime.now())}',
                      style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey800),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      'Mengetahui,\nPimpinan Lembaga Bimbel Les Ahe',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 44),
                    pw.Container(
                      decoration: const pw.BoxDecoration(
                        border: pw.Border(
                          bottom: pw.BorderSide(color: PdfColor.fromInt(0xFF0F172A), width: 1),
                        ),
                      ),
                      width: 150,
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      '( Owner / Pimpinan )',
                      style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _summaryBox({
    required String title,
    required String value,
    required PdfColor bg,
    required PdfColor border,
    required PdfColor valColor,
  }) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: bg,
          border: pw.Border.all(color: border, width: 0.8),
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(
                fontSize: 7.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey700,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: valColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _th(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          color: PdfColors.white,
          fontSize: 8.5,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  static pw.Widget _td(
    String text, {
    bool bold = false,
    PdfColor color = const PdfColor.fromInt(0xFF1E293B),
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 8,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color,
        ),
      ),
    );
  }

  static String _formatWaktu(String? raw) {
    if (raw == null || raw.isEmpty) return '-';
    final dt = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
    if (dt == null) return raw;
    return DateFormat('dd/MM/yyyy\nHH:mm').format(dt);
  }
}
