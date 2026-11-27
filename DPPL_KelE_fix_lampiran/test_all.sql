-- uji query DPPL Kelompok E (MySQL 8.4), skema mengikuti Bab 3.7
CREATE DATABASE t; USE t;
CREATE TABLE customers (customer_id INT AUTO_INCREMENT PRIMARY KEY, name VARCHAR(100) NOT NULL, phone VARCHAR(15) NOT NULL, email VARCHAR(100) NOT NULL, address TEXT NOT NULL, deleted_at TIMESTAMP NULL);
CREATE TABLE deals (deal_id INT AUTO_INCREMENT PRIMARY KEY, customer_id INT NOT NULL, deal_date DATE NOT NULL, project_type VARCHAR(50) NOT NULL, status ENUM('Active','Closed') NOT NULL DEFAULT 'Active', deleted_at TIMESTAMP NULL, FOREIGN KEY (customer_id) REFERENCES customers(customer_id));
CREATE TABLE projects (project_id INT AUTO_INCREMENT PRIMARY KEY, project_code VARCHAR(20) UNIQUE NOT NULL, project_name VARCHAR(100) NOT NULL, customer_id INT NOT NULL, deal_id INT NOT NULL, start_date DATE NOT NULL, end_date DATE NOT NULL, status ENUM('Planning','In Production','Installation','Completed') NOT NULL DEFAULT 'Planning', deleted_at TIMESTAMP NULL, FOREIGN KEY (customer_id) REFERENCES customers(customer_id), FOREIGN KEY (deal_id) REFERENCES deals(deal_id));
CREATE TABLE budget_plans (budget_id INT AUTO_INCREMENT PRIMARY KEY, project_id INT NOT NULL, material_cost DECIMAL(15,2) NOT NULL, labor_cost DECIMAL(15,2) NOT NULL, total_cost DECIMAL(15,2) AS (material_cost + labor_cost) STORED, status ENUM('Draft','Pending Approval','Approved','Rejected') NOT NULL DEFAULT 'Draft', created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, deleted_at TIMESTAMP NULL, FOREIGN KEY (project_id) REFERENCES projects(project_id));
CREATE TABLE materials (material_id INT AUTO_INCREMENT PRIMARY KEY, name VARCHAR(100) UNIQUE NOT NULL, unit VARCHAR(20) NOT NULL, price DECIMAL(15,2) NOT NULL, stock INT NOT NULL DEFAULT 0, deleted_at TIMESTAMP NULL);
CREATE TABLE financial_transactions (transaction_id INT AUTO_INCREMENT PRIMARY KEY, project_id INT NOT NULL, material_id INT NULL, quantity INT NULL, date DATE NOT NULL, type ENUM('Income','Expense') NOT NULL, amount DECIMAL(15,2) NOT NULL, description TEXT NOT NULL, status ENUM('Approved','Pending Approval','Rejected') NOT NULL DEFAULT 'Approved', is_over_budget TINYINT(1) NOT NULL DEFAULT 0, created_by INT NULL, deleted_at TIMESTAMP NULL, FOREIGN KEY (project_id) REFERENCES projects(project_id), FOREIGN KEY (material_id) REFERENCES materials(material_id));
CREATE TABLE production_reports (report_id INT AUTO_INCREMENT PRIMARY KEY, project_id INT NOT NULL, report_date DATE NOT NULL, progress_percent TINYINT NOT NULL, documentation VARCHAR(255) NOT NULL, deleted_at TIMESTAMP NULL, FOREIGN KEY (project_id) REFERENCES projects(project_id));
INSERT INTO customers (name,phone,email,address) VALUES ('Siti Aminah','085712345678','siti@mail.com','Bogor'),('Rudi Hartono','081298765432','rudi@mail.com','Bogor');
INSERT INTO deals (customer_id,deal_date,project_type) VALUES (1,'2026-09-01','Kitchen Set'),(2,'2026-10-01','Lemari');
INSERT INTO projects (project_code,project_name,customer_id,deal_id,start_date,end_date,status) VALUES ('PRJ-202609-0001','Kitchen Set Minimalis',1,1,'2026-09-15','2026-12-15','In Production'),('PRJ-202610-0001','Lemari Pakaian Sliding',2,2,'2026-10-05','2026-12-30','In Production');
INSERT INTO budget_plans (project_id,material_cost,labor_cost,status) VALUES (1,30000000,10000000,'Approved'),(2,15000000,5000000,'Approved');
INSERT INTO materials (name,unit,price,stock) VALUES ('Multiplek 18 mm','lembar',300000,100),('Cat Melamine Finishing','liter',125000,50),('Sekrup & Paku Campur','box',50000,80);
INSERT INTO financial_transactions (project_id,material_id,quantity,date,type,amount,description,status,is_over_budget,created_by) VALUES
(1,NULL,NULL,'2026-09-15','Income',20000000,'DP Proyek','Approved',0,1),
(1,1,15,'2026-09-16','Expense',4500000,'Beli multiplek','Approved',0,1),
(1,1,15,'2026-10-02','Expense',4500000,'Beli multiplek','Approved',0,1),
(2,1,15,'2026-10-06','Expense',4500000,'Beli multiplek','Approved',0,1),
(1,2,11,'2026-09-20','Expense',1375000,'Beli cat','Approved',0,1),
(2,3,7,'2026-10-10','Expense',350000,'Beli sekrup','Approved',0,1),
(1,NULL,NULL,'2026-10-20','Expense',2000000,'Upah tukang','Approved',0,1),
(2,2,40,'2026-10-25','Expense',5000000,'Beli cat (over budget)','Pending Approval',1,1);
INSERT INTO production_reports (project_id,report_date,progress_percent,documentation) VALUES (1,'2026-10-20',40,'a.jpg'),(1,'2026-11-10',65,'b.jpg'),(2,'2026-11-05',40,'c.jpg');
SET @pid=1, @tgl_awal='2026-08-01', @tgl_akhir='2026-10-31', @project_id=NULL, @top_n=5;
-- QUERIES (diisi build)

