<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Laporan Keuangan SPP - Periode <?= esc($periode) ?></title>
    <style>
        * {
            box-sizing: border-box;
            margin: 0;
            padding: 0;
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
        }
        body {
            background-color: #f8fafc;
            color: #1e293b;
            padding: 20px;
        }
        .container {
            max-width: 900px;
            margin: 0 auto;
            background: #ffffff;
            padding: 30px;
            border-radius: 8px;
            box-shadow: 0 4px 6px -1px rgba(0, 0, 0, 0.1);
        }
        .kop {
            display: flex;
            align-items: center;
            border-bottom: 3px double #0f172a;
            padding-bottom: 15px;
            margin-bottom: 20px;
        }
        .kop-logo {
            width: 70px;
            height: 70px;
            background: #1e3a8a;
            color: #fff;
            border-radius: 50%;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 26px;
            font-weight: bold;
            margin-right: 20px;
            flex-shrink: 0;
        }
        .kop-text h2 {
            font-size: 20px;
            color: #1e3a8a;
            text-transform: uppercase;
            letter-spacing: 0.5px;
        }
        .kop-text h3 {
            font-size: 15px;
            color: #334155;
            margin-top: 3px;
        }
        .kop-text p {
            font-size: 12px;
            color: #64748b;
            margin-top: 2px;
        }
        .report-title {
            text-align: center;
            margin: 20px 0;
        }
        .report-title h1 {
            font-size: 18px;
            color: #0f172a;
            text-decoration: underline;
            text-transform: uppercase;
        }
        .report-meta {
            display: flex;
            justify-content: space-between;
            font-size: 13px;
            color: #475569;
            margin-bottom: 15px;
        }
        table {
            width: 100%;
            border-collapse: collapse;
            font-size: 12px;
            margin-bottom: 25px;
        }
        table th, table td {
            border: 1px solid #cbd5e1;
            padding: 8px 10px;
            text-align: left;
        }
        table th {
            background-color: #1e3a8a;
            color: #ffffff;
            font-weight: 600;
            text-align: center;
        }
        table tbody tr:nth-child(even) {
            background-color: #f8fafc;
        }
        .text-center { text-align: center; }
        .text-right { text-align: right; }
        .font-bold { font-weight: bold; }
        .total-row {
            background-color: #e2e8f0 !important;
            font-weight: bold;
        }
        .signatures {
            margin-top: 40px;
            display: flex;
            justify-content: space-between;
            font-size: 13px;
            page-break-inside: avoid;
        }
        .signature-box {
            text-align: center;
            width: 200px;
        }
        .signature-line {
            margin-top: 65px;
            border-bottom: 1px solid #0f172a;
            font-weight: bold;
        }
        .btn-print {
            position: fixed;
            bottom: 20px;
            right: 20px;
            background: #d97706;
            color: #fff;
            padding: 12px 24px;
            border-radius: 30px;
            font-weight: bold;
            font-size: 14px;
            border: none;
            cursor: pointer;
            box-shadow: 0 4px 10px rgba(0,0,0,0.2);
            display: flex;
            align-items: center;
            gap: 8px;
            z-index: 999;
        }
        @media print {
            body {
                background: none;
                padding: 0;
            }
            .container {
                box-shadow: none;
                padding: 0;
                max-width: 100%;
            }
            .btn-print {
                display: none;
            }
        }
    </style>
