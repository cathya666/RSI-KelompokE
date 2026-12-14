-- =====================================================================
-- TUGAS BESAR REKAYASA SISTEM INFORMASI
-- KELOMPOK E - SIMT KURNIA FURNITURE BOGOR
-- FILE   : dbDesign_kelE.sql
-- DBMS   : MySQL 8.0 (InnoDB, utf8mb4) — kompatibel MariaDB 10.4+
-- DOKUMEN: DPPL Bab 3.7 Perancangan Representasi Persistensi Kelas
-- =====================================================================
-- CATATAN PENTING:
-- Seluruh data yang di-insert di bawah ini (pelanggan, proyek, transaksi
-- keuangan, karyawan, dll.) adalah DATA DUMMY (fiktif) untuk simulasi
-- query dan pengujian. Apabila sistem diimplementasikan secara nyata dan
-- mendapat izin dari manajemen Kurnia Furniture, data dummy ini akan
-- dihapus (TRUNCATE) dan diganti dengan dataset resmi perusahaan.
--
-- KONVENSI (SRS 3.4.1):
--   * Nama tabel & kolom: snake_case, huruf kecil.
--   * Nilai uang: DECIMAL(15,2) dalam Rupiah (IDR). Waktu: WIB.
--   * Kata sandi: hash bcrypt (bukan kata sandi asli).
--   * Soft delete (NFR-14): setiap tabel punya kolom deleted_at.
--     Baris dengan deleted_at terisi dianggap terhapus (tidak ditampilkan)
--     tetapi masih dapat dipulihkan. Semua query membaca deleted_at IS NULL.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. CREATE DATABASE
-- ---------------------------------------------------------------------
CREATE DATABASE IF NOT EXISTS simt_kurnia_furniture
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE simt_kurnia_furniture;

SET time_zone = '+07:00';

-- Agar file dapat dijalankan ulang (re-run) tanpa error
SET FOREIGN_KEY_CHECKS = 0;
DROP VIEW  IF EXISTS v_ringkasan_keuangan_proyek;
DROP VIEW  IF EXISTS v_pembelian_material;
DROP TABLE IF EXISTS approvals, payrolls, attendances, installations,
                     production_reports, financial_transactions,
                     material_requests, materials, budget_plans, projects,
                     deals, customers, users, roles;
SET FOREIGN_KEY_CHECKS = 1;

-- ---------------------------------------------------------------------
-- 2. CREATE TABLES (DDL)
--    Urutan: master -> transaksi (mengikuti dependensi foreign key)
-- ---------------------------------------------------------------------

-- [Class: Role] Peran & hak akses RBAC
CREATE TABLE roles (
    role_id      INT          NOT NULL AUTO_INCREMENT,
    role_name    VARCHAR(50)  NOT NULL,
    permissions  JSON         NOT NULL COMMENT 'Daftar hak akses menu/aksi (List<String>)',
    deleted_at   TIMESTAMP    NULL DEFAULT NULL,
    PRIMARY KEY (role_id),
    UNIQUE KEY uq_roles_role_name (role_name)
) ENGINE=InnoDB;

-- [Class: User] Akun pengguna / karyawan
CREATE TABLE users (
    user_id      INT          NOT NULL AUTO_INCREMENT,
    username     VARCHAR(50)  NOT NULL,
    password     VARCHAR(255) NOT NULL COMMENT 'Hash bcrypt',
    role_id      INT          NOT NULL,
    deleted_at   TIMESTAMP    NULL DEFAULT NULL,
    PRIMARY KEY (user_id),
    UNIQUE KEY uq_users_username (username),
    CONSTRAINT fk_users_role FOREIGN KEY (role_id) REFERENCES roles (role_id)
) ENGINE=InnoDB;

-- [Class: Customer] Data pelanggan
CREATE TABLE customers (
    customer_id  INT          NOT NULL AUTO_INCREMENT,
    name         VARCHAR(100) NOT NULL,
    phone        VARCHAR(15)  NOT NULL COMMENT '8-15 digit angka',
    email        VARCHAR(100) NOT NULL,
    address      TEXT         NOT NULL,
    deleted_at   TIMESTAMP    NULL DEFAULT NULL,
    PRIMARY KEY (customer_id),
    CONSTRAINT ck_customers_phone CHECK (phone REGEXP '^[0-9]{8,15}$')
) ENGINE=InnoDB;

-- [Class: Deal] Kesepakatan proyek dengan pelanggan
CREATE TABLE deals (
    deal_id      INT          NOT NULL AUTO_INCREMENT,
    customer_id  INT          NOT NULL,
    deal_date    DATE         NOT NULL,
    project_type VARCHAR(50)  NOT NULL COMMENT 'Custom Furniture / Desain Interior',
    status       ENUM('Active','Closed') NOT NULL DEFAULT 'Active',
    deleted_at   TIMESTAMP    NULL DEFAULT NULL,
    PRIMARY KEY (deal_id),
    CONSTRAINT fk_deals_customer FOREIGN KEY (customer_id) REFERENCES customers (customer_id)
) ENGINE=InnoDB;

