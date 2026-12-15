<?php
// api/projects.php — Q-KF01: proyek ber-RAB Approved
require_once __DIR__ . '/../config/database.php';

$db = Database::connect();
$stmt = $db->query("
    SELECT p.project_id, p.project_code, p.project_name,
           b.budget_id, b.total_cost
    FROM projects p
    JOIN budget_plans b ON b.project_id = p.project_id
                       AND b.status = 'Approved'
                       AND b.deleted_at IS NULL
    WHERE p.deleted_at IS NULL
    ORDER BY p.project_code DESC
");
echo json_encode(['success' => true, 'data' => $stmt->fetchAll()]);