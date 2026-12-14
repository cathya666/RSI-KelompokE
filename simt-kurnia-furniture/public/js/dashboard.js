// public/js/dashboard.js
let chartInstance = null;
let currentData = [];
let chartType = 'bar'; // bar | pie
let metric = 'frekuensi'; // frekuensi | nominal

const defaultFilter = () => {
  const end = new Date();
  const start = new Date(); start.setMonth(start.getMonth() - 2);
  document.getElementById('tglAwal').value = start.toISOString().slice(0,10);
  document.getElementById('tglAkhir').value = end.toISOString().slice(0,10);
};

async function loadDashboard() {
  const tglAwal   = document.getElementById('tglAwal').value;
  const tglAkhir  = document.getElementById('tglAkhir').value;
  const projectId = document.getElementById('cmbProyek').value;
  const topN      = document.getElementById('cmbTopN').value;

  const data = await apiFetch(`dashboard.php?tgl_awal=${tglAwal}&tgl_akhir=${tglAkhir}&project_id=${projectId}&top_n=${topN}`);

  // 1. Update KPI
  document.getElementById('kpiPemasukan').textContent   = fmtRupiah(data.kpi.total_pemasukan);
  document.getElementById('kpiPengeluaran').textContent = fmtRupiah(data.kpi.total_pengeluaran);
  document.getElementById('kpiSaldo').textContent       = fmtRupiah(data.kpi.saldo);
  document.getElementById('kpiProyekAktif').textContent = data.kpi.proyek_aktif;

  // 2. Badge Over Budget (kpiPengeluaran)
  const badgeOB = document.getElementById('badgeOverBudget');
  if (data.kpi.over_budget_pending > 0) {
    badgeOB.style.display = 'inline-block';
    document.getElementById('jmlOverBudget').textContent = data.kpi.over_budget_pending;
  } else badgeOB.style.display = 'none';

  // 3. Badge Defisit (kpiSaldo)
  const badgeDef = document.getElementById('badgeDefisit');
  if (data.kpi.saldo < 0) badgeDef.style.display = 'inline-block';
  else badgeDef.style.display = 'none';

  // 4. Notifikasi
  const badgeNotif = document.getElementById('badgeNotif');
  if (data.kpi.over_budget_pending > 0) {
    badgeNotif.style.display = 'inline';
    badgeNotif.textContent = data.kpi.over_budget_pending;
  } else badgeNotif.style.display = 'none';

  // 5. Last Updated
  document.getElementById('lblLastUpdated').textContent = 'Terakhir diperbarui: ' + data.last_update + ' WIB';

  // 6. Caption
  document.getElementById('lblCaption').textContent = `Top ${topN} · Expense Approved · ${tglAwal} s/d ${tglAkhir}`;

  // 7. Chart & Table
  currentData = data.barang;
  renderChart();
  renderTable();

  // 8. Progress Panel
  const pnl = document.getElementById('pnlProgres');
  pnl.innerHTML = data.progres.map(p => `
    <div class="progress-item">
      <div class="head">
        <strong>${p.project_code}</strong>
        <span>${p.project_name}</span>
        <span style="font-weight:bold; color:var(--primary)">${p.progress_percent}%</span>
      </div>
      <div class="progress-bar"><div style="width:${p.progress_percent}%"></div></div>
    </div>`).join('') || '<p style="color:var(--muted)">Tidak ada proyek aktif.</p>';
}

function renderChart() {
  const ctx = document.getElementById('chartBarang').getContext('2d');
  if (chartInstance) chartInstance.destroy();

  const labels = currentData.map(b => b.material_name);
  const values = currentData.map(b => metric === 'frekuensi' ? b.frekuensi_beli : Number(b.total_nominal));
  const colors = ['#2563eb','#10b981','#f59e0b','#ef4444','#8b5cf6','#06b6d4','#ec4899','#84cc16','#f97316','#6366f1'];

  chartInstance = new Chart(ctx, {
    type: chartType,
    data: {
      labels,
      datasets: [{
        label: metric === 'frekuensi' ? 'Frekuensi Beli (x)' : 'Total Nominal (Rp)',
        data: values,
        backgroundColor: chartType === 'pie' ? colors : '#2563eb',
        borderColor: '#fff',
        borderWidth: 2
      }]
    },
    options: {
      responsive: true,
      maintainAspectRatio: false,
      indexAxis: chartType === 'bar' ? 'y' : 'x',
      plugins: {
        legend: { display: chartType === 'pie', position: 'right' },
        tooltip: {
          callbacks: {
            label: (ctx) => {
              const b = currentData[ctx.dataIndex];
              return `${b.material_name}: ${ctx.parsed[chartType==='bar'?'x':'y']} | Qty: ${b.total_qty} ${b.unit}`;
            }
          }
        }
      }
    }
  });
}

function renderTable() {
  const tbody = document.querySelector('#tblRincian tbody');
  const totalFreq = currentData.reduce((sum, b) => sum + Number(b.frekuensi_beli), 0);
  
  tbody.innerHTML = currentData.map((b, i) => {
    const porsi = totalFreq > 0 ? ((b.frekuensi_beli / totalFreq) * 100).toFixed(1) + '%' : '0%';
    return `
    <tr>
      <td>${i+1}</td>
      <td><strong>${b.material_name}</strong></td>
      <td>${b.unit}</td>
      <td>${b.frekuensi_beli}×</td>
      <td>${b.total_qty}</td>
      <td>${fmtRupiah(b.total_nominal)}</td>
      <td>${porsi}</td>
    </tr>`;
  }).join('') || '<tr><td colspan="7" style="text-align:center;color:var(--muted)">Belum ada pembelian material pada periode ini</td></tr>';
}

// Event Listeners untuk Toggle
document.querySelectorAll('.toggle-btn[data-type]').forEach(btn => {
  btn.onclick = () => {
    document.querySelectorAll('.toggle-btn[data-type]').forEach(b => b.classList.remove('active'));
    btn.classList.add('active');
    chartType = btn.dataset.type;
    renderChart();
  };
});
document.querySelectorAll('.toggle-btn[data-metric]').forEach(btn => {
  btn.onclick = () => {
    document.querySelectorAll('.toggle-btn[data-metric]').forEach(b => b.classList.remove('active'));
    btn.classList.add('active');
    metric = btn.dataset.metric;
    renderChart();
  };
});

// Init
document.getElementById('btnTerapkan').onclick = loadDashboard;
document.getElementById('btnReset').onclick = () => {
  defaultFilter();
  document.getElementById('cmbProyek').value = '';
  document.getElementById('cmbTopN').value = '5';
  chartType = 'bar'; metric = 'frekuensi';
  document.querySelectorAll('.toggle-btn').forEach(b => b.classList.remove('active'));
  document.getElementById('tglBar').classList.add('active');
  document.getElementById('tglFrekuensi').classList.add('active');
  loadDashboard();
};

defaultFilter();
loadDashboard();