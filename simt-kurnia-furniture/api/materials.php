<?php
// api/materials.php — Q-KF08: daftar material untuk dropdown FormTransaksi
require_once __DIR__ . '/../config/database.php';

$db = Database::connect();
$stmt = $db->query("
    SELECT material_id, name, unit, price, stock
    FROM materials
    WHERE deleted_at IS NULL
    ORDER BY name ASC
");
echo json_encode(['success' => true, 'data' => $stmt->fetchAll()]);