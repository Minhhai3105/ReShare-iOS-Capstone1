# Ghi đồng thời qua API local

| Bài | HTTP | Kết quả Firestore | Kỳ vọng |
|---|---|---|---|
| 2a. Nhập đồng thời | 200 × 49, 201 × 1 | Kho / phiếu nhập / movement = 1 / 1 / 1, tồn = 20 | Đạt |
| 2b. Xuất có retry | Cuối: 201 × 7, 500 × 43. Tổng: 201 × 7, 409 × 87, 500 × 43. STOCK_CONFLICT = 87, INSUFFICIENT_STOCK = 0 | Tồn = 13, đã xuất = 7, phiếu = 7, movement = 7, tổng = -7 | Không đạt |
| 2c. Xuất không retry | Cuối: 201 × 1, 409 × 49. Tổng: 201 × 1, 409 × 49. STOCK_CONFLICT = 49, INSUFFICIENT_STOCK = 0 | Tồn = 19, đã xuất = 1, phiếu = 1, movement = 1, tổng = -1 | Đạt |

Các phản hồi 409 gồm cả xung đột phiên bản và từ chối do hết hàng. Chi tiết từng lần nằm trong JSON.

- 43 lần, HTTP 500: `{"message":"Internal server error"}`
- Log backend: 43 dòng `ReShare API failure: Error: 10 ABORTED: Transaction lock timeout.`
- Ở ca 2b, 7 phiếu đã ghi khớp mức giảm tồn 20 → 13. Không movement xuất nào có tồn sau giao dịch âm. 43 người dừng ở HTTP 500 vì kịch bản chỉ retry khi nhận STOCK_CONFLICT.