SELECT 'Q-KF01' AS q;
SELECT p.project_id, p.project_code, p.project_name
FROM projects p
JOIN budget_plans b ON b.project_id = p.project_id
WHERE b.status = 'Approved'
  AND b.deleted_at IS NULL
  AND p.deleted_at IS NULL
ORDER BY p.project_code;

SELECT 'Q-KF02' AS q;
SELECT budget_id, total_cost
FROM budget_plans
WHERE project_id = @pid
  AND status = 'Approved'
  AND deleted_at IS NULL
ORDER BY created_at DESC, budget_id DESC
LIMIT 1;

SELECT 'Q-KF03' AS q;
SELECT budget_id, total_cost
FROM budget_plans
WHERE project_id = @pid
  AND status = 'Approved'
  AND deleted_at IS NULL
ORDER BY created_at DESC, budget_id DESC
LIMIT 1
FOR UPDATE;

SELECT COALESCE(SUM(amount), 0) AS pengeluaran_tercatat
FROM financial_transactions
WHERE project_id = @pid
  AND type = 'Expense'
  AND status IN ('Approved', 'Pending Approval')
  AND deleted_at IS NULL;

SELECT 'Q-KF04' AS q;
INSERT INTO financial_transactions (
    project_id, material_id, quantity, date, type,
    amount, description, status, is_over_budget, created_by
)
VALUES (1, 1, 5, '2026-10-28', 'Expense', 1500000, 'Beli multiplek tambahan', 'Approved', 0, 1);

SELECT 'Q-KF05' AS q;
SELECT type, SUM(amount) AS total
FROM financial_transactions
WHERE project_id = @pid
  AND status = 'Approved'
  AND deleted_at IS NULL
  AND date BETWEEN @tgl_awal AND @tgl_akhir
GROUP BY type;

SELECT 'Q-KF06' AS q;
SELECT transaction_id, date, type, material_id, quantity,
       amount, description, status, is_over_budget
FROM financial_transactions
WHERE project_id = @pid
  AND deleted_at IS NULL
  AND date BETWEEN @tgl_awal AND @tgl_akhir
ORDER BY date, transaction_id;

SELECT 'Q-KF07' AS q;
SELECT m.material_id,
       m.name AS material_name,
       m.unit,
       COUNT(*) AS frekuensi_beli,
       SUM(ft.quantity) AS total_qty,
       SUM(ft.amount) AS total_nominal
FROM financial_transactions ft
JOIN materials m ON m.material_id = ft.material_id
WHERE ft.type = 'Expense'
  AND ft.status = 'Approved'
  AND ft.deleted_at IS NULL
  AND m.deleted_at IS NULL
  AND ft.date BETWEEN @tgl_awal AND @tgl_akhir
GROUP BY m.material_id, m.name, m.unit
ORDER BY frekuensi_beli DESC, total_nominal DESC, material_name
LIMIT 5;

SELECT 'Q-KF08-01' AS q;
SELECT
  COALESCE(SUM(CASE WHEN ft.type = 'Income' AND ft.status = 'Approved'
                    THEN ft.amount END), 0) AS total_pemasukan,
  COALESCE(SUM(CASE WHEN ft.type = 'Expense' AND ft.status = 'Approved'
                    THEN ft.amount END), 0) AS total_pengeluaran,
  COALESCE(SUM(CASE WHEN ft.type = 'Income' AND ft.status = 'Approved'
                    THEN ft.amount END), 0)
  - COALESCE(SUM(CASE WHEN ft.type = 'Expense' AND ft.status = 'Approved'
                    THEN ft.amount END), 0) AS saldo,
  SUM(ft.status = 'Pending Approval' AND ft.is_over_budget = 1)
                                            AS over_budget_pending,
  (SELECT COUNT(*) FROM projects p
    WHERE p.deleted_at IS NULL
      AND p.status IN ('In Production', 'Installation')
      AND (@project_id IS NULL OR p.project_id = @project_id))
                                            AS proyek_aktif,
  (SELECT COUNT(*) FROM projects p
    WHERE p.deleted_at IS NULL
      AND (@project_id IS NULL OR p.project_id = @project_id))
                                            AS total_proyek
