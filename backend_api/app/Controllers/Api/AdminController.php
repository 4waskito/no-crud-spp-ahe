<?php

namespace App\Controllers\Api;

use CodeIgniter\RESTful\ResourceController;
use App\Models\M_Admin;
use App\Models\M_Pembayaran;
use App\Models\M_Tagihan;
use App\Models\M_Siswa;
use App\Libraries\JWT;
use PhpOffice\PhpSpreadsheet\Spreadsheet;
use PhpOffice\PhpSpreadsheet\Writer\Xlsx;
use PhpOffice\PhpSpreadsheet\Style\Alignment;
use PhpOffice\PhpSpreadsheet\Style\Border;
use PhpOffice\PhpSpreadsheet\Style\Fill;

class AdminController extends ResourceController
{
    protected $format = "json";
    protected $siswaModel;
    protected $tagihanModel;
    protected $pembayaranModel;

    public function __construct()
    {
        $this->siswaModel = new M_Siswa();
        $this->tagihanModel = new M_Tagihan();
        $this->pembayaranModel = new M_Pembayaran();
    }

    public function login()
    {
        $input = $this->request->getJSON(true);
        if (!$input) {
            $input = $this->request->getPost();
        }

        $username = $input["username"] ?? "";
        $password = $input["password"] ?? "";

        if (empty($username) || empty($password)) {
            return $this->fail([
                "status"  => false,
                "message" => "Username dan Password wajib diisi"
            ], 400);
        }

        $model = new M_Admin();
        $admin = $model->where('username', $username)->first();

        if (!$admin) {
            return $this->fail([
                "status"  => false,
                "message" => "Username tidak ditemukan"
            ], 404);
        }

        if (!password_verify($password, $admin["password"])) {
            return $this->fail([
                "status"  => false,
                "message" => "Password salah"
            ], 401);
        }

        $isOwner = (strtolower($admin["username"]) === 'owner');
        $role = $isOwner ? 'owner' : 'admin';

        $issuedAt = time();
        $expire = $issuedAt + (7 * 24 * 60 * 60);

        $payload = [
            "iss"  => "SPP_MOBILE_SERVER",
            "aud"  => "SPP_ADMIN_CLIENT",
            "sub"  => $admin["id_admin"],
            "iat"  => $issuedAt,
            "exp"  => $expire,
            "role" => $role,
            "data" => [
                "id_admin" => $admin["id_admin"],
                "username" => $admin["username"],
                "role"     => $role,
            ]
        ];

        $token = JWT::encode($payload);

        return $this->respond([
            "status"  => true,
            "message" => "Login " . ucfirst($role) . " berhasil",
            "token"   => $token,
            "data"    => [
                "id_admin" => $admin["id_admin"],
                "username" => $admin["username"],
                "role"     => $role,
            ]
        ], 200);
    }

    public function dashboard()
    {
        $siswaModel = new M_Siswa();
        $pembayaranModel = new M_Pembayaran();
        $tagihanModel = new M_Tagihan();

        $data = [
            'total_siswa'        => $siswaModel->countAllResults(),
            'total_pendapatan'   => $pembayaranModel->totalPendapatan(),
            'pending_verifikasi' => $pembayaranModel->countPending(),
            'tagihan_belum_lunas'=> $tagihanModel->countByStatus('belum lunas'),
        ];

        return $this->respond([
            "status" => true,
            "data"   => $data
        ]);
    }

    public function pembayaran()
    {
        $pembayaranModel = new M_Pembayaran();
        $payments = $pembayaranModel->getFilteredPayments(null, null, null);
        
        return $this->respond([
            "status" => true,
            "data"   => $payments
        ]);
    }