</head>
<body>
    <div class="action-bar" style="position:fixed; top:12px; right:20px; z-index:999; display:flex; gap:10px;">
        <a href="app://back" onclick="handleKembali(event); return false;" style="background:#475569; color:#fff; padding:10px 18px; border-radius:24px; font-weight:bold; font-size:13px; text-decoration:none; display:inline-flex; align-items:center; gap:6px; cursor:pointer; box-shadow:0 3px 8px rgba(0,0,0,0.2);">
            ← Kembali
        </a>
        <button type="button" onclick="window.print();" style="background:#d97706; color:#fff; padding:10px 18px; border-radius:24px; font-weight:bold; font-size:13px; border:none; display:inline-flex; align-items:center; gap:6px; cursor:pointer; box-shadow:0 3px 8px rgba(0,0,0,0.2);">
            🖨️ Cetak / Simpan PDF
        </button>
    </div>
    <script>
        function handleKembali(e) {
            if (e && e.preventDefault) e.preventDefault();
            try {
                if (window.FlutterChannel && typeof window.FlutterChannel.postMessage === 'function') {
                    window.FlutterChannel.postMessage("goBack");
                    return false;
                }
            } catch(err) {}
            try {
                window.location.href = "app://back";
                return false;
            } catch(err) {}
            try {
                if (window.history && window.history.length > 1) {
                    window.history.back();
                    return false;
                }
            } catch(err) {}
            return false;
        }
    </script>

    <div class="container">
        <!-- KOP SURAT -->
        <div class="kop">
            <div class="kop-logo">AHE</div>
            <div class="kop-text">
                <h2>LEMBAGA BIMBINGAN BELAJAR AHE</h2>
                <h3>Unit Tata Kelola & Administrasi Keuangan SPP</h3>
                <p>Jl. Raya Utama No. 123, Jakarta • Telp: (021) 7890-1234 • Email: admin@les-ahe.sch.id</p>
            </div>
        </div>

        <!-- JUDUL LAPORAN -->
        <div class="report-title">
            <h1>LAPORAN PENERIMAAN KEUANGAN SPP</h1>
        </div>

        <!-- META -->
        <div class="report-meta">
            <div>
                <strong>Periode:</strong> <?= esc(ucwords($periode)) ?>
            </div>
            <div>
                <strong>Tanggal Cetak:</strong> <?= esc($tanggalCetak) ?>
            </div>
        </div>

        <!-- TABEL DATA -->
        <table>
            <thead>
                <tr>
                    <th style="width: 40px;">No</th>
                    <th>ID Pembayaran</th>
                    <th>NIS</th>
                    <th>Nama Siswa</th>
                    <th>Level</th>
                    <th>Periode</th>
                    <th>Metode</th>
                    <th>Waktu Bayar</th>
                    <th style="width: 120px;">Nominal (Rp)</th>
                </tr>
            </thead>
            <tbody>
                <?php if (empty($data)): ?>
                    <tr>
                        <td colspan="9" class="text-center" style="padding: 25px; color: #64748b;">
                            Tidak ada transaksi pembayaran lunas untuk periode ini.
                        </td>
                    </tr>
                <?php else: ?>
                    <?php $no = 1; foreach ($data as $row): ?>
                        <tr>
                            <td class="text-center"><?= $no++ ?></td>
                            <td class="font-bold"><?= esc($row['id_pembayaran']) ?></td>
                            <td><?= esc($row['nis']) ?></td>
                            <td><?= esc($row['nama_murid']) ?></td>
                            <td class="text-center">Level <?= esc($row['level']) ?></td>
                            <td><?= esc(ucwords($row['periode'])) ?></td>
                            <td><?= esc($row['metode_bayar']) ?></td>
                            <td><?= date('d/m/Y H:i', strtotime($row['waktu_bayar'])) ?></td>
                            <td class="text-right font-bold"><?= number_format((float)$row['nominal'], 0, ',', '.') ?></td>
                        </tr>
                    <?php endforeach; ?>
                <?php endif; ?>
                <tr class="total-row">
                    <td colspan="8" class="text-right">TOTAL PENERIMAAN</td>
                    <td class="text-right">Rp <?= number_format((float)$totalNominal, 0, ',', '.') ?></td>
                </tr>
            </tbody>
        </table>

        <!-- TANDA TANGAN -->
        <div class="signatures">
            <div class="signature-box">
                <p>Mengetahui,</p>
                <p><strong>Owner / Pimpinan Lembaga</strong></p>
                <div class="signature-line">Owner Les Ahe</div>
            </div>
            <div class="signature-box">
                <p>Dibuat oleh,</p>
                <p><strong>Bagian Administrasi / TU</strong></p>
                <div class="signature-line">Admin Tata Usaha</div>
            </div>
        </div>
    </div>
</body>
</html>
