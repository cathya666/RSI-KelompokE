# SIMT Kurnia Furniture — Native PHP + MySQL (XAMPP)

Aplikasi web pencatatan transaksi pengadaan material furniture
dengan dashboard analitik (grafik barang paling banyak dibeli).

## Sinkronisasi Artefak DPSI
| Artefak DPSI | Realisasi di Aplikasi |
|---|---|
| FR-KF05 (Record Financial Transaction) | `public/transactions.html` + `api/transactions.php` |
| FR-KF08 (Monitor Project Dashboard)    | `public/index.html` + `api/dashboard.php` |
| SP-KF05 (UCS)                          | Alur: FormTransaksi → ControllerKeuangan → FinancialTransaction |
| SP-KF08 (UCS)                          | Alur: HalamanDashboard → DashboardController → Q-KF08-01..04 |
| Class: FormTransaksi, ControllerKeuangan, FinancialTransaction | Terpetakan di `js/transactions.js` & `api/transactions.php` |
| Class: HalamanDashboard, DashboardController, Dashboard      | Terpetakan di `js/dashboard.js` & `api/dashboard.php` |

## Prasyarat
- XAMPP (PHP 8.1 + MySQL 8.0 + Apache)
- VSCode
- Extension VSCode: `PHP Intelephense`, `Live Server`

## Cara Menjalankan
1. Copy folder ini ke `C:\xampp\htdocs\simt-kurnia-furniture`
2. Start **Apache** dan **MySQL** di XAMPP Control Panel
3. Buka phpMyAdmin → `http://localhost/phpmyadmin`
4. Import `db/init.sql` (otomatis buat DB `simt_kurnia_furniture`)
5. Buka browser → `http://localhost/simt-kurnia-furniture/public/`

## Endpoint API
| Method | URL | Fungsi |
|---|---|---|
| GET  | `/api/materials.php`     | Daftar material (dropdown) |
| GET  | `/api/projects.php`      | Proyek dengan RAB Approved |
| GET  | `/api/transactions.php`  | List transaksi |
| POST | `/api/transactions.php`  | Simpan transaksi (Algo-KF02) |
| DELETE | `/api/transactions.php?id=X` | Hapus transaksi |
| GET  | `/api/dashboard.php`     | Data KPI + grafik barang terlaris |