-- [Class: Project] Pusat relasi seluruh proses
CREATE TABLE projects (
    project_id   INT          NOT NULL AUTO_INCREMENT,
    project_code VARCHAR(20)  NOT NULL COMMENT 'Format PRJ-YYYYMM-NNNN',
    project_name VARCHAR(100) NOT NULL,
    customer_id  INT          NOT NULL,
    deal_id      INT          NOT NULL,
    start_date   DATE         NOT NULL,
    end_date     DATE         NOT NULL,
    status       ENUM('Planning','In Production','Installation','Completed')
                              NOT NULL DEFAULT 'Planning',
    deleted_at   TIMESTAMP    NULL DEFAULT NULL,
    PRIMARY KEY (project_id),
    UNIQUE KEY uq_projects_code (project_code),
    CONSTRAINT fk_projects_customer FOREIGN KEY (customer_id) REFERENCES customers (customer_id),
    CONSTRAINT fk_projects_deal     FOREIGN KEY (deal_id)     REFERENCES deals (deal_id),
    CONSTRAINT ck_projects_dates CHECK (end_date >= start_date)
) ENGINE=InnoDB;

-- [Class: BudgetPlan] Rencana Anggaran Biaya (RAB)
CREATE TABLE budget_plans (
    budget_id     INT           NOT NULL AUTO_INCREMENT,
    project_id    INT           NOT NULL,
    material_cost DECIMAL(15,2) NOT NULL,
    labor_cost    DECIMAL(15,2) NOT NULL,
    total_cost    DECIMAL(15,2) GENERATED ALWAYS AS (material_cost + labor_cost) STORED,
    status        ENUM('Draft','Pending Approval','Approved','Rejected')
                                NOT NULL DEFAULT 'Draft',
    created_at    TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    deleted_at    TIMESTAMP     NULL DEFAULT NULL,
    PRIMARY KEY (budget_id),
    KEY idx_budget_project_status (project_id, status),
    CONSTRAINT fk_budget_project FOREIGN KEY (project_id) REFERENCES projects (project_id),
    CONSTRAINT ck_budget_cost CHECK (material_cost >= 0 AND labor_cost >= 0)
) ENGINE=InnoDB;

-- [Class: Material] Master material, harga referensi, stok gudang
CREATE TABLE materials (
    material_id  INT           NOT NULL AUTO_INCREMENT,
    name         VARCHAR(100)  NOT NULL,
    unit         VARCHAR(20)   NOT NULL COMMENT 'lembar, batang, kg, pcs, dst.',
    price        DECIMAL(15,2) NOT NULL COMMENT 'Harga satuan referensi (Rp)',
    stock        INT           NOT NULL DEFAULT 0,
    deleted_at   TIMESTAMP     NULL DEFAULT NULL,
    PRIMARY KEY (material_id),
    UNIQUE KEY uq_materials_name (name),
    CONSTRAINT ck_materials_price CHECK (price >= 0),
    CONSTRAINT ck_materials_stock CHECK (stock >= 0)
) ENGINE=InnoDB;

-- [Class: MaterialRequest] Permintaan material oleh Production Team
CREATE TABLE material_requests (
    request_id   INT          NOT NULL AUTO_INCREMENT,
    project_id   INT          NOT NULL,
    budget_id    INT          NOT NULL COMMENT 'RAB berstatus Approved yang menjadi acuan',
    material_id  INT          NOT NULL,
    requested_by INT          NOT NULL COMMENT 'user Production Team',
    request_date DATE         NOT NULL,
    quantity     INT          NOT NULL,
    status       ENUM('Pending Approval','Approved','Rejected','Cancelled')
                              NOT NULL DEFAULT 'Pending Approval',
    deleted_at   TIMESTAMP    NULL DEFAULT NULL,
    PRIMARY KEY (request_id),
    CONSTRAINT fk_mreq_project  FOREIGN KEY (project_id)   REFERENCES projects (project_id),
    CONSTRAINT fk_mreq_budget   FOREIGN KEY (budget_id)    REFERENCES budget_plans (budget_id),
    CONSTRAINT fk_mreq_material FOREIGN KEY (material_id)  REFERENCES materials (material_id),
    CONSTRAINT fk_mreq_user     FOREIGN KEY (requested_by) REFERENCES users (user_id),
    CONSTRAINT ck_mreq_qty CHECK (quantity > 0)
) ENGINE=InnoDB;

-- [Class: FinancialTransaction] Transaksi pemasukan & pengeluaran proyek
--   material_id + quantity HANYA diisi untuk Expense pembelian material.
--   Kolom ini yang menghubungkan transaksi ke tabel materials sehingga
--   grafik "Barang Paling Banyak Dibeli" (UI-02) dapat dihitung.
CREATE TABLE financial_transactions (
    transaction_id INT           NOT NULL AUTO_INCREMENT,
    project_id     INT           NOT NULL,
    material_id    INT           NULL DEFAULT NULL,
    quantity       INT           NULL DEFAULT NULL,
    date           DATE          NOT NULL,
    type           ENUM('Income','Expense') NOT NULL,
    amount         DECIMAL(15,2) NOT NULL,
    description    TEXT          NOT NULL,
    status         ENUM('Approved','Pending Approval','Rejected')
                                 NOT NULL DEFAULT 'Approved',
    is_over_budget TINYINT(1)    NOT NULL DEFAULT 0,
    created_by     INT           NULL DEFAULT NULL COMMENT 'user Finance Staff',
    deleted_at     TIMESTAMP     NULL DEFAULT NULL,
    PRIMARY KEY (transaction_id),
    KEY idx_ft_dashboard (type, status, date),
    KEY idx_ft_material  (material_id),
    CONSTRAINT fk_ft_project  FOREIGN KEY (project_id)  REFERENCES projects (project_id),
    CONSTRAINT fk_ft_material FOREIGN KEY (material_id) REFERENCES materials (material_id),
    CONSTRAINT fk_ft_user     FOREIGN KEY (created_by)  REFERENCES users (user_id),
    CONSTRAINT ck_ft_amount   CHECK (amount > 0),
    CONSTRAINT ck_ft_material CHECK (
        (material_id IS NULL AND quantity IS NULL)
        OR (type = 'Expense' AND material_id IS NOT NULL AND quantity > 0)
    )
) ENGINE=InnoDB;

