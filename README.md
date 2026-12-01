# Our Days ♡

> Every day is a love story — Mỗi ngày bên nhau là một phần của câu chuyện tình yêu.

Ứng dụng iOS native (SwiftUI, iOS 17+) cho cặp đôi: đếm ngày yêu, kỷ niệm, lịch, mục tiêu chung, gửi yêu thương.
**Không** có bất kỳ chức năng theo dõi hoạt động điện thoại, online hay "đã xem".

- Đặc tả (source of truth): [Our_Days_Project_Specification.md](Our_Days_Project_Specification.md)
- Tiến độ & tiêu chí nghiệm thu: [docs/ROADMAP.md](docs/ROADMAP.md)
- Quyết định & giả định: [docs/DECISIONS.md](docs/DECISIONS.md)
- Thay đổi: [CHANGELOG.md](CHANGELOG.md)

**Trạng thái:** đã viết code cho toàn bộ V1 (Phase 0–5) và V2 (Phase 6–7). Backend đã test; app iOS đang được sửa lỗi biên dịch trên CI. Chi tiết: [docs/ROADMAP.md](docs/ROADMAP.md).
Mã Swift **chưa được biên dịch** — được viết trên Windows, không có Xcode. Xem phần "Đã kiểm chứng gì".
Backend: xem [firebase/README.md](firebase/README.md).

## Cấu trúc

```text
.
├── ios/
│   ├── project.yml                 # XcodeGen → OurDays.xcodeproj
│   ├── Packages/OurDaysCore/       # Logic thuần: LocalDate, LoveCounter, Milestones, Recurrence, GoalProgress (+ tests)
│   ├── OurDays/
│   │   ├── App/                    # @main, AppContainer (DI), MainTabView (Home · Memories · + · Us · Profile)
│   │   ├── Core/                   # ViewState, SendState, FeatureFlags
│   │   ├── DesignSystem/           # Theme (10 palette), ThemeStore, Tokens, Components/
│   │   ├── Domain/                 # Entities, repository protocols, clock
│   │   ├── Data/                   # In-memory repositories, SampleData (DEBUG only)
│   │   ├── Features/               # Home, Memories, Create, Us, Profile, Settings
│   │   └── Resources/              # Assets.xcassets, vi.lproj / en.lproj
│   ├── OurDaysTests/               # ViewModel unit tests
│   └── OurDaysUITests/             # Navigation smoke test
├── firebase/                       # firebase.json, Rules (deny-all), functions skeleton
├── scripts/                        # check-localization.mjs, check-contrast.mjs
├── docs/
└── .github/workflows/ci.yml
```

Kiến trúc: View → `@Observable` ViewModel → Repository protocol → (in-memory | Firebase từ Phase 2).
DI qua constructor (`AppContainer`). Logic ngày nằm trong `OurDaysCore` để dùng chung cho app, widget và watchOS.

## Chạy trên Mac

Yêu cầu: macOS + **Xcode 16+**, [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
cd ios
xcodegen generate
open OurDays.xcodeproj          # chọn scheme OurDays, chạy trên iPhone Simulator

# Test
swift test --package-path Packages/OurDaysCore
xcodebuild test -project OurDays.xcodeproj -scheme OurDays \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

Bản Debug dùng dữ liệu mẫu (bắt đầu 30/05/2026). Launch argument `-uiTestingSolo` mô phỏng trạng thái chưa ghép đôi.
Trước khi chạy trên thiết bị thật: điền `DEVELOPMENT_TEAM` và bundle ID trong `ios/project.yml`.

## Kiểm tra chạy được trên mọi máy (Node 18+)

```bash
node scripts/check-localization.mjs   # mọi key dùng trong Swift có đủ vi + en, đúng format specifier
node scripts/check-contrast.mjs       # mọi cặp chữ/nền trong 10 palette đạt WCAG AA 4.5:1
```

## Đã kiểm chứng gì (01/12/2026, trên Windows)

| Kiểm tra | Kết quả |
|---|---|
| `node scripts/check-localization.mjs` | ✅ 378 key, vi + en đầy đủ |
| `firebase/functions`: `npm run typecheck`, `npm test`, `npm run build` | ✅ 41/41 test (ghép đôi, tương tác, xóa tài khoản, V2), build OK |
| `node scripts/check-contrast.mjs` | ✅ 10 palette đạt ≥ 4.5:1 |
| Giá trị kỳ vọng trong `OurDaysCoreTests` (185 ngày, 6 tháng 1 ngày, 200 ngày = 16/12/2026, 1 năm = 30/05/2027, cuối tháng, DST New York, ISO weekday) | ✅ kiểm chéo bằng bản port JS của cùng thuật toán |
| `swift test` (OurDaysCore) trên CI macOS | ✅ (Phase 0–1); test mới chờ CI |
| Biên dịch app iOS trên CI | 🟡 đang sửa lỗi theo từng lần chạy |
| Firestore Rules tests (emulator) | ✅ trên CI (Phase 2); bộ mới chờ CI |

## Firebase

Không có project ID, secrets hay service account trong repo. Không có `GoogleService-Info.plist` thì app iOS chạy
bằng dữ liệu in-memory. Không deploy / bật billing khi chưa được chủ dự án duyệt. Chi tiết: [firebase/README.md](firebase/README.md).
