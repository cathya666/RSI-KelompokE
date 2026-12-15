// public/js/app.js
const API_BASE = window.location.origin.replace('/public', '') + '/simt-kurnia-furniture/api';
// Jika dijalankan via localhost langsung:
const API = (path) => `${API_BASE}/${path}`;

const fmtRupiah = (n) => 'Rp ' + Number(n || 0).toLocaleString('id-ID');

async function apiFetch(path, options = {}) {
  try {
    const res = await fetch(API(path), options);
    const data = await res.json();
    if (!res.ok) throw new Error(data.message || 'Request gagal');
    return data;
  } catch (err) {
    console.error(err);
    alert('Error: ' + err.message);
    throw err;
  }
}