    public function approve($id)
    {
        $pembayaranModel = new M_Pembayaran();
        $tagihanModel = new M_Tagihan();

        $pembayaran = $pembayaranModel->find($id);
        if (!$pembayaran) {
            return $this->failNotFound('Data pembayaran tidak ditemukan!');
        }

        $pembayaranModel->update($id, ['status_transaksi' => 'sukses']);
        $tagihanModel->update($pembayaran['id_tagihan'], ['status_bayar' => 'lunas']);

        return $this->respond([
            "status" => true,
            "message" => "Pembayaran berhasil diapprove!"
        ]);
    }

    public function reject($id)
    {
        $pembayaranModel = new M_Pembayaran();
        $pembayaran = $pembayaranModel->find($id);
        if (!$pembayaran) {
            return $this->failNotFound('Data pembayaran tidak ditemukan!');
        }

        $pembayaranModel->update($id, ['status_transaksi' => 'gagal']);

        return $this->respond([
            "status" => true,
            "message" => "Pembayaran telah ditolak."
        ]);
    }

    // ── Tagihan ────────────────────────────────────────────────

    public function tagihanList()
    {
        $db = \Config\Database::connect();
        $builder = $db->table('tagihan t');
        $builder->select('t.*, s.nama_murid')
                ->join('siswa s', 's.nis = t.nis')
                ->orderBy('t.jatuh_tempo', 'DESC');
        $tagihans = $builder->get()->getResultArray();

        return $this->respond([
            "status" => true,
            "data"   => $tagihans
        ]);
    }

    public function tagihanGenerate()
    {
        $input = $this->request->getJSON(true);
        if (!$input) {
            $input = $this->request->getPost();
        }

        $periode    = $input['periode']    ?? '';
        $jatuhTempo = $input['jatuh_tempo'] ?? '';

        if (empty($periode) || empty($jatuhTempo)) {
            return $this->fail(["status" => false, "message" => "Periode dan jatuh tempo wajib diisi."], 400);
        }

        $db = \Config\Database::connect();
        $siswas = $db->table('siswa s')
                     ->select('s.nis, p.nominal')
                     ->join('paket_spp p', 'p.id_paket = s.id_paket')
                     ->get()->getResultArray();

        if (empty($siswas)) {
            return $this->fail(["status" => false, "message" => "Tidak ada data siswa."], 404);
        }

        $tagihanModel = new M_Tagihan();
        $prefix = 'TGH-' . date('ym');
        $lastRow = $db->table('tagihan')
                      ->select('id_tagihan')
                      ->like('id_tagihan', $prefix, 'after')
                      ->orderBy('id_tagihan', 'DESC')
                      ->limit(1)->get()->getRowArray();
        $counter = $lastRow ? (int) substr($lastRow['id_tagihan'], -3) : 0;

        $inserted = 0;
        $skipped  = 0;

        foreach ($siswas as $s) {
            $exists = $tagihanModel->where('nis', $s['nis'])->where('periode', $periode)->first();
            if ($exists) { $skipped++; continue; }
            $counter++;
            $tagihanModel->insert([
                'id_tagihan'   => $prefix . str_pad($counter, 3, '0', STR_PAD_LEFT),
                'nis'          => $s['nis'],
                'status_bayar' => 'belum lunas',
                'nominal'      => $s['nominal'],
                'periode'      => $periode,
                'jatuh_tempo'  => $jatuhTempo,
            ]);
            $inserted++;
        }

        return $this->respond([
            "status"   => true,
            "message"  => "Berhasil generate $inserted tagihan untuk periode $periode." . ($skipped > 0 ? " ($skipped dilewati)" : ''),
            "inserted" => $inserted,
            "skipped"  => $skipped,
        ]);
    }

    public function tagihanDelete($id)
    {
        $tagihanModel = new M_Tagihan();
        $tagihan = $tagihanModel->find($id);
        if (!$tagihan) {
            return $this->failNotFound('Data tagihan tidak ditemukan!');
        }
        $tagihanModel->delete($id);
        return $this->respond(["status" => true, "message" => "Tagihan berhasil dihapus."]);
    }

    // ── Siswa & Paket SPP ──────────────────────────────────────

