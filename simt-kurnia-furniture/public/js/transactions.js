// public/js/transactions.js — Realisasi FormTransaksi + ControllerKeuangan
let materials = [];
let projects = [];

async function initForm() {
  // Load proyek (Q-KF01)
  const pRes = await apiFetch('projects.php');
  projects = pRes.data;
  document.getElementById('projectId').innerHTML =
    '<option value="">-- Pilih Proyek --</option>' +
    projects.map(p => `<option value="${p.project_id}" data-rab="${p.total_cost}">${p.project_code} — ${p.project_name}</option>`).join('');

  // Load material (Q-KF08)
  const mRes = await apiFetch('materials.php');
  materials = mRes.data;
  document.getElementById('materialId').innerHTML =
    '<option value="">-- Pilih Material --</option>' +
    materials.map(m => `<option value="${m.material_id}" data-price="${m.price}" data-stock="${m.stock}">${m.name} (${m.unit}) — Rp ${Number(m.price).toLocaleString('id-ID')}</option>`).join('');

  document.getElementById('date').value = new Date().toISOString().slice(0,10);
  loadTransactions();
}

// Toggle field material (hanya tampil jika Expense + pembelian material)
document.getElementById('type').onchange = (e) => {
  document.getElementById('rowMaterial').style.display = e.target.value === 'Expense' ? 'grid' : 'none';
  if (e.target.value === 'Income') {
    document.getElementById('materialId').value = '';
    document.getElementById('quantity').value = '';
  }
};

// Auto-fill nominal saat pilih material & quantity
document.getElementById('materialId').onchange =
document.getElementById('quantity').oninput = () => {
  const mat = materials.find(m => m.material_id == document.getElementById('materialId').value);
  const qty = parseInt(document.getElementById('quantity').value) || 0;
  if (mat && qty > 0) {
    document.getElementById('amount').value = mat.price * qty;
  }
};

  // public/js/transactions.js
// ... (kode sebelumnya)

document.getElementById('formTransaksi').onsubmit = async (e) => {
  e.preventDefault();
  const msg = document.getElementById('formMsg');
  msg.className = 'msg'; msg.textContent = '';

  // AMBIL NILAI MATERIAL DAN QUANTITY
  const matVal = document.getElementById('materialId').value;
  const qtyVal = document.getElementById('quantity').value;

  // FIX: Jika material tidak dipilih, paksa quantity jadi null
  const payload = {
    project_id:  document.getElementById('projectId').value,
    type:        document.getElementById('type').value,
    date:        document.getElementById('date').value,
    amount:      document.getElementById('amount').value,
    description: document.getElementById('description').value,
    material_id: matVal !== '' ? matVal : null,
    quantity:    (matVal !== '' && qtyVal !== '') ? qtyVal : null, 
  };

  try {
    const res = await apiFetch('transactions.php', {
      method: 'POST',
      headers: {'Content-Type': 'application/json'},
      body: JSON.stringify(payload)
    });

    if (res.data.is_over_budget) {
      msg.className = 'msg warning';
      msg.textContent = `⚠️ Transaksi OVER BUDGET (selisih melebihi RAB Rp ${Number(res.data.total_cost).toLocaleString('id-ID')}). Status: Pending Approval — menunggu persetujuan Manager.`;
    } else {
      msg.className = 'msg success';
      msg.textContent = `✅ ${res.message} Status: ${res.data.status}`;
      e.target.reset();
      document.getElementById('date').value = new Date().toISOString().slice(0,10);
      document.getElementById('rowMaterial').style.display = 'none'; // Sembunyikan lagi
    }
    loadTransactions();
  } catch (err) {
    msg.className = 'msg error';
    msg.textContent = '❌ ' + err.message;
  }
};

  try {
    const res = await apiFetch('transactions.php', {
      method: 'POST',
      headers: {'Content-Type': 'application/json'},
      body: JSON.stringify(payload)
    });

    if (res.data.is_over_budget) {
      msg.className = 'msg warning';
      msg.textContent = `⚠️ Transaksi OVER BUDGET (selisih melebihi RAB Rp ${Number(res.data.total_cost).toLocaleString('id-ID')}). Status: Pending Approval — menunggu persetujuan Manager.`;
    } else {
      msg.className = 'msg success';
      msg.textContent = `✅ ${res.message} Status: ${res.data.status}`;
      e.target.reset();
      document.getElementById('date').value = new Date().toISOString().slice(0,10);
    }
    loadTransactions();
  } catch (err) {
    msg.className = 'msg error';
    msg.textContent = '❌ ' + err.message;
  }
};

async function loadTransactions() {
  const res = await apiFetch('transactions.php');
  const tbody = document.querySelector('#tblTransaksi tbody');
  tbody.innerHTML = res.data.map(t => `
    <tr>
      <td>${t.date}</td>
      <td>${t.project_code || '-'}</td>
      <td><span style="color:${t.type==='Income'?'#059669':'#dc2626'}">${t.type}</span></td>
      <td>${t.material_name || '-'}</td>
      <td>${t.quantity ?? '-'}</td>
      <td>${fmtRupiah(t.amount)}</td>
      <td>${t.status}${t.is_over_budget==1?' ⚠️':''}</td>
      <td><button class="secondary" onclick="hapusTransaksi(${t.transaction_id})">Hapus</button></td>
    </tr>`).join('') || '<tr><td colspan="8" style="text-align:center;color:#94a3b8">Belum ada transaksi.</td></tr>';
}

async function hapusTransaksi(id) {
  if (!confirm('Hapus transaksi ini?')) return;
  await apiFetch(`transactions.php?id=${id}`, { method: 'DELETE' });
  loadTransactions();
}

initForm();