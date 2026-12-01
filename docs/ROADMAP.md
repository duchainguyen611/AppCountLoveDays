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

| Hạng mục | Trạng thái |
|---|---|
| Callable functions: `createCoupleSpace`, `createInvite`, `cancelInvite`, `previewInvite`, `requestPair`, `cancelPairRequest`, `approvePair`, `rejectPair`, `unlinkCouple` | ✅ typecheck + build; logic có **25 test pass** (`npm test`) |
| Mã 6 ký tự/TTL 15'/dùng 1 lần, token QR 256-bit, chỉ lưu HMAC, rate limit, transaction, idempotent, race | ✅ có test |
| Firestore Rules (`users`, `devices`, `couples`, `pairRequests`, backend-only collections) + indexes + TTL | 🟡 viết xong; test Rules (A, B, outsider, đã hủy ghép, ẩn danh) **chưa chạy** — cần Java; CI sẽ chạy |
| iOS: onboarding 3 trang, Sign in with Apple (nonce), `SessionStore` điều hướng gốc | 🟡 |
| iOS: chọn tạo / nhập mã / dùng một mình, thiết lập ngày yêu, tạo mã + QR + đếm ngược, quét QR, xác nhận hai chiều, hiệu ứng ghép đôi, hủy ghép, đăng xuất | 🟡 |
| iOS: `FirebaseAuthService`, `FirebasePairingRepository` (callables + listeners), `FirestoreCoupleRepository`, App Check | 🟡 chỉ dùng khi có `GoogleService-Info.plist` |
| Unit test iOS cho ViewModel ghép đôi + SessionStore | 🟡 viết xong, chưa chạy |
| Mở deep link từ Camera hệ thống | ⏳ (D-23) |
| Firebase project dev, Sign in with Apple capability, App Attest, Blaze, `INVITE_HMAC_KEY` | 🔒 chủ dự án |

- **Acceptance:** hai UID ghép được; cả hai thấy cùng ngày yêu; outsider bị từ chối; counter + rules có test.
  → Logic backend ✅; nghiệm thu đầu-cuối trên 2 iPhone **chưa thể** (cần Mac, Firebase project, Apple Developer).

## Phase 3 — Memories, album, editor, calendar, goals (CRUD thật, media, offline)
## Phase 4 — Tương tác (FCM/APNs), local notifications sáng/tối, Settings
## Phase 5 — Widget, Face ID, quyền riêng tư, export/delete, polish → nghiệm thu V1 trên 2 iPhone
## Phase 6–7 — V2 (chỉ bắt đầu khi V1 ổn định)

Chi tiết tiêu chí từng phase: xem §14–§16 của đặc tả.