    public function paketList()
    {
        $db = \Config\Database::connect();
        $pakets = $db->table('paket_spp')->orderBy('id_paket', 'ASC')->get()->getResultArray();
        return $this->respond([
            "status" => true,
            "data"   => $pakets
        ]);
    }

    public function siswaList()
    {
        $db = \Config\Database::connect();
        $siswas = $db->table('siswa s')
                     ->select('s.nis, s.nama_murid, s.jenis_kelamin, s.level, s.alamat, s.tanggal_lahir, s.id_paket, p.nama_paket, p.nominal')
                     ->join('paket_spp p', 'p.id_paket = s.id_paket', 'left')
                     ->orderBy('s.nama_murid', 'ASC')
                     ->get()->getResultArray();

        return $this->respond([
            "status" => true,
            "data"   => $siswas
        ]);
    }

    public function siswaCreate()
    {
        $input = $this->request->getJSON(true) ?: $this->request->getPost();

        $nis          = trim($input['nis'] ?? '');
        $namaMurid    = trim($input['nama_murid'] ?? '');
        $jenisKelamin = trim($input['jenis_kelamin'] ?? 'laki-laki');
        $idPaket      = trim($input['id_paket'] ?? '');
        $level        = trim($input['level'] ?? '1');
        $alamat       = trim($input['alamat'] ?? '-');
        $tanggalLahir = trim($input['tanggal_lahir'] ?? date('Y-m-d'));
        $password     = trim($input['password'] ?? 'password');

        if (empty($nis) || empty($namaMurid) || empty($idPaket)) {
            return $this->fail(["status" => false, "message" => "NIS, Nama Murid, dan Paket SPP wajib diisi."], 400);
        }

        $existing = $this->siswaModel->find($nis);
        if ($existing) {
            return $this->fail(["status" => false, "message" => "Siswa dengan NIS $nis sudah terdaftar."], 400);
        }

        $this->siswaModel->insert([
            'nis'           => $nis,
            'nama_murid'    => $namaMurid,
            'jenis_kelamin' => $jenisKelamin,
            'id_paket'      => $idPaket,
            'level'         => $level,
            'alamat'        => $alamat,
            'tanggal_lahir' => $tanggalLahir,
            'password'      => password_hash($password, PASSWORD_DEFAULT),
        ]);

        return $this->respondCreated([
            "status"  => true,
            "message" => "Data siswa $namaMurid ($nis) berhasil ditambahkan.",
            "data"    => [
                "nis"        => $nis,
                "nama_murid" => $namaMurid,
            ]
        ]);
    }

    public function siswaUpdate($nis = null)
    {
        if (empty($nis)) {
            return $this->fail(["status" => false, "message" => "NIS tidak valid."], 400);
        }

        $siswa = $this->siswaModel->find($nis);
        if (!$siswa) {
            return $this->failNotFound("Data siswa dengan NIS $nis tidak ditemukan.");
        }

        $input = $this->request->getJSON(true) ?: $this->request->getRawInput();

        $updateData = [];
        if (isset($input['nama_murid']))    $updateData['nama_murid']    = trim($input['nama_murid']);
        if (isset($input['jenis_kelamin'])) $updateData['jenis_kelamin'] = trim($input['jenis_kelamin']);
        if (isset($input['id_paket']))      $updateData['id_paket']      = trim($input['id_paket']);
        if (isset($input['level']))         $updateData['level']         = trim($input['level']);
        if (isset($input['alamat']))        $updateData['alamat']        = trim($input['alamat']);
        if (isset($input['tanggal_lahir'])) $updateData['tanggal_lahir'] = trim($input['tanggal_lahir']);
        
        $password = trim($input['password'] ?? '');
        if (!empty($password)) {
            $updateData['password'] = password_hash($password, PASSWORD_DEFAULT);
        }

        if (empty($updateData)) {
            return $this->fail(["status" => false, "message" => "Tidak ada data yang diperbarui."], 400);
        }

        $this->siswaModel->update($nis, $updateData);

        return $this->respond([
            "status"  => true,
            "message" => "Data siswa $nis berhasil diperbarui.",
        ]);
    }

