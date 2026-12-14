<?php
// test-db.php
require_once 'config/database.php';

try {
    $db = Database::connect();
    echo "<h2 style='color:green'>✅ Koneksi Database Berhasil!</h2>";
    
    // Test query sederhana untuk cek apakah tabel materials ada
    $stmt = $db->query("SELECT COUNT(*) as total FROM materials WHERE deleted_at IS NULL");
    $result = $stmt->fetch();
    echo "<p>📦 Jumlah material di database: <b>" . $result['total'] . "</b></p>";
    
} catch (Exception $e) {
    echo "<h2 style='color:red'>❌ Koneksi Gagal</h2>";
    echo "<p>Error: " . $e->getMessage() . "</p>";
}