<?php
// api/transactions.php
// Realisasi: ControllerKeuangan.simpanTransaksi() (Algo-KF02)
//            + cekAnggaran() (Algo-KF03)
require_once __DIR__ . '/../config/database.php';

$db = Database::connect();
$method = $_SERVER['REQUEST_METHOD'];

// ============ GET: list transaksi ============
if ($method === 'GET') {
    $stmt = $db->query("
        SELECT t.transaction_id, t.project_id, p.project_code,
               t.material_id, m.name AS material_name, m.unit,
               t.quantity, t.date, t.type, t.amount, t.description,
               t.status, t.is_over_budget, t.created_by
        FROM financial_transactions t
        LEFT JOIN projects p  ON p.project_id  = t.project_id
        LEFT JOIN materials m ON m.material_id = t.material_id
        WHERE t.deleted_at IS NULL
        ORDER BY t.date DESC, t.transaction_id DESC
    ");
    echo json_encode(['success' => true, 'data' => $stmt->fetchAll()]);
    exit;
}

// ============ POST: simpan transaksi (Algo-KF02) ============
if ($method === 'POST') {
    $input = json_decode(file_get_contents('php://input'), true);

    // Step 2: validasi dasar
    $projectId  = (int)($input['project_id']  ?? 0);
    $type       = $input['type'] ?? '';
    $amount     = (float)($input['amount'] ?? 0);
    $date       = $input['date'] ?? date('Y-m-d');
    $desc       = trim($input['description'] ?? '');
    // api/transactions.php
// ... (kode sebelumnya)

    $materialId = isset($input['material_id']) && $input['material_id'] !== ''
                  ? (int)$input['material_id'] : null;
    $quantity   = isset($input['quantity']) && $input['quantity'] !== ''
                  ? (int)$input['quantity'] : null;

    // 🔒 TAMBAHKAN INI: Paksa quantity NULL jika material_id NULL
    if ($materialId === null) {
        $quantity = null;
    }

    if ($projectId <= 0 || !in_array($type, ['Income','Expense']) || $amount <= 0 || $desc === '') {
        http_response_code(400);
        echo json_encode(['success' => false, 'message' => 'Validasi gagal: lengkapi data dengan benar.']);
        exit;
    }
    // Step 3: pembelian material → wajib ada material_id & quantity
    if ($type === 'Expense' && $materialId !== null && ($quantity === null || $quantity <= 0)) {
        http_response_code(400);
        echo json_encode(['success' => false, 'message' => 'Quantity harus > 0 untuk pembelian material.']);
        exit;
    }

    try {
        $db->beginTransaction(); // Step 4

        // Step 5: ambil RAB Approved + FOR UPDATE (Q-KF03)
        $rab = $db->prepare("
            SELECT budget_id, total_cost FROM budget_plans
            WHERE project_id = ? AND status = 'Approved' AND deleted_at IS NULL
            ORDER BY created_at DESC, budget_id DESC LIMIT 1
            FOR UPDATE
        ");
        $rab->execute([$projectId]);
        $rabRow = $rab->fetch();

        if (!$rabRow) {
            $db->rollBack();
            http_response_code(400);
            echo json_encode(['success' => false, 'message' => 'RAB Approved tidak ditemukan untuk proyek ini.']);
            exit;
        }
        $totalCost = (float)$rabRow['total_cost'];

        // Step 8-9: cek Over Budget (Algo-KF03)
        $isOverBudget = false;
        $status = 'Approved';
        if ($type === 'Expense') {
            $q = $db->prepare("
                SELECT COALESCE(SUM(amount),0) AS pengeluaran
                FROM financial_transactions
                WHERE project_id = ? AND type = 'Expense'
                  AND status IN ('Approved','Pending Approval')
                  AND deleted_at IS NULL
            ");
            $q->execute([$projectId]);
            $pengeluaranTercatat = (float)$q->fetchColumn();

            if (($pengeluaranTercatat + $amount) > $totalCost) { // Algo-KF03
                $isOverBudget = true;
                $status = 'Pending Approval';
            }
        }

        // Step 10: simpan (Q-KF04)
        $ins = $db->prepare("
            INSERT INTO financial_transactions
              (project_id, material_id, quantity, date, type, amount,
               description, status, is_over_budget, created_by)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ");
        // created_by = 5 (sari.finance) sebagai default Finance Staff
        $ins->execute([$projectId, $materialId, $quantity, $date,
                       $type, $amount, $desc, $status,
                       $isOverBudget ? 1 : 0, 5]);
        $newId = (int)$db->lastInsertId();

        $db->commit(); // Step 11

        echo json_encode([
            'success' => true,
            'message' => 'Transaksi berhasil disimpan.',
            'data' => [
                'transaction_id' => $newId,
                'status' => $status,
                'is_over_budget' => $isOverBudget,
                'total_cost' => $totalCost,
            ]
        ]);
    } catch (Exception $e) {
        $db->rollBack();
        http_response_code(500);
        echo json_encode(['success' => false, 'message' => 'Error: ' . $e->getMessage()]);
    }
    exit;
}

// ============ DELETE: hapus transaksi (soft delete) ============
if ($method === 'DELETE') {
    $id = (int)($_GET['id'] ?? 0);
    if ($id <= 0) { http_response_code(400); exit; }
    $stmt = $db->prepare("
        UPDATE financial_transactions SET deleted_at = NOW()
        WHERE transaction_id = ? AND deleted_at IS NULL
    ");
    $stmt->execute([$id]);
    echo json_encode(['success' => true, 'message' => 'Transaksi dihapus.']);
    exit;
}

http_response_code(405);
echo json_encode(['success' => false, 'message' => 'Method not allowed']);