    public function siswaDelete($nis = null)
    {
        if (empty($nis)) {
            return $this->fail(["status" => false, "message" => "NIS tidak valid."], 400);
        }

        $siswa = $this->siswaModel->find($nis);
        if (!$siswa) {
            return $this->failNotFound("Data siswa dengan NIS $nis tidak ditemukan.");
        }

        $db = \Config\Database::connect();
        $db->transStart();

        // Cari semua id_tagihan milik siswa ini
        $tagihans = $db->table('tagihan')->select('id_tagihan')->where('nis', $nis)->get()->getResultArray();
        $tagihanIds = array_column($tagihans, 'id_tagihan');

        if (!empty($tagihanIds)) {
            // Hapus pembayaran terkait
            $db->table('pembayaran')->whereIn('id_tagihan', $tagihanIds)->delete();
            // Hapus tagihan terkait
            $db->table('tagihan')->where('nis', $nis)->delete();
        }

        // Hapus siswa
        $db->table('siswa')->where('nis', $nis)->delete();

        $db->transComplete();

        if ($db->transStatus() === false) {
            return $this->failServerError("Gagal menghapus data siswa.");
        }

        return $this->respond([
            "status"  => true,
            "message" => "Data siswa {$siswa['nama_murid']} ($nis) berhasil dihapus.",
        ]);
    }

