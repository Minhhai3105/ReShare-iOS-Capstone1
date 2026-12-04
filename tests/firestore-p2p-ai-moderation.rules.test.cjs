const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { assertFails, assertSucceeds, initializeTestEnvironment } = require('@firebase/rules-unit-testing');

test('Kho đồ 0đ: client không giả nhãn AI/quyết định kiểm duyệt, bài bình thường vẫn tạo được', async () => {
  const env = await initializeTestEnvironment({ projectId: 'demo-reshare', firestore: { rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8') } });
  try {
    const itemId = 'cat_ai_rules';
    const ids = [1, 2, 3].map(i => `catalog_items/${itemId}/00000000-0000-4000-8000-00000000000${i}`);
    await env.withSecurityRulesDisabled(context => context.firestore().doc(`image_upload_batches/catalog_item_${itemId}`).set({
      ownerUid: 'donor-ai', assets: { a: ids[0], b: ids[1], c: ids[2] },
    }));
    const donor = env.authenticatedContext('donor-ai').firestore();
    const ref = donor.doc(`catalog_items/${itemId}`);
    const listing = { donorId: 'donor-ai', status: 'available', title: 'Áo mới', donorNote: 'Tặng miễn phí', imageProvider: 'cloudinary', imagePublicIds: ids };
    await assertFails(ref.set({ ...listing, aiModeration: { status: 'safe' } }));
    await assertFails(ref.set({ ...listing, aiModeration: null }));
    await assertFails(ref.set({ ...listing, moderation: { source: 'admin_p2p' } }));
    await assertSucceeds(ref.set(listing));
    await assertFails(ref.update({ aiModeration: { status: 'safe' } }));
    await assertFails(donor.doc('p2p_ai_checks/cat_ai_rules').set({ checkId: 'forged' }));
    await assertFails(donor.doc('p2p_ai_checks/cat_ai_rules').get());
  } finally {
    await env.clearFirestore();
    await env.cleanup();
  }
});

test('Kho đồ 0đ: chỉ đọc và phân trang bài đang hiển thị, kể cả bài có trạng thái tiếng Việt cũ', async () => {
  const env = await initializeTestEnvironment({
    projectId: 'demo-reshare',
    firestore: { rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8') },
  });
  try {
    await env.withSecurityRulesDisabled(async context => {
      const db = context.firestore();
      await Promise.all([
        db.doc('catalog_items/older').set({ status: 'Đã trao tặng', createdAt: new Date(1000) }),
        db.doc('catalog_items/current').set({ status: 'available', createdAt: new Date(2000) }),
        db.doc('catalog_items/removed').set({ donorId: 'donor', status: 'removed', createdAt: new Date(3000) }),
        db.doc('catalog_items/removed/private/pickup').set({ pickupAddress: 'Điểm hẹn' }),
      ]);
    });
    const viewer = env.authenticatedContext('viewer').firestore();
    const donor = env.authenticatedContext('donor').firestore();
    const anonymous = env.unauthenticatedContext().firestore();
    await assertSucceeds(viewer.doc('catalog_items/current').get());
    await assertFails(viewer.doc('catalog_items/removed').get());
    await assertFails(donor.doc('catalog_items/removed').get());
    await assertFails(donor.doc('catalog_items/removed/private/pickup').get());
    await assertFails(anonymous.doc('catalog_items/current').get());

    const query = viewer.collection('catalog_items').where('status', 'in', [
      'available', 'reserved', 'completed',
      'Sẵn sàng nhận đồ', 'Đã có người hẹn', 'Đã trao tặng',
      'sẵn sàng nhận đồ', 'đã có người hẹn', 'đã trao tặng',
    ]).orderBy('createdAt', 'desc').limit(1);
    const first = await assertSucceeds(query.get());
    assert.deepEqual(first.docs.map(doc => doc.id), ['current']);
    const second = await assertSucceeds(query.startAfter(first.docs[0]).get());
    assert.deepEqual(second.docs.map(doc => doc.id), ['older']);
    await assertFails(viewer.collection('catalog_items').get());
  } finally {
    await env.clearFirestore();
    await env.cleanup();
  }
});

test('Kho đồ 0đ: đăng bài qua transaction đọc-trước-khi-tạo như app iOS (createIfAbsent)', async () => {
  const env = await initializeTestEnvironment({
    projectId: 'demo-reshare',
    firestore: { rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8') },
  });
  try {
    const itemId = 'cat_create_if_absent';
    const ids = [1, 2, 3].map(i => `catalog_items/${itemId}/00000000-0000-4000-8000-00000000000${i}`);
    await env.withSecurityRulesDisabled(async context => {
      const db = context.firestore();
      await db.doc(`image_upload_batches/catalog_item_${itemId}`).set({
        ownerUid: 'donor-tx', assets: { a: ids[0], b: ids[1], c: ids[2] },
      });
      await db.doc('catalog_items/hidden').set({ donorId: 'donor-tx', status: 'removed', createdAt: new Date(1) });
    });
    const donor = env.authenticatedContext('donor-tx').firestore();
    const ref = donor.doc(`catalog_items/${itemId}`);
    const pickup = donor.doc(`catalog_items/${itemId}/private/pickup`);
    const listing = { donorId: 'donor-tx', status: 'available', title: 'Quạt điện', donorNote: 'Còn chạy tốt', imageProvider: 'cloudinary', imagePublicIds: ids };
    const createIfAbsent = () => donor.runTransaction(async tx => {
      const snapshot = await tx.get(ref);
      if (snapshot.exists) return 'existing';
      tx.set(ref, listing);
      tx.set(pickup, { pickupAddress: '12 Lê Duẩn, Hải Châu' });
      return 'created';
    });

    assert.equal(await assertSucceeds(createIfAbsent()), 'created');
    // Thử lại sau khi mất phản hồi: đọc thấy bài đã tạo, không ghi lần hai.
    assert.equal(await assertSucceeds(createIfAbsent()), 'existing');
    await assertSucceeds(pickup.get());

    // Đọc được document chưa tồn tại không mở đường đọc bài đã ẩn hay truy vấn mọi trạng thái.
    await assertFails(donor.doc('catalog_items/hidden').get());
    await assertFails(donor.collection('catalog_items').get());
    await assertFails(env.unauthenticatedContext().firestore().doc('catalog_items/missing').get());
  } finally {
    await env.clearFirestore();
    await env.cleanup();
  }
});
