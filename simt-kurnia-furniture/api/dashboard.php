<?php
// api/dashboard.php — Realisasi DashboardController.index() (Algo-KF08-01)
require_once __DIR__ . '/../config/database.php';

$db = Database::connect();

// Parameter filter (default = 3 bulan terakhir)
$tglAwal   = $_GET['tgl_awal']   ?? date('Y-m-01', strtotime('-2 months'));
$tglAkhir  = $_GET['tgl_akhir']  ?? date('Y-m-t');
$projectId = $_GET['project_id'] ?? '';
$topN      = (int)($_GET['top_n'] ?? 5);

// ====== Q-KF08-01: KPI ======
$sqlKpi = "
    SELECT
      COALESCE(SUM(CASE WHEN t.type='Income'  AND t.status='Approved' THEN t.amount END),0) AS total_pemasukan,
      COALESCE(SUM(CASE WHEN t.type='Expense' AND t.status='Approved' THEN t.amount END),0) AS total_pengeluaran,
      COALESCE(SUM(CASE WHEN t.type='Income'  AND t.status='Approved' THEN t.amount END),0)
      - COALESCE(SUM(CASE WHEN t.type='Expense' AND t.status='Approved' THEN t.amount END),0) AS saldo,
      SUM(CASE WHEN t.is_over_budget=1 AND t.status='Pending Approval' THEN 1 ELSE 0 END) AS over_budget_pending
    FROM financial_transactions t
    WHERE t.deleted_at IS NULL
      AND t.date BETWEEN ? AND ?
      AND (? = '' OR t.project_id = ?)
";
$stmt = $db->prepare($sqlKpi);
$stmt->execute([$tglAwal, $tglAkhir, $projectId, $projectId]);
$kpi = $stmt->fetch();

// Proyek aktif
$qAktif = $db->prepare("
    SELECT COUNT(*) FROM projects
    WHERE status IN ('In Production','Installation') AND deleted_at IS NULL
      AND (? = '' OR project_id = ?)
");
$qAktif->execute([$projectId, $projectId]);
$kpi['proyek_aktif'] = (int)$qAktif->fetchColumn();

// ====== Q-KF08-02: Barang Paling Banyak Dibeli ======
$sqlBarang = "
    SELECT material_id, material_name, unit,
           COUNT(*)        AS frekuensi_beli,
           SUM(quantity)   AS total_qty,
           SUM(amount)     AS total_nominal
    FROM v_pembelian_material
    WHERE date BETWEEN ? AND ?
      AND (? = '' OR project_id = ?)
    GROUP BY material_id, material_name, unit
    ORDER BY frekuensi_beli DESC, total_nominal DESC, material_name ASC
    LIMIT ?
";
$stmt = $db->prepare($sqlBarang);
$stmt->execute([$tglAwal, $tglAkhir, $projectId, $projectId, $topN]);
$barang = $stmt->fetchAll();

// ====== Q-KF08-03: Progres Proyek ======
$sqlProgres = "
    SELECT p.project_code, p.project_name, p.status,
           r.progress_percent, r.report_date
    FROM projects p
    JOIN production_reports r ON r.project_id = p.project_id
    WHERE p.deleted_at IS NULL AND r.deleted_at IS NULL
      AND (? = '' OR p.project_id = ?)
      AND r.report_date = (
          SELECT MAX(r2.report_date) FROM production_reports r2
          WHERE r2.project_id = p.project_id AND r2.deleted_at IS NULL
      )
    ORDER BY p.project_code
";
$stmt = $db->prepare($sqlProgres);
$stmt->execute([$projectId, $projectId]);
$progres = $stmt->fetchAll();

echo json_encode([
    'success'     => true,
    'last_update' => date('Y-m-d H:i:s'),
    'kpi'         => $kpi,
    'barang'      => $barang,
    'progres'     => $progres,
]);