    public function exportExcel()
    {
        $periode = $this->request->getGet('periode');

        $db = \Config\Database::connect();
        $builder = $db->table('pembayaran p')
            ->select('p.id_pembayaran, s.nis, s.nama_murid, s.level, t.periode, t.nominal, t.jatuh_tempo, t.status_bayar, p.metode_bayar, p.status_transaksi, p.waktu_bayar')
            ->join('tagihan t', 't.id_tagihan = p.id_tagihan')
            ->join('siswa s', 's.nis = t.nis')
            ->where('p.status_transaksi', 'sukses')
            ->orderBy('p.waktu_bayar', 'DESC');

        if (!empty($periode) && strtolower($periode) !== 'semua') {
            $builder->where('LOWER(t.periode)', strtolower(trim($periode)));
        }

        $rows = $builder->get()->getResultArray();

        $spreadsheet = new Spreadsheet();
        $sheet = $spreadsheet->getActiveSheet();
        $sheet->setTitle('Laporan SPP');

        $headers = ['No', 'ID Pembayaran', 'NIS', 'Nama Siswa', 'Level', 'Periode', 'Nominal (Rp)', 'Jatuh Tempo', 'Metode Bayar', 'Status Transaksi', 'Waktu Bayar'];
        $col = 'A';
        foreach ($headers as $h) {
            $sheet->setCellValue($col . '1', $h);
            $col++;
        }

        $headerRange = 'A1:K1';
        $sheet->getStyle($headerRange)->getFont()->setBold(true)->setColor(new \PhpOffice\PhpSpreadsheet\Style\Color('FFFFFF'));
        $sheet->getStyle($headerRange)->getFill()->setFillType(Fill::FILL_SOLID)->getStartColor()->setRGB('1E3A8A');
        $sheet->getStyle($headerRange)->getAlignment()->setHorizontal(Alignment::HORIZONTAL_CENTER);

        $row = 2;
        $no = 1;
        $totalNominal = 0;
        foreach ($rows as $r) {
            $sheet->setCellValue('A' . $row, $no++);
            $sheet->setCellValue('B' . $row, $r['id_pembayaran']);
            $sheet->setCellValue('C' . $row, $r['nis']);
            $sheet->setCellValue('D' . $row, $r['nama_murid']);
            $sheet->setCellValue('E' . $row, 'Level ' . $r['level']);
            $sheet->setCellValue('F' . $row, ucwords($r['periode']));
            $sheet->setCellValue('G' . $row, (int)$r['nominal']);
            $sheet->getStyle('G' . $row)->getNumberFormat()->setFormatCode('#,##0');
            $sheet->setCellValue('H' . $row, !empty($r['jatuh_tempo']) && $r['jatuh_tempo'] !== '0000-00-00' ? date('d/m/Y', strtotime($r['jatuh_tempo'])) : '-');
            $sheet->setCellValue('I' . $row, $r['metode_bayar']);
            $sheet->setCellValue('J' . $row, ucfirst($r['status_transaksi']));
            $sheet->setCellValue('K' . $row, date('d/m/Y H:i', strtotime($r['waktu_bayar'])));
            $totalNominal += (int)$r['nominal'];
            $row++;
        }

        // Summary row
        $sheet->setCellValue('A' . $row, 'TOTAL PENERIMAAN');
        $sheet->mergeCells("A$row:F$row");
        $sheet->setCellValue('G' . $row, $totalNominal);
        $sheet->getStyle('G' . $row)->getNumberFormat()->setFormatCode('#,##0');
        $sheet->getStyle("A$row:K$row")->getFont()->setBold(true);
        $sheet->getStyle("A$row:K$row")->getFill()->setFillType(Fill::FILL_SOLID)->getStartColor()->setRGB('E2E8F0');

        foreach (range('A', 'K') as $c) {
            $sheet->getColumnDimension($c)->setAutoSize(true);
        }

        $lastRow = max($row, 2);
        $sheet->getStyle("A1:K$lastRow")->getBorders()->getAllBorders()->setBorderStyle(Border::BORDER_THIN);

        $safePeriode = !empty($periode) && strtolower($periode) !== 'semua' ? preg_replace('/[^a-zA-Z0-9_-]/', '_', $periode) : 'Semua_Periode';
        $filename = 'Laporan_SPP_' . $safePeriode . '_' . date('Ymd_His') . '.xlsx';
        $dir = FCPATH . 'exports' . DIRECTORY_SEPARATOR;
        if (!is_dir($dir)) mkdir($dir, 0777, true);

        $writer = new Xlsx($spreadsheet);
        $writer->save($dir . $filename);

        return $this->respond([
            'status'        => true,
            'message'       => 'File Excel berhasil di-generate',
            'filename'      => $filename,
            'download_url'  => site_url('api/owner/export-download/' . $filename),
            'total_records' => count($rows),
            'total_amount'  => $totalNominal,
        ]);
    }

    public function downloadExport($filename = null)
    {
        if (empty($filename)) {
            return $this->response->setStatusCode(400)->setBody('Filename required');
        }

        $filename = basename($filename);
        $filepath = FCPATH . 'exports' . DIRECTORY_SEPARATOR . $filename;

        if (!file_exists($filepath)) {
            return $this->response->setStatusCode(404)->setBody('File tidak ditemukan di server.');
        }

        $ext = strtolower(pathinfo($filename, PATHINFO_EXTENSION));
        $mime = ($ext === 'xlsx')
            ? 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
            : 'application/octet-stream';

        return $this->response
            ->setHeader('Content-Type', $mime)
            ->setHeader('Content-Disposition', 'attachment; filename="' . $filename . '"')
            ->setHeader('Content-Length', (string)filesize($filepath))
            ->setHeader('Cache-Control', 'no-cache, must-revalidate')
            ->setBody(file_get_contents($filepath));
    }

