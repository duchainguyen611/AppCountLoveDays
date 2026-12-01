# Roadmap — Our Days

Nguồn: [Our_Days_Project_Specification.md](../Our_Days_Project_Specification.md) §16. Trạng thái cập nhật: 01/12/2026.

Ký hiệu: ✅ xong và đã kiểm chứng · 🟡 xong phần code, **chưa build/chạy được** (thiếu macOS/Xcode) · ⏳ chưa làm · 🔒 cần người dùng/owner

## Phase 0 — Nền tảng dự án

| Hạng mục | Trạng thái |
|---|---|
| Repository Git, cấu trúc thư mục theo §10.1 | ✅ |
| Project Xcode (XcodeGen `ios/project.yml`), iOS 17+, vi là ngôn ngữ chính | 🟡 cần `xcodegen generate` trên Mac |
| Swift Package `OurDaysCore` (logic thuần, test được bằng `swift test`) | 🟡 |
| Firebase skeleton: `firebase.json`, Rules deny-all, functions rỗng | ✅ (chưa có project Firebase) |
| Tạo Firebase project dev/staging/prod, Apple Developer, bundle ID, Team ID | 🔒 |
| Figma | 🔒 chưa có file |
| CI GitHub Actions (macOS runner) | 🟡 file workflow có, chưa từng chạy |

**Exit criteria:** build skeleton trên Mac; design tokens chốt → *chưa đạt phần build* (cần Mac).

## Phase 1 — Design foundation + mock UI

| Hạng mục | Trạng thái |
|---|---|
| Design tokens (màu, spacing, radius, typography), 8 theme + theme mặc định Light/Dark | 🟡 code; ✅ tương phản WCAG AA kiểm bằng `scripts/check-contrast.mjs` |
| Component: PrimaryButton, SecondaryButton, LoveCounterView, CoupleAvatar, CountdownCard, MemoryCard, GoalRow, InteractionTile, EmptyState, ErrorState, LoadingSkeleton, SettingsRow, ThemePicker, Toast | 🟡 |
| Điều hướng 5 vị trí: Home · Memories · + · Us · Profile; + mở sheet, giữ tab cũ; NavigationStack riêng từng tab | 🟡 |
| Home (bộ đếm, cột mốc, sự kiện tới, tương tác nhanh, kỷ niệm gần đây, trạng thái chưa ghép/tương lai/lỗi) | 🟡 |
| Memories: Timeline nhóm theo tháng, Album placeholder, Lịch tháng | 🟡 |
| Us: tương tác (6 loại), Goals (tiến độ, lọc, hoàn tác, rollback), Inbox | 🟡 |
| Profile/Settings: Cá nhân hóa, Thông báo (lưu riêng từng máy), Trợ năng | 🟡 |
| Localization vi/en, kiểm tra key bằng `scripts/check-localization.mjs` | ✅ |
| Mock (in-memory) repositories + SampleData chỉ trong DEBUG | 🟡 |
| Unit test: `OurDaysCoreTests` (đếm ngày, cột mốc, 29/2, cuối tháng, DST, timezone), ViewModel tests, UI test điều hướng | 🟡 đã viết, **chưa chạy**; giá trị kỳ vọng của Core được kiểm chéo bằng bản port JS |

**Exit criteria:** component, 5 vị trí navigation, Light/Dark, preview → *đạt về code, cần xác nhận bằng Xcode Previews/Simulator trên Mac.*

## Phase 2 — Auth, onboarding, pairing, Home thật

- Sign in with Apple + Firebase Auth; onboarding 3 trang (không xin mọi quyền ngay).
- Callable functions `createInvite`, `requestPair`, `approvePair`, `cancelInvite`, `unlinkCouple` (mã 6 ký tự, TTL 15', lưu hash/HMAC, rate limit, transaction).
- Firestore Rules cho `users`, `couples`, `invitations`, `pairRequests` + emulator tests (A, B, outsider C, đã hủy ghép, chưa đăng nhập).
- `FirebaseCoupleRepository` thay cho in-memory; listeners theo màn hình.
- **Acceptance:** hai UID ghép được; cả hai thấy cùng ngày yêu; outsider bị từ chối; counter + rules có test.
- **Blocker:** cần Mac + Xcode, Firebase project dev, Java (Firestore emulator), Apple Developer (Sign in with Apple capability).

## Phase 3 — Memories, album, editor, calendar, goals (CRUD thật, media, offline)
## Phase 4 — Tương tác (FCM/APNs), local notifications sáng/tối, Settings
## Phase 5 — Widget, Face ID, quyền riêng tư, export/delete, polish → nghiệm thu V1 trên 2 iPhone
## Phase 6–7 — V2 (chỉ bắt đầu khi V1 ổn định)

Chi tiết tiêu chí từng phase: xem §14–§16 của đặc tả.
