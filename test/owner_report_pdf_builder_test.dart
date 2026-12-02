import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_mobile_1/utils/owner_report_pdf_builder.dart';

void main() {
  test('OwnerReportPdfBuilder generates valid PDF bytes for id_ID locale', () async {
    final bytes = await OwnerReportPdfBuilder.build(
      periode: 'Semua',
      allPembayaran: [
        {
          'id_pembayaran': 'PAY-17953560825',
          'nis': 'NIS002',
          'nama_murid': 'Siti Nurhaliza',
          'periode': 'Desember 2027',
          'nominal': 450000,
          'metode_bayar': 'Midtrans: Qris',
          'status_transaksi': 'sukses',
          'waktu_bayar': '2026-11-23 14:00:00',
        },
        {
          'id_pembayaran': 'PAY-17953559091',
          'nis': 'NIS001',
          'nama_murid': 'Ahmad Fadillah',
          'periode': 'Desember 2027',
          'nominal': 350000,
          'metode_bayar': 'Midtrans: Qris',
          'status_transaksi': 'pending',
          'waktu_bayar': '2026-11-23 13:55:00',
        },
      ],
    );

    expect(bytes.length, greaterThan(500));
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
  });

  test('OwnerReportPdfBuilder handles filtered empty list cleanly', () async {
    final bytes = await OwnerReportPdfBuilder.build(
      periode: 'Januari 2028',
      allPembayaran: [],
    );

    expect(bytes.length, greaterThan(300));
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
  });
}
