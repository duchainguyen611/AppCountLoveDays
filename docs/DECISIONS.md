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
| D-15 | Cloud Functions region **asia-southeast1** (Singapore) | Gần Việt Nam nhất trong các region phổ biến; phải khớp giữa `functions/src/index.ts` và `FirebaseBootstrap.functionsRegion` | Đổi ở cả 2 nơi **[cần duyệt]** |
| D-16 | Khi B đã có không gian một mình và ghép với A: không gian của B được **lưu trữ (archived), không gộp, không xóa**; B phải tick xác nhận trước | Đặc tả §11.1 bước 6: không ghi đè âm thầm; chính sách merge chưa chốt | Thêm luồng merge sau **[cần duyệt]** |
| D-17 | Hủy ghép → couple `archived`; Rules **không cho ai đọc** couple đã lưu trữ (kể cả thành viên cũ) | Nghiệm thu V1: "hủy ghép chặn truy cập mới"; chính sách đọc/xuất sau hủy ghép chưa chốt (§11.3) | Nới Rules hoặc thêm export trước khi hủy **[cần duyệt]** |
| D-18 | Mã mời: 6 ký tự từ bảng 32 ký tự không gây nhầm (không 0/O/1/I), TTL 15', dùng 1 lần; QR chứa token 256-bit; chỉ lưu HMAC-SHA256 với secret `INVITE_HMAC_KEY` | Đặc tả §11.1 | — |
| D-19 | Giới hạn tra mã: 10 lần / 10 phút / người dùng, tính cả lần sai | Chống dò mã; đếm trong transaction riêng nên lần thất bại vẫn bị tính | `DEFAULT_PAIRING_CONFIG` |
| D-20 | Mỗi mã chỉ nhận **một** yêu cầu đang chờ; A từ chối → mã bị hủy; B tự hủy → mã dùng lại được | Xử lý "nhiều người nhập cùng mã" (§11.1) | `PairingService` |
| D-21 | App Check **bắt buộc** cho functions đã deploy (tắt trong emulator); iOS dùng App Attest (Release) / Debug provider (Debug) | §11.1 chống lạm dụng | `enforceAppCheck` trong `index.ts` |
| D-22 | Backend dùng TypeScript 5.9 (không dùng TS 7), Node 22 runtime; test bằng `node --test` chạy thẳng file .ts (Node ≥ 22.18) | TS 7 (bản Go) còn mới; không cần thêm framework test | `package.json` |
| D-23 | Deep link `ourdays://pair?t=…` mới được **tạo và quét trong app**; mở link từ Camera hệ thống chưa xử lý | Universal link cần domain (§11.1); nhập tay/quét trong app là fallback | Thêm `.onOpenURL` sau |
| D-25 | Nội dung chung (V1): cả hai thành viên **đọc** mọi thứ; chỉ **tác giả** sửa/xóa kỷ niệm, sự kiện, album, media của mình; **ai cũng** đánh dấu hoàn thành / mở lại mục tiêu. Kỷ niệm có `version` tăng 1 mỗi lần sửa để chặn ghi đè | Đặc tả §5.4 đề xuất "chỉ tác giả sửa/xóa"; §5.7 "tick hoàn thành cập nhật hai máy" | `firestore.rules` **[cần duyệt]** |
| D-26 | Media: ảnh JPEG/HEIC/PNG, video MP4/MOV, tối đa **200 MB** (thumbnail ≤ 2 MB), file bất biến, không có URL tải công khai | §12 yêu cầu giới hạn size/MIME; con số chưa chốt (§19) | `storage.rules` **[cần duyệt]** |
| D-27 | V1 tải **ảnh** (JPEG ≤ 2048px, thumbnail 400px); **video chưa hỗ trợ tải lên** dù Rules đã cho phép MIME video | Giảm rủi ro khi chưa build được trên thiết bị | Thêm luồng video + phát | 
| D-28 | V2 làm cùng lúc với V1 theo yêu cầu "làm hết dự án" của chủ dự án (đặc tả §16 khuyên làm sau V1) | Yêu cầu trực tiếp ưu tiên hơn đề xuất (§18) | Ẩn qua `FeatureFlags.loveLetter` |
| D-29 | Apple Watch là target riêng, **chưa nhúng** vào app iOS; Live Activity chỉ cho sự kiện còn ≤ 8 giờ | Nhúng watch cần bundle ID/ký thật; iOS giới hạn Live Activity 8 giờ | Thêm dependency watch vào target iOS |
| D-30 | Thư tình rút lại = đánh dấu đã mở + xóa nội dung (không xóa document) | Giữ lịch sử nhất quán cho người nhận | `V2Service.deleteLetter` |
| D-24 | Bản live (có `GoogleService-Info.plist`): Auth + ghép đôi + couple dùng Firebase; kỷ niệm/sự kiện/mục tiêu/tương tác vẫn rỗng (in-memory) tới Phase 3–4 | Làm từng phase | `AppContainer.live()` |

## Chưa quyết (cần trước các phase sau)

- Chính sách sửa/xóa nội dung chung, merge dữ liệu solo khi ghép, archive/export sau hủy ghép, retention, giới hạn media (§19).
- Tên/brand cuối cùng, logo, icon (hiện chưa có asset được cấp phép — AppIcon đang trống).
- Firebase region, billing (Blaze) và budget alert — **không tự bật billing**.
