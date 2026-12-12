# Load test LOCAL (Firebase Emulator)

Đo backend ReShare **trên máy local**, không bắn vào Render hay Firebase thật.
Kết quả chỉ phản ánh máy chạy test (backend Node + Firestore/Auth Emulator + Locust cùng một máy).

## Trạng thái (13/12/2026)

- [x] `firebase.json` (thư mục này): cấu hình emulator Auth 9099, Firestore 8080, UI 4000.
- [x] `common.cjs`: tài khoản test (chỉ có trong Auth Emulator) và hàm đăng nhập.
- [x] `seed-local.cjs`: tạo 3 kho, 1 System Admin + 9 Admin Kho, 6 người thụ hưởng, 3 điểm nhận, 2 chiến dịch,
      và 180 món trong kho qua **đúng API** (receipt → stock-in). Đã chạy được: khoảng 5 giây.
- [x] `locustfile.py`: kịch bản ramp-up 25 → 50 → 100 → 200 → 300 → 400 → 500 user, mỗi bậc 60 giây.
      **Chưa chạy trọn lần nào.**
- [ ] `race-test.cjs`: nhiều người cùng ghi một lúc (xem "Việc còn lại").
- [ ] Kết quả trong `results/`.

## Cách chạy

Cần JDK 21 trở lên (firebase-tools 15 không chạy với Java 17), Node 22 trở lên, Python có `locust`.

```bash
# 1. Emulator (chạy trong thư mục backend/loadtest)
cd backend/loadtest
JAVA_HOME=$(/usr/libexec/java_home -v 21) firebase emulators:start --only firestore,auth --project demo-reshare

# 2. Backend local (thư mục backend). Cổng 3000 có thể đang bận nên dùng 3100.
#    RATE_LIMIT_ENABLED=off chỉ đặt ở local, để đo sức chịu thay vì đo lớp chặn 120 request/phút.
cd backend
FIREBASE_PROJECT_ID=demo-reshare FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 \
CLOUDINARY_CLOUD_NAME=local CLOUDINARY_API_KEY=local CLOUDINARY_API_SECRET=local \
PORT=3100 RATE_LIMIT_ENABLED=off node server.cjs

# 3. Dữ liệu mẫu (thư mục backend)
FIREBASE_PROJECT_ID=demo-reshare FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 \
API_URL=http://127.0.0.1:3100 node loadtest/seed-local.cjs

# 4. Locust (thư mục backend), mở http://localhost:8089 để xem biểu đồ
FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 locust -f loadtest/locustfile.py --host http://127.0.0.1:3100
```

## Việc còn lại

Xem prompt giao việc kèm theo nhánh này. Tóm tắt: chạy ramp-up lấy báo cáo,
viết và chạy `race-test.cjs` (nhập kho trùng, xuất kho tranh nhau), ghi kết quả trung thực vào `results/`.
