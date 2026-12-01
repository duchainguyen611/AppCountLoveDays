# Roadmap — Our Days

Nguồn: [Our_Days_Project_Specification.md](../Our_Days_Project_Specification.md) §16. Cập nhật: 01/12/2026.

Ký hiệu: ✅ đã kiểm chứng bằng test chạy thật · 🟡 đã viết code, **chưa kiểm chứng biên dịch/chạy iOS** · 🔒 cần chủ dự án

> Swift chỉ được biên dịch trên CI GitHub (macOS). Máy phát triển là Windows. Trạng thái biên dịch iOS
> mới nhất: xem tab **Actions** của repo; README ghi lần chạy gần nhất mình đã đọc được.

## Kiểm chứng tự động hiện có

| Bộ kiểm tra | Nơi chạy | Kết quả gần nhất |
|---|---|---|
| Backend: typecheck, **41 test** (ghép đôi, tương tác, xóa tài khoản, V2), build | Windows + CI | ✅ |
| Firestore + Storage Rules tests (emulator) | CI (Ubuntu + Java) | ✅ cho Phase 2; bộ test Phase 3–V2 chờ lần chạy mới |
| `OurDaysCore` `swift test` | CI macOS | ✅ cho Phase 0–1; test mới (planner, widget, V2) chờ lần chạy mới |
| Biên dịch app iOS + ViewModel tests + UI tests | CI macOS | 🟡 đang sửa lỗi biên dịch theo từng lần chạy |
| Localization (378 key vi/en) + WCAG AA (10 palette) | Windows + CI | ✅ |

## Phase 0–1 — Nền tảng, design system, mock UI · 🟡 (Core ✅)
XcodeGen, `OurDaysCore`, 10 palette AA, component, điều hướng 5 vị trí, Home/Memories/Us/Profile.

## Phase 2 — Auth, onboarding, ghép đôi · backend ✅, iOS 🟡
Sign in with Apple → Firebase Auth; mã 6 ký tự/QR, TTL 15', HMAC, rate limit, transaction; deep link `ourdays://pair`.

## Phase 3 — Nội dung chung · backend rules 🟡(CI), iOS 🟡
Tạo/sửa/xóa kỷ niệm & nhật ký (tác giả), sự kiện, mục tiêu (ai cũng tick); version chống ghi đè;
ảnh: nén, Storage riêng tư, pending→ready, thumbnail cache, xem toàn màn hình. Video: ⏳ (xem DECISIONS D-27).

## Phase 4 — Tương tác & thông báo · backend ✅, iOS 🟡
`sendInteraction` (idempotent, rate limit, FCM loc-key, dọn token hỏng); inbox; hiệu ứng nhận tương tác;
thông báo sáng/tối riêng từng máy bằng `NotificationPlanner` (✅ test logic) + `UNCalendarNotificationTrigger`.

## Phase 5 — Widget, Face ID, dữ liệu · 🟡
Widget Small/Medium/Large + Lock Screen; App Group snapshot (không token); Face ID + che app switcher;
xuất JSON; xóa tài khoản (callable `deleteAccount`).

## Phase 6–7 — V2 · backend ✅, iOS 🟡
Love Jar (thân thư chỉ backend đọc tới ngày mở), Daily Question (mở khi cả hai trả lời), Streak (tự nguyện),
huy hiệu, Special Mode, Year Together, Live Activity (Dynamic Island), Apple Watch (target riêng, chưa nhúng).

## Việc chỉ chủ dự án làm được 🔒
- Apple Developer: Team ID, bundle ID thật, App Group thật, capability Sign in with Apple, Push, App Attest.
- Firebase project dev/prod, `GoogleService-Info.plist`, APNs key cho FCM, `INVITE_HMAC_KEY`, gói Blaze + budget alert.
- Nghiệm thu V1 trên **hai iPhone thật** (§14) — không thể làm trên CI.
- Duyệt các mục **[cần duyệt]** trong [DECISIONS.md](DECISIONS.md), chính sách retention, quyền riêng tư, App Store.
