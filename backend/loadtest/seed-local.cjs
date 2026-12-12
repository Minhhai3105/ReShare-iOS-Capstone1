// Nạp dữ liệu MẪU cho load test, CHỈ chạy trên Firebase Emulator (từ chối nếu thiếu biến emulator).
// Tạo 3 kho, 1 System Admin + 9 Admin Kho (tài khoản Auth emulator), 6 người thụ hưởng,
// rồi đưa 180 đơn đi qua ĐÚNG API backend: thực nhận (receipt) -> nhập kho (stock-in).
//
// Chạy (từ thư mục backend, backend local đang chạy ở API_URL):
//   FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 \
//   API_URL=http://127.0.0.1:3100 node loadtest/seed-local.cjs
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { signIn, PASSWORD, ADMIN_EMAIL, staffEmail, WAREHOUSES } = require('./common.cjs');

if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
  console.error('Chỉ chạy trên emulator: đặt FIRESTORE_EMULATOR_HOST và FIREBASE_AUTH_EMULATOR_HOST.');
  process.exit(1);
}
const API_URL = process.env.API_URL || 'http://127.0.0.1:3100';
const PER_WAREHOUSE = Number(process.env.SEED_PER_WAREHOUSE || 60);
initializeApp({ projectId: process.env.FIREBASE_PROJECT_ID || 'demo-reshare' });
const auth = getAuth();
const db = getFirestore();

const ITEMS = [
  ['books', 'Sách giáo khoa lớp 10', 'set'], ['books', 'Truyện thiếu nhi', 'piece'], ['books', 'Vở học sinh', 'piece'],
  ['clothing', 'Áo khoác jean', 'piece'], ['clothing', 'Áo len mùa đông', 'piece'], ['clothing', 'Túi áo phông', 'bag'],
  ['household', 'Nồi cơm điện', 'piece'], ['household', 'Quạt bàn', 'piece'], ['household', 'Chăn len', 'piece'],
];

async function ensureUser(email) {
  try { return await auth.getUserByEmail(email); }
  catch { return auth.createUser({ email, password: PASSWORD, emailVerified: true }); }
}

async function post(token, path, body) {
  const res = await fetch(`${API_URL}${path}`, {
    method: 'POST', headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  if (!res.ok) throw new Error(`${path} -> ${res.status} ${await res.text()}`);
  return res.json();
}

async function main() {
  const admin = await ensureUser(ADMIN_EMAIL);
  await db.doc(`staff_assignments/${admin.uid}`).set({ uid: admin.uid, email: ADMIN_EMAIL, role: 'system_admin', active: true, warehouseIds: [] });
  for (const [w, warehouseId] of WAREHOUSES.entries()) {
    await db.doc(`warehouses/${warehouseId}`).set({ id: warehouseId, name: `Kho test ${w + 1}`, status: 'active', district: 'Hải Châu' });
    for (let s = 1; s <= 3; s += 1) {
      const email = staffEmail(w * 3 + s);
      const user = await ensureUser(email);
      await db.doc(`staff_assignments/${user.uid}`).set({ uid: user.uid, email, role: 'warehouse_admin', active: true, warehouseIds: [warehouseId] });
    }
    for (let b = 1; b <= 2; b += 1) {
      await db.doc(`beneficiaries/lt_ben_${w + 1}_${b}`).set({ id: `lt_ben_${w + 1}_${b}`, name: `Người thụ hưởng ${w + 1}.${b}`, warehouseId, status: 'approved', approved: true });
    }
  }
  // Dữ liệu công khai cho trang chủ (GET /v1/public/hubs, /v1/public/campaigns).
  for (let h = 1; h <= 3; h += 1) {
    await db.doc(`hubs/lt_hub_${h}`).set({ name: `Điểm nhận test ${h}`, address: 'Đà Nẵng', openHours: '8:00–17:00', latitude: 16.05 + h / 100, longitude: 108.2, status: 'active', isDemo: true });
  }
  for (let c = 1; c <= 2; c += 1) {
    await db.doc(`campaigns/lt_campaign_${c}`).set({ title: `Chiến dịch test ${c}`, summary: 'Dữ liệu load test', status: 'active', category: 'books', unitId: 'piece', targetQuantity: 500, receivedQuantity: 0, endDate: new Date(Date.now() + 30 * 86400000) });
  }
  const token = await signIn(ADMIN_EMAIL);
  let stocked = 0;
  for (const warehouseId of WAREHOUSES) {
    for (let i = 1; i <= PER_WAREHOUSE; i += 1) {
      const [category, title, unitId] = ITEMS[i % ITEMS.length];
      const donationId = `lt_${warehouseId}_${String(i).padStart(3, '0')}`;
      const exists = (await db.doc(`inventory/inv_rcp_${donationId}`).get()).exists;
      if (exists) { stocked += 1; continue; }
      await db.doc(`donations/${donationId}`).set({ id: donationId, donorId: 'lt-donor', status: 'approved', warehouseId, title, category, version: 1 });
      const receiptId = `rcp_${donationId}`;
      await post(token, `/v1/admin/donations/${donationId}/receipt`, { warehouseId, quantity: 5 + (i % 6), unitId, conditionId: 'good' });
      await post(token, `/v1/admin/donations/${donationId}/stock-in`, { receiptId, idempotencyKey: `stk_${receiptId}`, location: `Kệ ${1 + (i % 8)}`, note: '' });
      stocked += 1;
    }
  }
  console.log(`Seed xong: ${WAREHOUSES.length} kho, 10 tài khoản nhân sự, ${stocked} món trong kho.`);
}

main().catch(error => { console.error(error); process.exit(1); });
