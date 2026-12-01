# Quyết định & giả định (có thể đảo ngược)

Theo §18.8 của đặc tả: với điểm chưa chốt, chọn mặc định có thể đảo ngược và ghi lại tại đây.
Mục đánh dấu **[cần duyệt]** cần chủ dự án xác nhận trước phase liên quan.

| ID | Quyết định | Lý do | Đảo ngược bằng cách |
|---|---|---|---|
| D-01 | ✅ Đã duyệt — Dùng **XcodeGen** (`ios/project.yml`) thay vì commit `.xcodeproj` | Không có Mac để Xcode tạo project; file `.pbxproj` viết tay rất dễ hỏng; YAML dễ review | Chạy `xcodegen generate` một lần rồi commit `.xcodeproj`, bỏ `project.yml` |
| D-02 | Logic ngày/cột mốc/lặp lại nằm trong Swift Package `OurDaysCore` (chỉ Foundation) | Test được bằng `swift test` (macOS/Linux), dùng lại cho Widget/watchOS | Gộp vào target app |
| D-03 | Ngày dạng `LocalDate` (YYYY-MM-DD), tính bằng Julian Day Number | Không lệch ngày khi đổi timezone, không bị DST | — |
| D-04 | Quy ước **elapsed days**: ngày bắt đầu = 0 (30/05 → 01/12/2026 = 185) | Đặc tả §5.3 "chốt mặc định" | Đổi 1 dòng trong `LoveCounter.elapsedDays`, cập nhật test |
| D-05 | Cột mốc ngày: mỗi 100 ngày tới 1000, sau đó mỗi 500 ngày; kỷ niệm năm theo lịch | Khớp ví dụ 200 ngày; tránh quá dày | `MilestoneCalculator.isDayMilestone` — ✅ đã duyệt 01/12/2026 |
| D-06 | Ngày không tồn tại (29/2, ngày 31) → **kẹp về ngày cuối tháng**; sự kiện hằng tháng giữ "ngày neo" gốc | Đặc tả §5.6 đề xuất | `LocalDate.adding(months:)` |
| D-07 | Theme có tên (Sweet Love…) chỉ có 1 bảng màu → **ép** chế độ sáng (Midnight Love ép tối); theme mặc định "Our Days" theo Light/Dark/System | Đặc tả chỉ cho 1 bộ màu mỗi theme; tránh chữ không đọc được | Thêm `dark:` palette cho từng theme — ✅ đã duyệt 01/12/2026 |
| D-08 | Thêm token `action`/`onAction` và `textSecondary` đậm hơn đặc tả | `#897680` chỉ đạt 4.05:1; chữ trắng trên `#E88BAA` chỉ 2.41:1 — không đạt WCAG AA. Màu accent của đặc tả giữ nguyên cho trang trí | Sửa `Theme.swift`, chạy `scripts/check-contrast.mjs` |
| D-09 | Theme, giao diện, giờ thông báo, haptics lưu trong `UserDefaults` của từng máy | Đặc tả §11.2: dữ liệu riêng từng máy | — |
| D-10 | Tính năng chưa làm: **ẩn trong Release**, hiện nhãn "Sắp có" trong Debug (`FeatureFlags`) | Đặc tả §16: không có nút không hoạt động trong bản release | `FeatureFlags.isEnabled` |
| D-11 | Release build hiện tại khởi động với repository rỗng (chưa có backend); dữ liệu mẫu chỉ có trong DEBUG | Đặc tả §18.3: không hardcode demo vào production | Phase 2 thay bằng Firebase |
| D-12 | Swift 5.10 language mode + strict concurrency `targeted`, Xcode 16+ | Tránh chặn bởi lỗi Swift 6 khi chưa build được; nâng lên Swift 6 sau khi build xanh | `project.yml` |
| D-13 | Bundle ID `com.example.ourdays.app`, Team ID trống | Placeholder | **[cần duyệt]** owner điền |
| D-14 | Lịch trong tab Memories dùng timezone thiết bị cho "hôm nay"; bộ đếm dùng timezone chung của cặp đôi | Lịch là góc nhìn cá nhân; bộ đếm phải giống nhau trên hai máy | — |

## Chưa quyết (cần trước các phase sau)

- Chính sách sửa/xóa nội dung chung, merge dữ liệu solo khi ghép, archive/export sau hủy ghép, retention, giới hạn media (§19).
- Tên/brand cuối cùng, logo, icon (hiện chưa có asset được cấp phép — AppIcon đang trống).
- Firebase region, billing (Blaze) và budget alert — **không tự bật billing**.