-- [Class: ProductionReport] Laporan progres produksi
CREATE TABLE production_reports (
    report_id        INT          NOT NULL AUTO_INCREMENT,
    project_id       INT          NOT NULL,
    report_date      DATE         NOT NULL,
    progress_percent TINYINT      NOT NULL,
    documentation    VARCHAR(255) NOT NULL COMMENT 'Path foto: {projectCode}_{YYYYMMDD}_{nn}.jpg/png',
    deleted_at       TIMESTAMP    NULL DEFAULT NULL,
    PRIMARY KEY (report_id),
    KEY idx_report_project_date (project_id, report_date),
    CONSTRAINT fk_report_project FOREIGN KEY (project_id) REFERENCES projects (project_id),
    CONSTRAINT ck_report_progress CHECK (progress_percent BETWEEN 0 AND 100)
) ENGINE=InnoDB;

-- [Class: Installation] Jadwal instalasi di lokasi pelanggan
CREATE TABLE installations (
    installation_id INT        NOT NULL AUTO_INCREMENT,
    project_id      INT        NOT NULL,
    scheduled_date  DATE       NOT NULL,
    address         TEXT       NOT NULL,
    status          ENUM('Scheduled','In Progress','Done') NOT NULL DEFAULT 'Scheduled',
    deleted_at      TIMESTAMP  NULL DEFAULT NULL,
    PRIMARY KEY (installation_id),
    CONSTRAINT fk_install_project FOREIGN KEY (project_id) REFERENCES projects (project_id)
) ENGINE=InnoDB;

-- [Class: Attendance] Kehadiran harian karyawan
CREATE TABLE attendances (
    attendance_id INT        NOT NULL AUTO_INCREMENT,
    user_id       INT        NOT NULL,
    date          DATE       NOT NULL,
    check_in      TIME       NULL DEFAULT NULL,
    check_out     TIME       NULL DEFAULT NULL,
    status        ENUM('Present','Late','Sick','Permit','Absent') NOT NULL,
    deleted_at    TIMESTAMP  NULL DEFAULT NULL,
    PRIMARY KEY (attendance_id),
    UNIQUE KEY uq_attendance_user_date (user_id, date),
    CONSTRAINT fk_att_user FOREIGN KEY (user_id) REFERENCES users (user_id),
    CONSTRAINT ck_att_time CHECK (
        (status IN ('Present','Late') AND check_in IS NOT NULL
             AND check_out IS NOT NULL AND check_out >= check_in)
        OR status IN ('Sick','Permit','Absent')
    )
) ENGINE=InnoDB;

-- [Class: Payroll] Penggajian per periode
CREATE TABLE payrolls (
    payroll_id      INT           NOT NULL AUTO_INCREMENT,
    user_id         INT           NOT NULL,
    period          CHAR(7)       NOT NULL COMMENT 'YYYY-MM',
    basic_salary    DECIMAL(15,2) NOT NULL,
    allowance       DECIMAL(15,2) NOT NULL DEFAULT 0,
    attendance_days TINYINT       NOT NULL DEFAULT 0,
    overtime_hours  DECIMAL(5,2)  NOT NULL DEFAULT 0,
    overtime_pay    DECIMAL(15,2) NOT NULL DEFAULT 0,
    total_salary    DECIMAL(15,2) NOT NULL,
    status          ENUM('Pending Approval','Approved','Rejected')
                                  NOT NULL DEFAULT 'Pending Approval',
    deleted_at      TIMESTAMP     NULL DEFAULT NULL,
    PRIMARY KEY (payroll_id),
    UNIQUE KEY uq_payroll_user_period (user_id, period),
    CONSTRAINT fk_payroll_user FOREIGN KEY (user_id) REFERENCES users (user_id),
    CONSTRAINT ck_payroll_period CHECK (period REGEXP '^[0-9]{4}-(0[1-9]|1[0-2])$'),
    CONSTRAINT ck_payroll_nonneg CHECK (allowance >= 0 AND overtime_pay >= 0)
) ENGINE=InnoDB;

