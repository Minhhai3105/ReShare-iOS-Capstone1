// Dùng chung cho script load test local. Tài khoản chỉ tồn tại trong Auth Emulator.
const AUTH_HOST = process.env.FIREBASE_AUTH_EMULATOR_HOST || '127.0.0.1:9099';
const PASSWORD = 'LoadTest-Emulator-2026';
const ADMIN_EMAIL = 'lt-admin@reshare.test';
const staffEmail = n => `lt-staff-${String(n).padStart(2, '0')}@reshare.test`;
const WAREHOUSES = ['wh_lt_01', 'wh_lt_02', 'wh_lt_03'];

async function signIn(email) {
  const res = await fetch(`http://${AUTH_HOST}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=fake-api-key`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: PASSWORD, returnSecureToken: true }),
  });
  if (!res.ok) throw new Error(`Sign-in ${email} -> ${res.status} ${await res.text()}`);
  return (await res.json()).idToken;
}

module.exports = { signIn, PASSWORD, ADMIN_EMAIL, staffEmail, WAREHOUSES };