FROM financial_transactions ft
WHERE ft.deleted_at IS NULL
  AND ft.date BETWEEN @tgl_awal AND @tgl_akhir
  AND (@project_id IS NULL OR ft.project_id = @project_id);
SET @project_id=1;
SELECT
  COALESCE(SUM(CASE WHEN ft.type = 'Income' AND ft.status = 'Approved'
                    THEN ft.amount END), 0) AS total_pemasukan,
  COALESCE(SUM(CASE WHEN ft.type = 'Expense' AND ft.status = 'Approved'
                    THEN ft.amount END), 0) AS total_pengeluaran,
  COALESCE(SUM(CASE WHEN ft.type = 'Income' AND ft.status = 'Approved'
                    THEN ft.amount END), 0)
  - COALESCE(SUM(CASE WHEN ft.type = 'Expense' AND ft.status = 'Approved'
                    THEN ft.amount END), 0) AS saldo,
  SUM(ft.status = 'Pending Approval' AND ft.is_over_budget = 1)
                                            AS over_budget_pending,
  (SELECT COUNT(*) FROM projects p
    WHERE p.deleted_at IS NULL
      AND p.status IN ('In Production', 'Installation')
      AND (@project_id IS NULL OR p.project_id = @project_id))
                                            AS proyek_aktif,
  (SELECT COUNT(*) FROM projects p
    WHERE p.deleted_at IS NULL
      AND (@project_id IS NULL OR p.project_id = @project_id))
                                            AS total_proyek
FROM financial_transactions ft
WHERE ft.deleted_at IS NULL
  AND ft.date BETWEEN @tgl_awal AND @tgl_akhir
  AND (@project_id IS NULL OR ft.project_id = @project_id);
SET @project_id=NULL;

SELECT 'Q-KF08-02' AS q;
CREATE OR REPLACE VIEW v_pembelian_material AS
SELECT ft.transaction_id, ft.project_id, ft.date,
       ft.quantity, ft.amount,
       m.material_id, m.name AS material_name, m.unit
FROM financial_transactions ft
JOIN materials m ON m.material_id = ft.material_id
JOIN projects p ON p.project_id = ft.project_id
WHERE ft.type = 'Expense'
  AND ft.status = 'Approved'
  AND ft.deleted_at IS NULL
  AND m.deleted_at IS NULL
  AND p.deleted_at IS NULL;

SELECT material_id, material_name, unit,
       COUNT(*) AS frekuensi_beli,
       SUM(quantity) AS total_qty,
       SUM(amount) AS total_nominal
FROM v_pembelian_material
WHERE date BETWEEN @tgl_awal AND @tgl_akhir
  AND (@project_id IS NULL OR project_id = @project_id)
GROUP BY material_id, material_name, unit
ORDER BY frekuensi_beli DESC, total_nominal DESC, material_name;

SELECT 'Q-KF08-03' AS q;
SELECT p.project_id, p.project_code, p.project_name,
       c.name AS customer_name, p.status,
       pr.progress_percent, pr.report_date
FROM projects p
JOIN customers c ON c.customer_id = p.customer_id
JOIN production_reports pr ON pr.project_id = p.project_id
WHERE p.deleted_at IS NULL
  AND pr.deleted_at IS NULL
  AND (@project_id IS NULL OR p.project_id = @project_id)
  AND pr.report_date = (
        SELECT MAX(pr2.report_date)
        FROM production_reports pr2
        WHERE pr2.project_id = p.project_id
          AND pr2.deleted_at IS NULL)
ORDER BY pr.report_date DESC;

SELECT 'Q-KF08-04' AS q;
CREATE OR REPLACE VIEW v_ringkasan_keuangan_proyek AS
SELECT p.project_id, p.project_code, p.project_name,
       b.total_cost,
       COALESCE(SUM(CASE WHEN ft.type = 'Income'
                THEN ft.amount END), 0) AS total_pemasukan,
       COALESCE(SUM(CASE WHEN ft.type = 'Expense'
                THEN ft.amount END), 0) AS total_pengeluaran
FROM projects p
JOIN budget_plans b ON b.project_id = p.project_id
     AND b.status = 'Approved' AND b.deleted_at IS NULL
LEFT JOIN financial_transactions ft ON ft.project_id = p.project_id
     AND ft.status = 'Approved' AND ft.deleted_at IS NULL
WHERE p.deleted_at IS NULL
GROUP BY p.project_id, p.project_code, p.project_name, b.total_cost;

SELECT project_code, project_name, total_cost,
       total_pemasukan, total_pengeluaran,
       total_pemasukan - total_pengeluaran AS saldo_proyek,
       total_cost - total_pengeluaran AS sisa_anggaran,
       ROUND(total_pengeluaran / NULLIF(total_cost, 0) * 100, 2)
                                         AS realisasi_anggaran
FROM v_ringkasan_keuangan_proyek
WHERE (@project_id IS NULL OR project_id = @project_id)
ORDER BY project_code;

SELECT 'Q-KF09' AS q;
SELECT material_id, name, unit
FROM materials
WHERE deleted_at IS NULL
ORDER BY name;
