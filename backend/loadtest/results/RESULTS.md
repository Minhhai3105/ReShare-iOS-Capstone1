# Kết quả kiểm thử tải ReShare

Chạy ngày 2026-12-13 01:40:37 giờ Việt Nam. MacBook Pro M5 (10 lõi, 16 GB), Node v24.11.1, Firebase CLI 15.20.0, Firestore Emulator 1.21.0, JDK 21.0.11, Locust 2.48.0.

## 1. Ramp-up

Mỗi bậc 60 giây, tính cả thời gian tăng user trong bậc. RPS là số request backend chia 60. p50/p95 theo nearest-rank từ thời gian từng request, xếp theo lúc gửi. Bảng loại request đăng nhập Auth Emulator. Báo cáo Locust mặc định tính cả Auth. Có 10 request backend bắt đầu sau mốc 420 giây trong lúc Locust dừng shape.

| User mục tiêu | Request backend | RPS | p50 (ms) | p95 (ms) | Lỗi |
|---:|---:|---:|---:|---:|---:|
| 25 | 745 | 12.416666666666666 | 14.248750172555447 | 29.987374786287546 | 0/745 (0.0%) |
| 50 | 1487 | 24.783333333333335 | 12.607625219970942 | 24.240000173449516 | 0/1487 (0.0%) |
| 100 | 2994 | 49.9 | 9.377457667142153 | 21.64908405393362 | 0/2994 (0.0%) |
| 200 | 5923 | 98.71666666666667 | 7.740874774754047 | 16.934833955019712 | 0/5923 (0.0%) |
| 300 | 8869 | 147.81666666666666 | 7.210166193544865 | 16.694374848157167 | 0/8869 (0.0%) |
| 400 | 11878 | 197.96666666666667 | 6.881209090352058 | 14.03404213488102 | 0/11878 (0.0%) |
| 500 | 14872 | 247.86666666666667 | 6.660041864961386 | 13.375916983932257 | 0/14872 (0.0%) |

Không bậc nào vượt 1 giây p95 hoặc 1% lỗi. Locust không báo quá tải CPU trong lượt này.

## 2. Ghi đồng thời

| Bài | HTTP | Kết quả Firestore | Kỳ vọng |
|---|---|---|---|
| 2a. Nhập đồng thời | 200 × 49, 201 × 1 | Kho / phiếu nhập / movement = 1 / 1 / 1, tồn = 20 | Đạt |
| 2b. Xuất có retry | Cuối: 201 × 7, 500 × 43. Tổng: 201 × 7, 409 × 87, 500 × 43. STOCK_CONFLICT = 87, INSUFFICIENT_STOCK = 0 | Tồn = 13, đã xuất = 7, phiếu = 7, movement = 7, tổng = -7 | Không đạt |
| 2c. Xuất không retry | Cuối: 201 × 1, 409 × 49. Tổng: 201 × 1, 409 × 49. STOCK_CONFLICT = 49, INSUFFICIENT_STOCK = 0 | Tồn = 19, đã xuất = 1, phiếu = 1, movement = 1, tổng = -1 | Đạt |

Ca 2b dừng ở 7/20 lần xuất thành công. Backend log 43 lỗi `10 ABORTED: Transaction lock timeout.`; cả 43 phản hồi trả nguyên văn `{"message":"Internal server error"}`. Tồn cuối 13 khớp 7 phiếu xuất; không có movement xuất làm tồn âm.

Chi tiết lỗi và phản hồi từng request ghi trong [race-results.md](race-results.md) và [race-results.json](race-results.json).

## Giới hạn

Backend, Auth/Firestore Emulator và Locust dùng chung máy và ghi thời gian từng request tại chỗ. Rate limit của backend local được tắt. Các kết quả này chỉ mô tả kịch bản local, không đại diện cho Render gói free hay Firestore thật.