    public function reportView()
    {
        $periode = $this->request->getGet("periode");
        $db = \Config\Database::connect();
        $builder = $db->table("pembayaran p");
        $builder->select("p.id_pembayaran, p.metode_bayar, p.status_transaksi, p.waktu_bayar, t.nominal, t.periode, s.nama_murid, s.nis")
                ->join("tagihan t", "t.id_tagihan = p.id_tagihan")
                ->join("siswa s", "s.nis = t.nis");

        if (!empty($periode) && strtolower($periode) !== "semua") {
            $builder->where("LOWER(t.periode)", strtolower(trim($periode)));
        }

        $builder->orderBy("p.waktu_bayar", "DESC");
        $rows = $builder->get()->getResultArray();

        $totalSukses = 0;
        $totalPending = 0;
        $countSukses = 0;
        $countPending = 0;

        foreach ($rows as $r) {
            $nom = (float)$r["nominal"];
            if ($r["status_transaksi"] === "sukses") {
                $totalSukses += $nom;
                $countSukses++;
            } else if ($r["status_transaksi"] === "pending") {
                $totalPending += $nom;
                $countPending++;
            }
        }

        $filterLabel = (!empty($periode) && strtolower($periode) !== "semua") ? $periode : "Semua Periode";
        $printDate = date("d F Y, H:i");

        $html = '<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Laporan Keuangan SPP Les Ahe - ' . htmlspecialchars($filterLabel) . '</title>
    <style>
        * { box-sizing: border-box; margin: 0; padding: 0; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; }
        body { background: #f8fafc; color: #0f172a; padding: 20px; }
        .container { max-width: 860px; margin: 0 auto; background: #fff; padding: 28px; border-radius: 12px; box-shadow: 0 4px 16px rgba(0,0,0,0.06); }
        .header { display: flex; align-items: center; justify-content: space-between; border-bottom: 2px solid #0f172a; padding-bottom: 16px; margin-bottom: 20px; }
        .brand h1 { font-size: 20px; font-weight: 800; color: #0f172a; }
        .brand p { font-size: 13px; color: #64748b; margin-top: 3px; }
        .report-meta { text-align: right; }
        .report-meta .badge { display: inline-block; padding: 4px 12px; background: #0f172a; color: #fff; font-size: 11px; font-weight: 700; border-radius: 16px; }
        .report-meta p { font-size: 11px; color: #64748b; margin-top: 5px; }
        .stat-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 14px; margin-bottom: 24px; }
        .stat-card { padding: 14px; border-radius: 8px; border: 1px solid #e2e8f0; }
        .stat-card.success { background: #ecfdf5; border-color: #a7f3d0; }
        .stat-card.primary { background: #eff6ff; border-color: #bfdbfe; }
        .stat-card.warning { background: #fffbeb; border-color: #fde68a; }
        .stat-card .label { font-size: 11px; font-weight: 700; color: #64748b; text-transform: uppercase; }
        .stat-card .val { font-size: 18px; font-weight: 800; margin-top: 4px; color: #0f172a; }
        .stat-card.success .val { color: #059669; }
        .stat-card.warning .val { color: #d97706; }
        table { width: 100%; border-collapse: collapse; margin-bottom: 24px; font-size: 12px; }
        th { background: #0f172a; color: #fff; padding: 8px 10px; text-align: left; font-size: 11px; font-weight: 600; }
        td { padding: 8px 10px; border-bottom: 1px solid #e2e8f0; color: #334155; }
        tr:nth-child(even) td { background: #f8fafc; }
        .status-badge { display: inline-block; padding: 2px 7px; border-radius: 10px; font-size: 10px; font-weight: 700; text-transform: uppercase; }
        .status-sukses { background: #d1fae5; color: #065f46; }
        .status-pending { background: #fef3c7; color: #92400e; }
        .status-gagal { background: #fee2e2; color: #991b1b; }
        .signature-box { display: flex; justify-content: flex-end; margin-top: 36px; }
        .signature { text-align: center; width: 200px; font-size: 12px; }
        .signature-line { margin-top: 50px; border-bottom: 1px solid #0f172a; }
        .action-bar { display: flex; justify-content: space-between; align-items: center; margin-bottom: 16px; }
        .btn-print { background: #0f172a; color: #fff; padding: 8px 16px; border: none; border-radius: 6px; font-weight: 700; cursor: pointer; font-size: 12px; }
        @media print {
            body { background: #fff; padding: 0; }
            .container { box-shadow: none; padding: 0; }
            .action-bar { display: none; }
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="action-bar">
            <a href="app://back" onclick="handleKembali(event); return false;" class="btn-print" style="background:#475569; color:#fff; text-decoration:none; display:inline-flex; align-items:center; gap:6px; cursor:pointer;">
                <span>←</span> Kembali
            </a>
            <button type="button" class="btn-print" onclick="window.print();" style="display:inline-flex; align-items:center; gap:6px; cursor:pointer;">
                <span>🖨️</span> Cetak / Simpan PDF
            </button>
        </div>
        <script>
            function handleKembali(e) {
                if (e && e.preventDefault) e.preventDefault();
                try {
                    if (window.FlutterChannel && window.FlutterChannel.postMessage) {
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

        <div class="header">
            <div class="brand">
                <h1>LEMBAGA BIMBEL LES AHE</h1>
                <p>Laporan Resmi Rekapitulasi Pendapatan & Pembayaran SPP</p>
            </div>
            <div class="report-meta">
                <span class="badge">Periode: ' . htmlspecialchars($filterLabel) . '</span>
                <p>Dicetak: ' . $printDate . '</p>
            </div>
        </div>

        <div class="stat-grid">
            <div class="stat-card success">
                <div class="label">Total Pendapatan Terverifikasi</div>
                <div class="val">Rp ' . number_format($totalSukses, 0, ',', '.') . '</div>
            </div>
            <div class="stat-card primary">
                <div class="label">Transaksi Sukses</div>
                <div class="val">' . $countSukses . ' Transaksi</div>
            </div>
            <div class="stat-card warning">
                <div class="label">Pending Verifikasi</div>
                <div class="val">' . $countPending . ' (Rp ' . number_format($totalPending, 0, ',', '.') . ')</div>
            </div>
        </div>

        <table>
            <thead>
                <tr>
                    <th style="width: 30px;">No</th>
                    <th>ID / Siswa</th>
                    <th>Periode</th>
                    <th>Nominal</th>
                    <th>Metode</th>
                    <th>Waktu Bayar</th>
                    <th>Status</th>
                </tr>
            </thead>
            <tbody>';

        if (empty($rows)) {
            $html .= '<tr><td colspan="7" style="text-align:center; padding:24px; color:#64748b; font-style:italic;">Tidak ada data transaksi pembayaran pada periode ' . htmlspecialchars($filterLabel) . '.</td></tr>';
        } else {
            $no = 1;
            foreach ($rows as $r) {
                $nom = (float)$r["nominal"];
                $statusClass = "status-" . strtolower($r["status_transaksi"]);
                $html .= '
                    <tr>
                        <td>' . $no . '</td>
                        <td><strong>' . htmlspecialchars($r['nama_murid']) . '</strong><br><small style="color:#64748b;">' . $r['nis'] . ' | ' . $r['id_pembayaran'] . '</small></td>
                        <td>' . htmlspecialchars($r['periode']) . '</td>
                        <td><strong>Rp ' . number_format($nom, 0, ',', '.') . '</strong></td>
                        <td>' . htmlspecialchars($r['metode_bayar']) . '</td>
                        <td><small>' . $r['waktu_bayar'] . '</small></td>
                        <td><span class="status-badge ' . $statusClass . '">' . htmlspecialchars($r['status_transaksi']) . '</span></td>
                    </tr>';
                $no++;
            }
        }

        $html .= '
            </tbody>
        </table>

        <div class="signature-box">
            <div class="signature">
                <p>Disahkan Oleh,</p>
                <p><strong>Owner / Direktur Les Ahe</strong></p>
                <div class="signature-line"></div>
                <p style="margin-top:6px; font-size:11px; color:#64748b;">Verifikasi Digital Sistem</p>
            </div>
        </div>
    </div>
</body>
</html>';

        return $this->response->setHeader("Content-Type", "text/html")->setBody($html);
    }
}
