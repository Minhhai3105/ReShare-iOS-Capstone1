const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { mkdir, writeFile } = require('node:fs/promises');
const { join } = require('node:path');
const { setTimeout: delay } = require('node:timers/promises');

const api = 'http://127.0.0.1:3100';
const projectId = process.env.FIREBASE_PROJECT_ID || 'demo-reshare';
assert.equal(process.env.FIRESTORE_EMULATOR_HOST, '127.0.0.1:8080');
assert.equal(process.env.FIREBASE_AUTH_EMULATOR_HOST, '127.0.0.1:9099');
assert.equal(projectId, 'demo-reshare');
assert.equal(process.env.API_URL || api, api);

const { initializeApp, deleteApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { signIn, ADMIN_EMAIL, WAREHOUSES, PASSWORD, staffEmail } = require('./common.cjs');

const app = initializeApp({ projectId });
const db = getFirestore(app);
const auth = getAuth(app);
const [warehouseId] = WAREHOUSES;
const runID = randomUUID();

async function post(token, path, body) {
  try {
    const response = await fetch(api + path, {
      method: 'POST',
      headers: { Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
      redirect: 'error',
      signal: AbortSignal.timeout(60_000),
    });
    const raw = await response.text();
    let data;
    try { data = JSON.parse(raw); } catch { data = null; }
    return { status: response.status, data, ...(response.ok ? {} : { raw }) };
  } catch (error) {
    return { status: null, raw: String(error), cause: String(error.cause || '') };
  }
}

async function receipt(admin, label, quantity) {
  const donationId = 'lt_race_' + label + '_' + runID;
  await db.doc('donations/' + donationId).set({
    id: donationId, donorId: 'lt-donor', status: 'approved', warehouseId,
    title: 'Local race test ' + label, category: 'household', version: 1,
  });
  const path = '/v1/admin/donations/' + donationId;
  const result = await post(admin, path + '/receipt', {
    warehouseId, quantity, unitId: 'piece', conditionId: 'good',
  });
  assert.equal(result.status, 201, JSON.stringify(result));
  const receiptId = 'rcp_' + donationId;
  return {
    donationId, itemId: 'inv_' + receiptId, path: path + '/stock-in',
    payload: { receiptId, idempotencyKey: 'stk_' + receiptId, location: 'Kệ Race', note: '' },
  };
}

async function count(collection, field, value) {
  return (await db.collection(collection).where(field, '==', value).get()).size;
}

function histogram(values) {
  return values.reduce((counts, value) => {
    counts[value] = (counts[value] || 0) + 1;
    return counts;
  }, {});
}

async function intake(admin, staff) {
  const lot = await receipt(admin, 'intake', 20);
  const requests = await Promise.all(Array.from({ length: 50 }, (_, i) =>
    post(staff[i % staff.length], lot.path, lot.payload)));
  const [item, inventory, entries, movements] = await Promise.all([
    db.doc('inventory/' + lot.itemId).get(),
    count('inventory', 'receiptId', lot.payload.receiptId),
    count('stock_entries', 'receiptId', lot.payload.receiptId),
    count('inventory_movements', 'receiptId', lot.payload.receiptId),
  ]);
  const status = histogram(requests.map(request => request.status));
  const quantity = item.get('quantityAvailable') ?? null;
  const pass = status[201] === 1 && requests.every(({ status, data }) =>
    status === 201 || status === 409 || (status === 200 && data?.idempotentReplay === true))
    && inventory === 1 && entries === 1 && movements === 1 && quantity === 20;
  return { pass, status, inventory, entries, movements, quantity, requests };
}

async function createStaffTokens() {
  const tokens = [];
  for (let start = 0; start < 50; start += 10) {
    const batch = await Promise.all(Array.from({ length: 10 }, async (_, offset) => {
      const email = 'lt-race-' + runID + '-' + (start + offset) + '@reshare.test';
      const { uid } = await auth.createUser({ email, password: PASSWORD, emailVerified: true });
      await db.doc('staff_assignments/' + uid).set({
        uid, email, role: 'warehouse_admin', active: true, warehouseIds: [warehouseId],
      });
      return signIn(email);
    }));
    tokens.push(...batch);
  }
  return tokens;
}

async function distribute(admin, staff, retries) {
  const lot = await receipt(admin, retries ? 'retry' : 'stale', 20);
  const stocked = await post(admin, lot.path, lot.payload);
  assert.equal(stocked.status, 201, JSON.stringify(stocked));
  const sequences = await Promise.all(staff.map(async (token, index) => {
    let expectedVersion = 1;
    const results = [];
    for (let attempt = 0; attempt <= retries; attempt += 1) {
      const result = await post(token, '/v1/admin/distribution', {
        warehouseId, itemId: lot.itemId, beneficiaryId: 'lt_ben_1_1',
        quantity: 1, handedOver: true, expectedVersion,
        idempotencyKey: 'race_' + runID + '_' + retries + '_' + index + '_' + attempt,
      });
      results.push({ expectedVersion, ...result });
      const version = result.data?.details?.item?.version;
      if (result.status !== 409 || result.data?.code !== 'STOCK_CONFLICT'
        || !Number.isSafeInteger(version) || attempt === retries) break;
      expectedVersion = version;
      await delay(25 + Math.floor(Math.random() * 41));
    }
    return results;
  }));
  const attempts = sequences.flat();
  const finals = sequences.map(sequence => sequence.at(-1));
  const [item, vouchers, movements] = await Promise.all([
    db.doc('inventory/' + lot.itemId).get(),
    db.collection('distribution_vouchers').where('itemId', '==', lot.itemId).get(),
    db.collection('inventory_movements').where('inventoryItemId', '==', lot.itemId).get(),
  ]);
  const out = movements.docs.map(doc => doc.data()).filter(record => record.type === 'distribution');
  const quantity = item.get('quantityAvailable') ?? null;
  const distributed = item.get('quantityDistributed') ?? null;
  const movementTotal = out.reduce((sum, move) => sum + move.quantity, 0);
  const nonnegative = out.every(move => Number.isFinite(move.after) && move.after >= 0);
  const created = finals.filter(result => result.status === 201).length;
  const stockConflicts = attempts.filter(result => result.status === 409 && result.data?.code === 'STOCK_CONFLICT').length;
  const insufficientStock = attempts.filter(result => result.status === 409 && result.data?.code === 'INSUFFICIENT_STOCK').length;
  const expected = retries ? 20 : 1;
  const pass = created === expected && quantity === 20 - expected && distributed === expected
    && vouchers.size === expected && out.length === expected && movementTotal === -expected && nonnegative
    && finals.filter(result => result.status === 409).length === 50 - expected;
  return { pass, created, status: histogram(attempts.map(result => result.status)),
    finalStatus: histogram(finals.map(result => result.status)), stockConflicts, insufficientStock,
    quantity, distributed, vouchers: vouchers.size, movementCount: out.length, movementTotal,
    nonnegative, sequences };
}

async function main() {
  const startedAt = new Date().toISOString();
  const admin = await signIn(ADMIN_EMAIL);
  const staff = await Promise.all([1, 2, 3].map(number => signIn(staffEmail(number))));
  const virtualStaff = await createStaffTokens();
  const results = { startedAt, runID };
  for (const [name, run] of [
    ['intake', () => intake(admin, [admin, ...staff])],
    ['distributionWithRetry', () => distribute(admin, virtualStaff, 10)],
    ['distributionWithoutRetry', () => distribute(admin, virtualStaff, 0)],
  ]) {
    try { results[name] = await run(); }
    catch (error) { results[name] = { pass: false, error: String(error) }; }
    console.log(name, results[name].pass ? 'PASS' : 'FAIL');
  }
  const output = join(__dirname, 'results');
  await mkdir(output, { recursive: true });
  await writeFile(join(output, 'race-results.json'), JSON.stringify(results, null, 2) + '\n');
  if (Object.values(results).some(result => result?.pass === false)) process.exitCode = 1;
}

main().catch(error => { console.error(error); process.exitCode = 1; })
  .finally(() => deleteApp(app));