-- [Class: Approval] Keputusan Manager atas 4 jenis dokumen
--   document_id merujuk PK pada tabel sesuai document_type (relasi
--   polimorfik), sehingga tidak dipasang FK fisik; integritas dijaga
--   oleh logika aplikasi (Process 7).
CREATE TABLE approvals (
    approval_id   INT        NOT NULL AUTO_INCREMENT,
    document_type ENUM('BudgetPlan','MaterialRequest','Payroll','FinancialTransaction') NOT NULL,
    document_id   INT        NOT NULL,
    approved_by   INT        NOT NULL COMMENT 'user Manager',
    status        ENUM('Approved','Rejected') NOT NULL,
    approval_date DATE       NOT NULL,
    notes         TEXT       NULL DEFAULT NULL,
    deleted_at    TIMESTAMP  NULL DEFAULT NULL,
    PRIMARY KEY (approval_id),
    KEY idx_approval_doc (document_type, document_id),
    CONSTRAINT fk_approval_user FOREIGN KEY (approved_by) REFERENCES users (user_id),
    CONSTRAINT ck_approval_notes CHECK (status = 'Approved' OR notes IS NOT NULL)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 3. VIEW (realisasi kelas Dashboard & FinancialReport)
--    Dashboard tidak disimpan sebagai tabel; datanya hasil rekapitulasi.
-- ---------------------------------------------------------------------

-- Baris pembelian material yang sah (Expense, Approved, tidak terhapus)
CREATE VIEW v_pembelian_material AS
SELECT
    t.transaction_id,
    t.project_id,
    p.project_code,
    t.date,
    m.material_id,
    m.name  AS material_name,
    m.unit,
    t.quantity,
    t.amount
FROM financial_transactions t
JOIN materials m ON m.material_id = t.material_id
JOIN projects  p ON p.project_id  = t.project_id
WHERE t.type = 'Expense'
  AND t.status = 'Approved'
  AND t.material_id IS NOT NULL
  AND t.deleted_at IS NULL
  AND m.deleted_at IS NULL;

-- Laporan keuangan per proyek (formula SRS 3.2.2.5.2)
CREATE VIEW v_ringkasan_keuangan_proyek AS
SELECT
    p.project_id,
    p.project_code,
    p.project_name,
    b.total_cost,
    COALESCE(SUM(CASE WHEN t.type='Income'  AND t.status='Approved' THEN t.amount END),0) AS total_pemasukan,
    COALESCE(SUM(CASE WHEN t.type='Expense' AND t.status='Approved' THEN t.amount END),0) AS total_pengeluaran,
    COALESCE(SUM(CASE WHEN t.type='Income'  AND t.status='Approved' THEN t.amount END),0)
  - COALESCE(SUM(CASE WHEN t.type='Expense' AND t.status='Approved' THEN t.amount END),0) AS saldo_proyek,
    b.total_cost
  - COALESCE(SUM(CASE WHEN t.type='Expense' AND t.status='Approved' THEN t.amount END),0) AS sisa_anggaran,
    ROUND(COALESCE(SUM(CASE WHEN t.type='Expense' AND t.status='Approved' THEN t.amount END),0)
          / b.total_cost * 100, 2) AS realisasi_anggaran_persen,
    SUM(CASE WHEN t.is_over_budget = 1 AND t.status = 'Pending Approval' THEN 1 ELSE 0 END)
        AS jml_over_budget_pending
FROM projects p
JOIN budget_plans b
  ON b.project_id = p.project_id AND b.status = 'Approved' AND b.deleted_at IS NULL
LEFT JOIN financial_transactions t
  ON t.project_id = p.project_id AND t.deleted_at IS NULL
WHERE p.deleted_at IS NULL
GROUP BY p.project_id, p.project_code, p.project_name, b.total_cost;

-- ---------------------------------------------------------------------
-- 4. INSERT DATA DUMMY (DML)
-- ---------------------------------------------------------------------

-- 4.1 Roles (7 aktor sesuai UCD)
INSERT INTO roles (role_name, permissions) VALUES
('Sales',           JSON_ARRAY('customer.create','customer.read','deal.create','project.create')),
('Admin RAB',       JSON_ARRAY('project.read','material.read','budget.create','budget.submit')),
('Production Team', JSON_ARRAY('budget.read','material.read','material_request.create','production_report.create','installation.update')),
('Finance Staff',   JSON_ARRAY('project.read','budget.read','transaction.create','report.finance.read','report.finance.export')),
('HRD',             JSON_ARRAY('attendance.manage','payroll.create','payroll.submit')),
('Manager',         JSON_ARRAY('approval.read','approval.decide','project.read','dashboard.read')),
('Owner',           JSON_ARRAY('dashboard.read','dashboard.export','report.finance.read'));

-- 4.2 Users (password dummy = "password123", disimpan sebagai hash bcrypt)
INSERT INTO users (username, password, role_id) VALUES
('rina.sales',     '$2y$10$gNwZE5glFbGokgj6T7OozOyH4w16MN5W1T/JG80.mRIJ2mBoRWiNO', 1),
('dewi.rab',       '$2y$10$gNwZE5glFbGokgj6T7OozOyH4w16MN5W1T/JG80.mRIJ2mBoRWiNO', 2),
('agus.produksi',  '$2y$10$gNwZE5glFbGokgj6T7OozOyH4w16MN5W1T/JG80.mRIJ2mBoRWiNO', 3),
('joko.produksi',  '$2y$10$gNwZE5glFbGokgj6T7OozOyH4w16MN5W1T/JG80.mRIJ2mBoRWiNO', 3),
('sari.finance',   '$2y$10$gNwZE5glFbGokgj6T7OozOyH4w16MN5W1T/JG80.mRIJ2mBoRWiNO', 4),
('maya.hrd',       '$2y$10$gNwZE5glFbGokgj6T7OozOyH4w16MN5W1T/JG80.mRIJ2mBoRWiNO', 5),
('hendra.manager', '$2y$10$gNwZE5glFbGokgj6T7OozOyH4w16MN5W1T/JG80.mRIJ2mBoRWiNO', 6),
('kurnia.owner',   '$2y$10$gNwZE5glFbGokgj6T7OozOyH4w16MN5W1T/JG80.mRIJ2mBoRWiNO', 7);

-- 4.3 Customers & Deals
INSERT INTO customers (name, phone, email, address) VALUES
('Budi Santoso',  '081234567890', 'budi.santoso@mail.com', 'Jl. Sudirman No. 10, Jakarta'),
('Siti Aminah',   '085712345678', 'siti.aminah@mail.com',  'Perumahan Indah Blok C, Bogor'),
('Rudi Hartono',  '081398765432', 'rudi.hartono@mail.com', 'Jl. Pajajaran No. 45, Bogor');

INSERT INTO deals (customer_id, deal_date, project_type, status) VALUES
(1, '2026-07-28', 'Custom Furniture', 'Closed'),
(2, '2026-09-10', 'Desain Interior',  'Active'),
(3, '2026-10-01', 'Custom Furniture', 'Active');

-- 4.4 Projects (project_code: nomor urut direset tiap bulan, SRS 3.2.2.1.2)
INSERT INTO projects (project_code, project_name, customer_id, deal_id, start_date, end_date, status) VALUES
('PRJ-202608-0001', 'Meja Makan Jati Custom', 1, 1, '2026-08-01', '2026-09-05', 'Completed'),
('PRJ-202609-0001', 'Kitchen Set Minimalis',  2, 2, '2026-09-15', '2026-11-30', 'In Production'),
('PRJ-202610-0001', 'Lemari Pakaian Sliding', 3, 3, '2026-10-05', '2026-12-15', 'In Production');

-- 4.5 Budget plans (RAB). budget_id 3 = RAB proyek 3 versi awal (ditolak)
INSERT INTO budget_plans (project_id, material_cost, labor_cost, status, created_at) VALUES
(1, 15000000.00,  5000000.00, 'Approved', '2026-07-29 10:00:00'),
(2, 30000000.00, 10000000.00, 'Approved', '2026-09-11 10:00:00'),
(3, 20000000.00,  8000000.00, 'Rejected', '2026-10-01 14:00:00'),
(3, 18000000.00,  7000000.00, 'Approved', '2026-10-03 09:00:00');

-- 4.6 Materials (master + stok gudang saat ini)
INSERT INTO materials (name, unit, price, stock) VALUES
('Kayu Jati Grade A',        'batang', 750000.00, 20),   -- 1
('Multiplek 18 mm',          'lembar', 300000.00, 40),   -- 2
('HPL Motif Kayu',           'lembar', 250000.00, 35),   -- 3
('Engsel Sendok Hidrolik',   'pcs',     25000.00, 200),  -- 4
('Rel Laci Double Track',    'set',    100000.00, 60),   -- 5
('Cat Melamine Finishing',   'liter',  125000.00, 50),   -- 6
('Lem Kayu PVAc',            'kg',      50000.00, 80),   -- 7
('Sekrup & Paku Campur',     'box',     50000.00, 100),  -- 8
('Lampu LED Strip Kabinet',  'meter',   60000.00, 50),   -- 9
('Kaca Tempered 5 mm',       'lembar', 350000.00, 15),   -- 10
('Handle Kabinet Aluminium', 'pcs',     50000.00, 150);  -- 11

-- 4.7 Material requests
INSERT INTO material_requests (project_id, budget_id, material_id, requested_by, request_date, quantity, status) VALUES
(2, 2,  2, 3, '2026-09-15', 25, 'Approved'),
(2, 2,  3, 3, '2026-09-15', 18, 'Approved'),
(3, 4,  2, 4, '2026-10-06', 15, 'Approved'),
(3, 4, 10, 4, '2026-10-29', 20, 'Cancelled'),         -- quantity > stock (15)
(2, 2,  9, 3, '2026-11-02', 10, 'Pending Approval');

-- 4.8 Financial transactions (Agustus - Oktober 2026)
--     Kolom material_id & quantity diisi untuk Expense pembelian material.
--     amount = quantity x price referensi.
INSERT INTO financial_transactions
    (project_id, material_id, quantity, date, type, amount, description, status, is_over_budget, created_by) VALUES
-- Proyek 1: PRJ-202608-0001 (RAB Rp 20.000.000)
(1, NULL, NULL, '2026-08-02', 'Income',  10000000.00, 'DP Proyek 1 (50%)',                         'Approved', 0, 5),
(1,    1,   10, '2026-08-05', 'Expense',  7500000.00, 'Beli Kayu Jati Grade A',                    'Approved', 0, 5),
(1,    6,   20, '2026-08-10', 'Expense',  2500000.00, 'Beli Cat Melamine Finishing',               'Approved', 0, 5),
(1, NULL, NULL, '2026-08-15', 'Expense',  2000000.00, 'Upah Tukang Minggu 1',                      'Approved', 0, 5),
(1, NULL, NULL, '2026-08-20', 'Expense',  3000000.00, 'Upah Tukang Minggu 2',                      'Approved', 0, 5),
(1, NULL, NULL, '2026-08-25', 'Income',  10000000.00, 'Pelunasan Proyek 1',                        'Approved', 0, 5),
(1, NULL, NULL, '2026-09-01', 'Expense',  1500000.00, 'Pengiriman & Instalasi',                    'Approved', 0, 5),
(1,    8,   10, '2026-09-10', 'Expense',   500000.00, 'Beli Sekrup & Paku Campur',                 'Approved', 0, 5),
-- Proyek 2: PRJ-202609-0001 (RAB Rp 40.000.000)
(2, NULL, NULL, '2026-09-15', 'Income',  20000000.00, 'DP Proyek 2 (50%)',                         'Approved', 0, 5),
(2,    2,   25, '2026-09-16', 'Expense',  7500000.00, 'Beli Multiplek 18 mm',                      'Approved', 0, 5),
(2,    3,   18, '2026-09-16', 'Expense',  4500000.00, 'Beli HPL Motif Kayu',                       'Approved', 0, 5),
(2, NULL, NULL, '2026-09-18', 'Expense',   800000.00, 'Sewa Scaffolding',                          'Approved', 0, 5),
(2,    4,  100, '2026-09-20', 'Expense',  2500000.00, 'Beli Engsel Sendok Hidrolik',               'Approved', 0, 5),
(2,    5,   15, '2026-09-20', 'Expense',  1500000.00, 'Beli Rel Laci Double Track',                'Approved', 0, 5),
(1, NULL, NULL, '2026-09-22', 'Expense',  1000000.00, 'Maintenance tools',                         'Approved', 0, 5),
(2, NULL, NULL, '2026-09-25', 'Expense',  3000000.00, 'Upah Tukang Minggu 1',                      'Approved', 0, 5),
(2, NULL, NULL, '2026-09-30', 'Expense',   500000.00, 'Konsumsi Tukang',                           'Approved', 0, 5),
(2, NULL, NULL, '2026-10-01', 'Expense',  3500000.00, 'Upah Tukang Minggu 2',                      'Approved', 0, 5),
-- Proyek 3: PRJ-202610-0001 (RAB Rp 25.000.000) dimulai Oktober
(3, NULL, NULL, '2026-10-05', 'Income',  12500000.00, 'DP Proyek 3 (50%)',                         'Approved', 0, 5),
(2,   11,   30, '2026-10-05', 'Expense',  1500000.00, 'Beli Handle Kabinet Aluminium',             'Approved', 0, 5),
(3,    2,   15, '2026-10-07', 'Expense',  4500000.00, 'Beli Multiplek 18 mm',                      'Approved', 0, 5),
(3,    3,   12, '2026-10-07', 'Expense',  3000000.00, 'Beli HPL Motif Kayu',                       'Approved', 0, 5),
(2,    2,    5, '2026-10-08', 'Expense',  1500000.00, 'Beli Multiplek 18 mm (tambahan)',           'Approved', 0, 5),
(3,    1,    2, '2026-10-09', 'Expense',  1500000.00, 'Beli Kayu Jati Grade A (rangka)',           'Approved', 0, 5),
(2, NULL, NULL, '2026-10-10', 'Expense',  2000000.00, 'Sewa Mesin Profil',                         'Approved', 0, 5),
(2,    9,   10, '2026-10-12', 'Expense',   600000.00, 'Beli Lampu LED Strip Kabinet',              'Approved', 0, 5),
(3,    4,   40, '2026-10-14', 'Expense',  1000000.00, 'Beli Engsel Sendok Hidrolik',               'Approved', 0, 5),
(2, NULL, NULL, '2026-10-15', 'Income',   5000000.00, 'Termin 2 Proyek 2',                         'Approved', 0, 5),
(3, NULL, NULL, '2026-10-16', 'Expense',  2500000.00, 'Upah Tukang Minggu 1',                      'Approved', 0, 5),
(2,    7,   30, '2026-10-18', 'Expense',  1500000.00, 'Beli Lem Kayu PVAc',                        'Approved', 0, 5),
(2, NULL, NULL, '2026-10-20', 'Expense',  2000000.00, 'Upah Tukang Minggu 3',                      'Approved', 0, 5),
(2,   10,    2, '2026-10-20', 'Expense',   700000.00, 'Beli Kaca Tempered 5 mm',                   'Approved', 0, 5),
(3,    7,   20, '2026-10-21', 'Expense',  1000000.00, 'Beli Lem Kayu PVAc',                        'Approved', 0, 5),
(2, NULL, NULL, '2026-10-22', 'Expense',   500000.00, 'Bensin Kendaraan Operasional',              'Approved', 0, 5),
(3, NULL, NULL, '2026-10-23', 'Expense',  2500000.00, 'Upah Tukang Minggu 2',                      'Approved', 0, 5),
(2, NULL, NULL, '2026-10-25', 'Expense',  1000000.00, 'Servis Gergaji Mesin',                      'Approved', 0, 5),
(2,    8,    5, '2026-10-26', 'Expense',   250000.00, 'Beli Sekrup & Paku Campur',                 'Approved', 0, 5),
(3,    8,    6, '2026-10-27', 'Expense',   300000.00, 'Beli Sekrup & Paku Campur',                 'Approved', 0, 5),
(2, NULL, NULL, '2026-10-28', 'Expense',  2500000.00, 'Upah Tukang Minggu 4',                      'Approved', 0, 5),
(3,    6,   10, '2026-10-28', 'Expense',  1250000.00, 'Beli Cat Melamine Finishing',               'Approved', 0, 5),
(1, NULL, NULL, '2026-10-29', 'Expense',   300000.00, 'Biaya Tak Terduga Proyek 1 (garansi)',      'Approved', 0, 5),
(1,    6,    3, '2026-10-30', 'Expense',   375000.00, 'Beli Cat Melamine (pengecatan ulang garansi)','Approved', 0, 5),
(2, NULL, NULL, '2026-10-30', 'Income',   5000000.00, 'Termin 3 Proyek 2',                         'Approved', 0, 5),
(3, NULL, NULL, '2026-10-30', 'Expense',  2500000.00, 'Upah Tukang Minggu 3',                      'Approved', 0, 5),
(2, NULL, NULL, '2026-10-31', 'Expense',  1000000.00, 'Pembersihan Gudang',                        'Approved', 0, 5),
-- Contoh Over Budget: pengeluaran tercatat proyek 1 = 18.675.000; +2.000.000 > 20.000.000
(1, NULL, NULL, '2026-10-31', 'Expense',  2000000.00, 'Penggantian Daun Meja (komplain pelanggan)','Pending Approval', 1, 5);

-- 4.9 Production reports & installations
INSERT INTO production_reports (project_id, report_date, progress_percent, documentation) VALUES
(1, '2026-08-10',  30, 'uploads/production/PRJ-202608-0001_20260810_01.jpg'),
(1, '2026-08-20',  70, 'uploads/production/PRJ-202608-0001_20260820_01.jpg'),
(1, '2026-08-28', 100, 'uploads/production/PRJ-202608-0001_20260828_01.jpg'),
(2, '2026-09-25',  20, 'uploads/production/PRJ-202609-0001_20260925_01.jpg'),
(2, '2026-10-10',  45, 'uploads/production/PRJ-202609-0001_20261010_01.jpg'),
(2, '2026-10-31',  65, 'uploads/production/PRJ-202609-0001_20261031_01.jpg'),
(3, '2026-10-16',  15, 'uploads/production/PRJ-202610-0001_20261016_01.jpg'),
(3, '2026-10-30',  40, 'uploads/production/PRJ-202610-0001_20261030_01.jpg');

INSERT INTO installations (project_id, scheduled_date, address, status) VALUES
(1, '2026-09-01', 'Jl. Sudirman No. 10, Jakarta',   'Done'),
(2, '2026-11-28', 'Perumahan Indah Blok C, Bogor',  'Scheduled'),
(3, '2026-12-10', 'Jl. Pajajaran No. 45, Bogor',    'Scheduled');

-- 4.10 Attendances (sampel minggu terakhir Oktober 2026)
INSERT INTO attendances (user_id, date, check_in, check_out, status) VALUES
(3, '2026-10-26', '07:55:00', '17:05:00', 'Present'),
(3, '2026-10-27', '08:20:00', '17:00:00', 'Late'),
(3, '2026-10-28', '07:50:00', '19:00:00', 'Present'),
(4, '2026-10-26', '07:58:00', '17:00:00', 'Present'),
(4, '2026-10-27', NULL,       NULL,       'Sick'),
(4, '2026-10-28', '07:45:00', '17:10:00', 'Present'),
(5, '2026-10-26', '08:00:00', '16:30:00', 'Present'),
(5, '2026-10-27', NULL,       NULL,       'Permit');

-- 4.11 Payrolls periode 2026-10 (total = basic + allowance + overtime_pay)
--      overtime_pay = overtime_hours x basic_salary / 173 (dibulatkan)
INSERT INTO payrolls (user_id, period, basic_salary, allowance, attendance_days, overtime_hours, overtime_pay, total_salary, status) VALUES
(3, '2026-10', 4500000.00, 500000.00, 26, 10.00, 260116.00, 5260116.00, 'Approved'),
(4, '2026-10', 4500000.00, 500000.00, 25,  4.00, 104046.00, 5104046.00, 'Approved'),
(5, '2026-10', 5500000.00, 750000.00, 25,  0.00,      0.00, 6250000.00, 'Approved'),
(1, '2026-10', 4800000.00, 600000.00, 26,  0.00,      0.00, 5400000.00, 'Pending Approval');

-- 4.12 Approvals (keputusan Manager, user_id 7)
INSERT INTO approvals (document_type, document_id, approved_by, status, approval_date, notes) VALUES
('BudgetPlan',      1, 7, 'Approved', '2026-07-30', NULL),
('BudgetPlan',      2, 7, 'Approved', '2026-09-12', NULL),
('BudgetPlan',      3, 7, 'Rejected', '2026-10-02', 'Biaya material terlalu tinggi, revisi spesifikasi HPL'),
('BudgetPlan',      4, 7, 'Approved', '2026-10-04', NULL),
('MaterialRequest', 1, 7, 'Approved', '2026-09-15', NULL),
('MaterialRequest', 2, 7, 'Approved', '2026-09-15', NULL),
('MaterialRequest', 3, 7, 'Approved', '2026-10-06', NULL),
('Payroll',         1, 7, 'Approved', '2026-11-01', NULL),
('Payroll',         2, 7, 'Approved', '2026-11-01', NULL),
('Payroll',         3, 7, 'Approved', '2026-11-01', NULL);

-- ---------------------------------------------------------------------
-- 5. QUERY SQL DASAR (SELECT, FROM, WHERE)
-- ---------------------------------------------------------------------
-- Query 5.1: Semua transaksi pengeluaran (Expense) bulan Oktober 2026
SELECT transaction_id, date, amount, description
FROM financial_transactions
WHERE type = 'Expense'
  AND date BETWEEN '2026-10-01' AND '2026-10-31'
  AND deleted_at IS NULL;

-- Query 5.2: Proyek yang sedang berjalan beserta nama customer
SELECT p.project_code, p.project_name, c.name AS customer_name, p.start_date
FROM projects p
JOIN customers c ON p.customer_id = c.customer_id
WHERE p.status = 'In Production'
  AND p.deleted_at IS NULL;

-- ---------------------------------------------------------------------
-- 6. QUERY SQL ANALITIK (GROUP BY & HAVING)
--    Hanya transaksi berstatus Approved yang dihitung (SRS 3.2.2.5.2)
-- ---------------------------------------------------------------------
-- Query 6.1: Total pemasukan, pengeluaran, dan laba per bulan
SELECT
    DATE_FORMAT(date, '%Y-%m') AS periode_bulan,
    SUM(CASE WHEN type = 'Income'  THEN amount ELSE 0 END) AS total_pemasukan,
    SUM(CASE WHEN type = 'Expense' THEN amount ELSE 0 END) AS total_pengeluaran,
    SUM(CASE WHEN type = 'Income'  THEN amount ELSE 0 END)
  - SUM(CASE WHEN type = 'Expense' THEN amount ELSE 0 END) AS laba_bersih
FROM financial_transactions
WHERE status = 'Approved' AND deleted_at IS NULL
GROUP BY DATE_FORMAT(date, '%Y-%m')
ORDER BY periode_bulan;

-- Query 6.2: Proyek dengan total pengeluaran > Rp 5.000.000
SELECT p.project_code, p.project_name, SUM(t.amount) AS total_pengeluaran
FROM financial_transactions t
JOIN projects p ON t.project_id = p.project_id
WHERE t.type = 'Expense' AND t.status = 'Approved' AND t.deleted_at IS NULL
GROUP BY p.project_code, p.project_name
HAVING SUM(t.amount) > 5000000
ORDER BY total_pengeluaran DESC;

-- Query 6.3: Kinerja proyek (profit > 0)
SELECT
    p.project_code,
    p.project_name,
    SUM(CASE WHEN t.type = 'Income'  THEN t.amount ELSE 0 END) AS pendapatan,
    SUM(CASE WHEN t.type = 'Expense' THEN t.amount ELSE 0 END) AS biaya,
    SUM(CASE WHEN t.type = 'Income'  THEN t.amount ELSE 0 END)
  - SUM(CASE WHEN t.type = 'Expense' THEN t.amount ELSE 0 END) AS profit
FROM projects p
JOIN financial_transactions t ON p.project_id = t.project_id
WHERE t.status = 'Approved' AND t.deleted_at IS NULL
GROUP BY p.project_code, p.project_name
HAVING profit > 0;

-- ---------------------------------------------------------------------
-- 7. QUERY DASHBOARD OWNER (dipakai UI-02_DashboardOwner)
--    Usulan ID query untuk Bab 3.4: Q-KF08-01 s.d. Q-KF08-04.
--    Parameter (?) diisi dari filter di layar:
--      :tgl_awal, :tgl_akhir  <- cmbPeriode
--      :project_id (NULL = Semua Proyek) <- cmbProyek
--      :top_n                 <- cmbTopN
--    Di bawah ini contoh dengan nilai default layar:
--      Periode 2026-08-01 s.d. 2026-10-31, Semua Proyek, Top 5.
-- ---------------------------------------------------------------------
SET @tgl_awal   = '2026-08-01';
SET @tgl_akhir  = '2026-10-31';
SET @project_id = NULL;
SET @top_n      = 5;

-- Q-KF08-01: Kartu KPI (Total Pemasukan, Pengeluaran, Saldo, Proyek Aktif,
--            jumlah transaksi Over Budget yang menunggu approval)
SELECT
    COALESCE(SUM(CASE WHEN t.type='Income'  AND t.status='Approved' THEN t.amount END),0) AS total_pemasukan,
    COALESCE(SUM(CASE WHEN t.type='Expense' AND t.status='Approved' THEN t.amount END),0) AS total_pengeluaran,
    COALESCE(SUM(CASE WHEN t.type='Income'  AND t.status='Approved' THEN t.amount END),0)
  - COALESCE(SUM(CASE WHEN t.type='Expense' AND t.status='Approved' THEN t.amount END),0) AS saldo,
    SUM(CASE WHEN t.is_over_budget=1 AND t.status='Pending Approval' THEN 1 ELSE 0 END)    AS over_budget_pending,
    (SELECT COUNT(*) FROM projects
      WHERE status IN ('In Production','Installation') AND deleted_at IS NULL
        AND (@project_id IS NULL OR project_id = @project_id))                             AS proyek_aktif
FROM financial_transactions t
WHERE t.deleted_at IS NULL
  AND t.date BETWEEN @tgl_awal AND @tgl_akhir
  AND (@project_id IS NULL OR t.project_id = @project_id);

-- Q-KF08-02: Barang Paling Banyak Dibeli (grafik utama, chartBarang)
--   Metrik utama  : frekuensi_beli = COUNT(transaksi pembelian)
--   Tie-breaker   : total_nominal (Rp) terbesar, lalu nama material
--   Toggle Nominal: ORDER BY total_nominal DESC, frekuensi_beli DESC
--   LIMIT :top_n dipakai untuk mode Bar. Untuk mode Pie query dijalankan
--   tanpa LIMIT; aplikasi mengambil N teratas dan menjumlahkan sisanya
--   menjadi irisan "Lainnya".
--   (MySQL 8: LIMIT harus literal/placeholder prepared statement;
--    di Laravel: ->limit($topN))
SELECT
    material_id,
    material_name,
    unit,
    COUNT(*)      AS frekuensi_beli,
    SUM(quantity) AS total_qty,
    SUM(amount)   AS total_nominal
FROM v_pembelian_material
WHERE date BETWEEN @tgl_awal AND @tgl_akhir
  AND (@project_id IS NULL OR project_id = @project_id)
GROUP BY material_id, material_name, unit
ORDER BY frekuensi_beli DESC, total_nominal DESC, material_name ASC
LIMIT 5;

-- Q-KF08-03: Progres proyek terbaru (panel Progres Proyek)
--   progress = progress_percent pada laporan dengan report_date terbaru
SELECT p.project_code, p.project_name, p.status, r.progress_percent, r.report_date
FROM projects p
JOIN production_reports r ON r.project_id = p.project_id
WHERE p.deleted_at IS NULL AND r.deleted_at IS NULL
  AND (@project_id IS NULL OR p.project_id = @project_id)
  AND r.report_date = (SELECT MAX(r2.report_date) FROM production_reports r2
                       WHERE r2.project_id = p.project_id AND r2.deleted_at IS NULL)
ORDER BY p.project_code;

-- Q-KF08-04: Ringkasan keuangan per proyek (untuk ekspor laporan)
SELECT * FROM v_ringkasan_keuangan_proyek
WHERE (@project_id IS NULL OR project_id = @project_id)
ORDER BY project_code;

-- =====================================================================
-- END OF FILE
-- =====================================================================
