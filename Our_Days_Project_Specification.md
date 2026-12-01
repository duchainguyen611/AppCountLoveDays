# OUR DAYS — Tài liệu đặc tả dự án tổng thể

> Every day is a love story — Mỗi ngày bên nhau là một phần của câu chuyện tình yêu.

- Phiên bản tài liệu: 1.0 | Ngày: 01/12/2026
- Nền tảng: iOS native; iOS 17+ (đề xuất)
- Trạng thái: Blueprint sản phẩm và kỹ thuật, chưa triển khai hoặc kiểm thử trên thiết bị thật.
- Phạm vi: V1 và V2; các thông số mặc định, tên thương hiệu, theme và lựa chọn kiến trúc là đề xuất, có thể điều chỉnh.

## 1. Tầm nhìn và yêu cầu đã thống nhất

Our Days là không gian tình yêu riêng của hai người: đếm ngày yêu, ghi lại hành trình, nhắc các dịp quan trọng, xây dựng mục tiêu chung và gửi yêu thương từ xa. Ứng dụng phải đẹp, đơn giản, riêng tư, có giá trị sử dụng lâu dài; không tạo áp lực tương tác.

**Yêu cầu đã duyệt:** app dành cho cặp đôi trên iPhone; giữ các chức năng đếm ngày, kỷ niệm, album, lịch, mục tiêu, ghép nối, tương tác và các chức năng mở rộng đã thảo luận; thông báo tự động chào buổi sáng và chúc ngủ ngon, giờ tùy chỉnh trong Settings.

**Loại bỏ hoàn toàn:** Live Couple Status, theo dõi ứng dụng đang mở, màn hình bật/tắt, trạng thái online, thời điểm hoạt động gần nhất và lịch sử sử dụng điện thoại. Không dùng Screen Time, quyền giám sát hay cơ chế thay thế để suy luận hoạt động của đối phương. Chỉ chia sẻ nội dung và tương tác do người dùng chủ động thực hiện.

## 2. Phạm vi sản phẩm

| ID | Chức năng | Phiên bản | Tiêu chí chính |
|---|---|---|---|
| F01 | Đếm ngày yêu | V1 | Hiển thị ngày đã qua, thời gian lịch chi tiết, ngày bắt đầu |
| F02 | Countdown | V1 | Ngày kỷ niệm, sinh nhật, sự kiện và cột mốc |
| F03 | Ghép nối | V1 | Apple ID riêng, mã mời/QR, xác nhận hai chiều |
| F04 | Timeline | V1 | Tạo, xem, sửa, xóa kỷ niệm theo thời gian |
| F05 | Album | V1 | Ảnh/video chung, thumbnail, tải lên và thử lại |
| F06 | Calendar | V1 | Lịch tháng, sự kiện, nhắc trước |
| F07 | Couple Goals | V1 | Danh sách mục tiêu, phân loại, tiến độ, ảnh hoàn thành |
| F08 | Home Widget | V1 | Small/Medium/Large, số ngày, ảnh, countdown |
| F09 | Lock Screen Widget | V1 | Số ngày hoặc countdown theo loại widget hỗ trợ |
| F10 | Good Morning | V1 | Local notification mỗi sáng, bật/tắt riêng |
| F11 | Good Night | V1 | Local notification mỗi tối, bật/tắt riêng |
| F12 | Notification Settings | V1 | Giờ, nội dung, quyền thông báo, từng loại nhắc |
| F13 | Couple Interactions | V1 | Tim, ôm, nhớ, hôn, lời chúc; push đến người yêu |
| F14 | Cá nhân hóa | V1 | Theme, ảnh, bố cục, Light/Dark/System |
| F15 | Face ID | V1 | Khóa nội dung riêng tư, fallback theo thiết kế |
| F16 | Love Jar | V2 | Thư bí mật, mở ngẫu nhiên hoặc theo ngày |
| F17 | Daily Question | V2 | Hai người trả lời rồi mới mở khóa câu trả lời |
| F18 | Couple Streak | V2 | Check-in tự nguyện, không gây áp lực |
| F19 | Milestone Rewards | V2 | Huy hiệu, theme, sticker, animation |
| F20 | Special Mode | V2 | Theme dịp đặc biệt, slideshow, hiệu ứng |
| F21 | Year Together | V2 | Stories tổng kết hành trình, xuất ảnh tùy chọn |
| F22 | Dynamic Island | V2 | Live Activity đếm ngược ngắn hạn |
| F23 | Apple Watch | V2 | Xem ngày yêu, nhận/gửi tương tác nhanh |

## 3. Design system

### 3.1. Định hướng

Romantic + Minimalist + Premium; màu pastel, nền kem, glassmorphism nhẹ; ảnh là trung tâm. Tránh trang trí dày đặc, chữ khó đọc và hiệu ứng gây chậm. Ưu tiên thao tác một tay, native iOS, hỗ trợ tiếng Việt trước và chuẩn bị localization tiếng Anh.

| Token | Light | Dark |
|---|---|---|
| Background | #FFF9F5 | #18151F |
| Surface | #FFFFFF | #282333 |
| Accent rose | #E88BAA | #EDA4C4 |
| Accent lavender | #C5B5ED | #B9A1EA |
| Soft blush | #F8DFE8 | #362B43 |
| Primary text | #45323F | #F8EFF6 |
| Secondary text | #897680 | #B5A5BC |

Màu accent nhạt dùng trang trí; nút và chữ phải có màu foreground đủ tương phản, kiểm tra thực tế theo WCAG AA. Không dùng màu làm dấu hiệu trạng thái duy nhất.

### 3.2. Typography và component

- SF Pro: nội dung chính, 15–17pt; card title 17–20pt; tiêu đề lớn 28–34pt.
- SF Rounded: bộ đếm 56–80pt, chữ số monospaced; New York/system serif: tiêu đề cảm xúc.
- Spacing: 4/8/12/16/24/32pt; lề 16–20pt; card radius 20–24pt; button radius 14–18pt; nút chính cao khoảng 52pt; vùng chạm tối thiểu 44×44pt.
- SF Symbols; component: PrimaryButton, SecondaryButton, LoveCounter, CoupleAvatar, CountdownCard, MemoryCard, GoalRow, InteractionTile, EmptyState, ErrorState, LoadingSkeleton, SettingsRow, ThemePicker, DatePicker, MediaPicker, Toast, ConfirmationSheet.
- Safe Area, Dynamic Type, VoiceOver, Reduce Motion, Increase Contrast; không cắt chữ tiếng Việt ở kích thước lớn. Haptic nhẹ, tùy chọn tắt.

### 3.3. Theme

| Theme | Nền | Accent | Surface |
|---|---|---|---|
| Sweet Love | #F8DEE7 | #D78DAA | #FFF7F9 |
| Lavender Dream | #E7DFF5 | #9D85CA | #F7F3FF |
| Warm Beige | #EBDCCA | #B08E71 | #FFF7EA |
| Midnight Love | #282138 | #B598E0 | #3B304D |
| Ocean Together | #D8EAF2 | #77A3BE | #F0F9FC |
| Matcha Couple | #E0ECD9 | #86A27B | #F4F8EF |
| Cherry Blossom | #F7E3E7 | #C87789 | #FFF4F7 |
| Pure Minimal | #EEEEEE | #6E6E6E | #FFFFFF |

Theme riêng theo từng máy; hỗ trợ ảnh nền và màu cá nhân. V1 ưu tiên theme mặc định, Dark Mode và token hóa; mở rộng đủ 8 theme sau khi component ổn định. Các theme thưởng thuộc V2. Hình ảnh sử dụng trong mockup trước đây chỉ là tham khảo, không phải tài sản đã được cấp phép.

## 4. Information architecture và user flow

```mermaid
flowchart TD
  A[Splash] --> B[Welcome / Onboarding]
  B --> C[Sign in with Apple]
  C --> D{Không gian cặp đôi}
  D --> E[Tạo không gian / Mã mời]
  D --> F[Nhập mã / Quét QR]
  D --> G[Dùng một mình trước]
  E --> H[Hồ sơ / Ngày yêu]
  F --> I[Xác nhận hai chiều]
  I --> H
  G --> H
  H --> J[Home]
  J --- K[Memories]
  J --- L[Create sheet]
  J --- M[Us]
  J --- N[Profile]
```

Thanh dưới: Home · Memories · nút + · Us · Profile. Nút + là hành động mở bottom sheet, không phải tab nội dung độc lập (prototype trước đây dùng tab để minh họa). Sau khi đóng sheet giữ nguyên tab cũ. NavigationStack riêng từng tab; deep link từ notification/widget mở đúng nội dung sau xác thực và Face ID nếu bật.

- Home: số ngày, cột mốc, sự kiện tới, tương tác nhanh, kỷ niệm gần đây.
- Memories: Timeline / Album / Lịch, chi tiết và chỉnh sửa.
- Create: kỷ niệm, media, sự kiện, mục tiêu, nhật ký; thư tình V2.
- Us: hồ sơ chung, tương tác, Goals; V2 Love Jar, Question, Streak, Rewards, Wrapped.
- Profile: tài khoản, ghép nối, theme, widget, thông báo, bảo mật, dữ liệu, trợ năng.

## 5. Đặc tả từng màn hình

### 5.1. Splash, onboarding, đăng nhập

- App icon: gradient rose–lavender, hai đường cong ghép thành trái tim, nét trắng, điểm sáng nhỏ. Splash nền kem, logo và slogan; launch screen tĩnh, animation trong app sau khi launch.
- Onboarding 3 trang: Đếm từng ngày yêu / Lưu giữ kỷ niệm / Gần nhau hơn; vuốt, chỉ báo trang, bỏ qua. Không xin mọi quyền ngay lần đầu.
- Sign in with Apple dùng control chuẩn, điều khoản và quyền riêng tư; loading, hủy đăng nhập, lỗi, thử lại. Firebase Auth xác thực; không chia sẻ Apple ID.

### 5.2. Ghép nối và thiết lập

Màn hình lựa chọn tạo/nhập mã hoặc dùng một mình. Tạo mã có countdown hết hạn, sao chép, share sheet, QR; nhập mã có validation, camera permission chỉ khi quét, nhập tay thay thế. Preview tên/ảnh người mời, xác nhận của hai bên, hủy yêu cầu, hết hạn, sai mã, đã ghép với người khác. Thành công: hai avatar tiến lại gần và trái tim xuất hiện.

Thiết lập: tên hiển thị, ảnh đại diện, biệt danh, tên cặp đôi, ngày bắt đầu yêu, sinh nhật tùy chọn. Mỗi người quản lý hồ sơ mình; ngày yêu là dữ liệu chung. Nếu tham gia không gian có sẵn, dùng ngày đã thiết lập thay vì tự ghi đè. Thay đổi ngày yêu cần xác nhận rõ và đồng bộ.

### 5.3. Home

```text
Our Days ♡                         [Theme]
Every day is a love story
┌──────────────────────────────────────┐
│       Avatar A   ♡   Avatar B       │
│          Bạn & Người ấy             │
│       Bên nhau từ 30.05.2026        │
│                185                  │
│            ngày yêu nhau            │
│            6 tháng 1 ngày           │
│     Thêm một ngày có nhau...        │
└──────────────────────────────────────┘
[ Cột mốc 200 ngày — còn 15 ngày ]
[ Kỷ niệm tiếp theo ]
Gửi yêu thương: [Tim] [Ôm] [Nhớ] [Chúc]
Khoảnh khắc gần đây → Xem tất cả
Home     Memories      +      Us     Profile
```

Số liệu trên chỉ minh họa: 30/05/2026 đến 01/12/2026 là 185 ngày đã qua; nếu tính ngày bắt đầu là ngày 1 thì 186. Chốt mặc định elapsed days (ngày bắt đầu = 0), hiển thị rõ và dùng thống nhất trên Home, widget, milestone. 200 ngày đạt 16/12/2026 theo quy ước này. 1 năm lịch là 30/05/2027; không đồng nhất mọi năm với 365 ngày. Tính theo lịch Gregorian và timezone chung của cặp đôi; giờ/phút chỉ chính xác nếu có giờ bắt đầu, nếu không ghi rõ tính từ đầu ngày. Xử lý DST, leap day, đổi timezone và thời gian tương lai không hợp lệ.

Ba bố cục đề xuất: photo hero, minimal counter, dashboard dạng card. Chạm bộ đếm mở chi tiết; chạm countdown mở sự kiện; kéo tới kỷ niệm gần đây; tương tác nhanh chỉ gửi khi đã ghép đôi. Trạng thái chưa ghép có CTA mời, vẫn đếm ngày cá nhân.

### 5.4. Memories / Timeline / Album

Timeline mặc định mới nhất trước, nhóm theo tháng/năm, cho phép lọc và sắp xếp. Card: ngày, tiêu đề, ảnh cover, đoạn trích, số media, cảm xúc. Chi tiết: ảnh/video, nội dung, địa điểm tùy chọn nhập thủ công, người tạo; không theo dõi vị trí. Album dạng lưới, cover, số ảnh, xem toàn màn hình, zoom, swipe, video playback. Tạo album, thêm/xóa media, xác nhận xóa; pagination, thumbnail, cache, progress, lỗi retry. Hai người đọc dữ liệu chung; V1 đề xuất chỉ tác giả sửa/xóa nội dung của mình, thao tác xóa album chung cần quy tắc rõ.

### 5.5. Create bottom sheet và editor

6 lựa chọn: kỷ niệm, ảnh/video, sự kiện, mục tiêu, thư tình (V2), nhật ký. V1 ẩn mục chưa triển khai. Editor kỷ niệm: tiêu đề bắt buộc, ngày, nội dung, media, mood, địa điểm tùy chọn. PhotosPicker thay vì xin toàn bộ thư viện; lưu draft, cảnh báo khi thoát có thay đổi, giới hạn media, progress và retry; lưu metadata sau khi upload thành công hoặc dùng trạng thái pending. Nhật ký có thể dùng chung model Memory với type khác.

### 5.6. Calendar / Event detail

Lịch tháng, nút hôm nay, tháng trước/sau, đánh dấu ngày bằng biểu tượng; chọn ngày hiện sự kiện/kỷ niệm. Sự kiện: title, type, date/time, recurrence, reminder, notes. Sinh nhật và kỷ niệm theo năm, kỷ niệm tháng tùy chọn, cột mốc tự tính, buổi hẹn giờ cụ thể, sự kiện tự tạo. Nhắc đúng ngày, trước 1 ngày hoặc 1 tuần. Xử lý ngày 29/2 và cuối tháng bằng quy tắc hiển thị rõ; đề xuất ngày cuối tháng hợp lệ.

### 5.7. Couple Goals

Header tiến độ hoàn thành / tổng số; empty state khi 0 mục tiêu (không chia cho 0). Filter tất cả/chưa xong/hoàn thành; nhóm du lịch, ăn uống, trải nghiệm, giải trí, tương lai. Thêm title, note, deadline tùy chọn, category; tick hoàn thành cập nhật hai máy, confetti nhẹ, gợi ý thêm kỷ niệm. Cho phép hoàn tác và mở lại mục tiêu.

### 5.8. Us / Interactions / Inbox

Hồ sơ chung và bộ đếm nhỏ. 6 tương tác: Love You, Send a Hug, Miss You, Send a Kiss, Good Morning, Good Night. Một chạm gửi, trạng thái đang gửi/đã gửi/lỗi; không tuyên bố đã nhận nếu không có xác nhận phù hợp. Rate limit và chống gửi trùng. Inbox liệt kê tương tác được gửi đến tài khoản, không hiển thị online/seen/hoạt động đối phương. Chạm push mở hiệu ứng toàn màn hình, có nút đóng hoặc gửi lại. Người nhận có thể tắt thông báo tương tác.

### 5.9. Profile / Settings

| Nhóm | Màn hình con |
|---|---|
| Tài khoản | Hồ sơ, ảnh, biệt danh, đăng xuất, xóa tài khoản |
| Cặp đôi | Thông tin chung, ngày yêu, quản lý mã mời, hủy ghép |
| Cá nhân hóa | Theme, Light/Dark/System, ảnh nền, font, bố cục Home |
| Widget | Preview, chọn nội dung, hướng dẫn thêm widget |
| Thông báo | Chào sáng, ngủ ngon, sự kiện, sinh nhật, cột mốc, tương tác, âm thanh |
| Bảo mật | Face ID, khóa tự động, quyền riêng tư, quản lý quyền |
| Dữ liệu | Xuất dữ liệu, quản lý ảnh/video/cache, chính sách xóa |
| Ứng dụng | Ngôn ngữ, trợ năng, giới thiệu, hỗ trợ |

## 6. Thông báo sáng tối — yêu cầu trọng tâm

Mỗi iPhone có cài đặt riêng; không ghi đè giờ của người yêu. Local notification sử dụng UserNotifications, không cần mạng để hệ điều hành phát thông báo đã lên lịch.

| Loại | Giờ mặc định đề xuất | Tùy chỉnh |
|---|---|---|
| Chào buổi sáng | 07:00 | Bật/tắt, giờ, mẫu nội dung |
| Chúc ngủ ngon | 22:30 | Bật/tắt, giờ, mẫu nội dung |
| Kỷ niệm / sinh nhật | 08:00 | Nhắc trước, giờ |
| Cột mốc | 09:00 | Bật/tắt, giờ |
| Tương tác | Khi gửi | Bật/tắt, âm thanh |
| Daily Question (V2) | 20:00 | Bật/tắt, giờ |

```text
< Cài đặt thông báo
THÔNG BÁO HẰNG NGÀY
☀ Chào buổi sáng                     [ON]
   Giờ thông báo                     07:00
   Nội dung                        Tự động >
☾ Chúc ngủ ngon                       [ON]
   Giờ thông báo                     22:30
   Nội dung                        Tự động >
THÔNG BÁO KHÁC
Kỷ niệm                               [ON]
Cột mốc                               [ON]
Tương tác từ người yêu                [ON]
Âm thanh                              [ON]
```

Ví dụ sáng: “Chào buổi sáng, tình yêu! ☀️ Hôm nay lại là một ngày tuyệt vời để yêu thương nhau.” Tối: “Chúc ngủ ngon, tình yêu! 🌙 Thêm một ngày bên nhau đã khép lại.” Cá nhân hóa tên và số ngày nếu người dùng muốn; cung cấp preview và chế độ nội dung chung chung trên màn hình khóa.

**Triển khai:** xin quyền contextual; kiểm tra authorizationStatus, nếu bị từ chối hiển thị hướng dẫn mở iOS Settings. Dùng UNCalendarNotificationTrigger lặp mỗi ngày cho nội dung cố định; ID ổn định theo loại, hủy request cũ khi đổi giờ/tắt. Nội dung thay đổi mỗi ngày cần các request một lần theo cửa sổ hữu hạn và bổ sung khi app có cơ hội chạy; không bảo đảm chạy nền hàng ngày. Có thể dùng nội dung cố định làm fallback thiết kế nếu lịch động hết hạn; tránh thông báo trùng. Không vượt giới hạn pending của iOS, dành quota cho sự kiện. Giờ sáng/tối theo timezone địa phương của thiết bị; kiểm thử đổi timezone, DST, Focus, permission, app đóng, offline, reboot. Không cam kết chính xác tuyệt đối thời điểm hiển thị vì iOS quản lý phân phối.

Push tương tác: Cloud Functions xác thực → lưu interaction → FCM → APNs → iPhone nhận. Phân biệt app tạo lời chúc tự động và lời chúc người yêu chủ động gửi; không giả mạo người gửi.

## 7. V2 — tính năng cảm xúc

- **Love Jar:** hũ thủy tinh và thư pastel; viết thư, chọn random hoặc ngày mở; trạng thái khóa, mở thư với animation. Server kiểm tra quyền và thời điểm mở; không tải nội dung bị khóa xuống client người nhận trước hạn. Cho phép xóa thư chưa mở theo quy tắc sản phẩm.
- **Daily Question:** câu hỏi theo ký ức/tình cảm/tương lai; editor riêng, trạng thái đã trả lời/chưa trả lời trong phạm vi câu hỏi; chỉ đọc câu trả lời của đối phương sau khi cả hai hoàn thành; skip không phạt. Dùng dữ liệu câu trả lời riêng và backend reveal, không chỉ che UI.
- **Streak:** check-in chủ động cả hai cùng ngày theo timezone cặp đôi; lịch tuần, chuỗi hiện tại và dài nhất; đề xuất cơ chế bảo lưu tự nguyện, không nhắc trách móc. Không dùng hoạt động nền hay online để tính.
- **Rewards:** 7, 30, 100, 200, 365, 1000 ngày; huy hiệu First Step, Sweet Month, Love Bloom, Together, First Year, Timeless; mở theme, sticker, khung ảnh hoặc animation; không cần tiền ảo.
- **Special Mode:** Anniversary, Birthday, Valentine, Christmas; bật/tắt; theme theo sự kiện, slideshow, nhạc tùy chọn (có quyền sử dụng và mute), hiệu ứng chúc mừng.
- **Year Together:** stories số ngày, số ảnh/kỷ niệm, số mục tiêu, địa điểm tự nhập, tháng nhiều kỷ niệm; tính từ dữ liệu thật, không cần theo dõi số lượt xem ảnh. Preview và chọn nội dung trước khi xuất/chia sẻ; không tự đăng mạng xã hội.
- **Dynamic Island:** ActivityKit cho countdown ngắn hạn, không chạy vô thời hạn; thiết bị hỗ trợ, fallback trong app/lock screen; kiểm tra giới hạn hệ điều hành.
- **Apple Watch:** SwiftUI watchOS, ngày yêu, tương tác nhanh, thông báo; triển khai sau V1, xác định cơ chế sync qua WatchConnectivity hoặc backend theo thiết kế.

## 8. Widget iOS

- Small: bộ đếm hoặc ảnh + ngày yêu; Medium: ảnh + counter + milestone; Large: dashboard, ảnh và các sự kiện sắp tới.
- Lock screen: accessoryCircular/Rectangular/Inline tùy thiết kế; không giả định ảnh màu đầy đủ ở mọi kiểu.
- WidgetKit + App Groups chia sẻ snapshot tối thiểu (ngày yêu, theme, dữ liệu countdown, ảnh thumbnail nếu được cho phép). Không lưu token/mật khẩu trong shared defaults.
- TimelineProvider lên lịch cập nhật mốc ngày, reload khi dữ liệu chung đổi; iOS có quyền giới hạn tần suất refresh. Widget deep link vào màn hình tương ứng; xóa snapshot khi đăng xuất/hủy ghép; cho phép ẩn dữ liệu nhạy cảm khi khóa máy.

## 9. Animation & micro-interaction

| Hành động | Hiệu ứng | Thời lượng mục tiêu |
|---|---|---|
| Khởi động | Hai nét ghép trái tim | 800–1200 ms, không chặn tải |
| Chuyển tab | Fade/slide nhẹ | 200 ms |
| Chạm counter | Spring scale + haptic | 300 ms |
| Gửi tim | Nở và bay lên | 800 ms |
| Gửi ôm | Hai nhân vật ôm | 1200 ms |
| Nhận tương tác | Heart particles | 1500 ms |
| Lưu kỷ niệm | Ảnh thu vào album | 500 ms |
| Hoàn thành goal | Confetti | 1200 ms |
| Mở thư | Phong bì mở | 1500 ms |
| Ghép đôi | Avatar tiến lại gần | 1800 ms |
| Milestone | Ánh sáng, quà | 2000 ms |
| Đổi theme | Crossfade | 350 ms |

SwiftUI Animation, matchedGeometryEffect, Materials, Canvas, sensoryFeedback/Core Haptics; Rive cho animation tương tác, Lottie cho animation dựng sẵn khi cần. SpriteKit/Metal chỉ thêm nếu profiling chứng minh cần thiết. Respect Reduce Motion, haptic settings, không chạy particle liên tục trong nền; ưu tiên 60 FPS, tận dụng 120 Hz nếu phù hợp thiết bị. Chưa có asset Rive/Lottie thực tế; tạo hoặc mua giấy phép trước tích hợp.

## 10. Tech stack và kiến trúc

| Layer | Công nghệ | Vai trò |
|---|---|---|
| Platform | iOS 17+, Swift, SwiftUI | Native app |
| Architecture | MVVM + Clean Architecture theo feature | Tách UI, nghiệp vụ và dữ liệu |
| Concurrency | Swift async/await, actors, @MainActor | Tác vụ bất đồng bộ an toàn |
| DI | Protocol + constructor injection | Dễ mock và test |
| Backend | Firebase Cloud Functions (TypeScript) | Ghép nối, phân quyền, gửi push, nghiệp vụ bảo mật |
| Auth | Firebase Authentication + Sign in with Apple | UID riêng mỗi người |
| Database | Cloud Firestore | Dữ liệu chung, listeners realtime |
| Local | Firestore offline cache, SwiftData khi cần | Draft, dữ liệu local bổ sung; tránh hai nguồn sự thật |
| Preferences | UserDefaults / AppStorage | Cài đặt từng máy |
| Storage | Cloud Storage for Firebase | Media riêng tư |
| Push | FCM + APNs | Thông báo tương tác |
| Local notifications | UserNotifications | Chào sáng/tối và lịch |
| Widgets | WidgetKit + App Groups | Home / Lock screen |
| QR | Core Image + AVFoundation | Tạo, quét mã |
| Security | Security Rules, App Check, Keychain, LocalAuthentication | Kiểm soát truy cập, Face ID |
| Animation | SwiftUI, Rive, Lottie | Hiệu ứng giao diện |
| Design | Figma | Prototype và component |
| IDE / SCM | Xcode, Git, GitHub, Swift Package Manager | Build, quản lý code và dependency |
| Testing | XCTest/XCUITest, Firebase Emulator Suite | Unit, integration, UI, rules |
| Release | TestFlight / App Store | Phân phối |
| V2 | ActivityKit, SwiftUI watchOS, WatchConnectivity | Mở rộng hệ sinh thái |

Phiên bản SDK và package cụ thể chọn lúc triển khai sau khi kiểm tra compatibility với Xcode/iOS deployment target; không tự giả định bản mới nhất. Ưu tiên native API trước dependency bổ sung. SwiftData không bắt buộc ở MVP nếu Firestore cache đáp ứng được; giữ dữ liệu chung do Firestore quản lý.

```mermaid
flowchart TD
  A[iPhone A - SwiftUI] --> AUTH[Firebase Auth]
  B[iPhone B - SwiftUI] --> AUTH
  A <--> DB[Firestore realtime]
  B <--> DB
  A <--> ST[Private Cloud Storage]
  B <--> ST
  A --> FN[Cloud Functions]
  B --> FN
  FN --> DB
  FN --> FCM[FCM]
  FCM --> APNS[APNs]
  APNS --> A
  APNS --> B
  A --- LA[Local notifications A]
  B --- LB[Local notifications B]
```

### 10.1. Cấu trúc repository đề xuất

```text
OurDays/
├── README.md
├── PROJECT_SPEC.md
├── ios/
│   ├── OurDays.xcodeproj
│   ├── OurDays/
│   │   ├── App/                 # Bootstrap, DI, router, lifecycle
│   │   ├── Core/                # Errors, logging, date, utilities
│   │   ├── DesignSystem/        # Tokens, components, theme
│   │   ├── Domain/              # Entities, repository protocols, use cases
│   │   ├── Data/                # DTOs, mappers, repositories, local cache
│   │   ├── Services/            # Auth, media, pairing, push, local notifications
│   │   ├── Features/
│   │   │   ├── Authentication/
│   │   │   ├── Onboarding/
│   │   │   ├── Pairing/
│   │   │   ├── Home/
│   │   │   ├── Memories/
│   │   │   ├── Calendar/
│   │   │   ├── CoupleGoals/
│   │   │   ├── Interactions/
│   │   │   ├── Notifications/
│   │   │   ├── Profile/
│   │   │   ├── Settings/
│   │   │   └── V2/
│   │   └── Resources/           # Assets, localization
│   ├── OurDaysWidgets/
│   ├── OurDaysTests/
│   └── OurDaysUITests/
├── firebase/
│   ├── functions/src/
│   ├── firestore.rules
│   ├── firestore.indexes.json
│   ├── storage.rules
│   └── firebase.json
└── docs/
```

Feature View → ViewModel → UseCase (khi nghiệp vụ đủ phức tạp) → Repository protocol → Firebase/local implementation. UI state rõ ràng: idle/loading/content/empty/error; thao tác độc lập có pending state. Cancel listeners và Task khi không còn cần; không giữ subscription toàn app một cách tùy tiện. Tách dev/staging/prod bằng build configuration và Firebase project riêng. Không hardcode secrets, service account hoặc APNs signing key trong repo/client.

## 11. Couple Pairing — kết nối hai iPhone

Không dùng Bluetooth, không yêu cầu cùng Wi-Fi. Internet dùng để đồng bộ Firebase và gửi tương tác; dữ liệu đã cache vẫn xem được khi offline. Hai Apple ID khác nhau; mỗi tài khoản có một Firebase UID; tối đa hai thành viên trong một Couple ID.

### 11.1. Quy trình

1. A và B đăng nhập riêng. A tạo không gian (một thành viên) và chọn ngày bắt đầu yêu.
2. A gọi createInvite; backend sinh mã ngẫu nhiên 6 ký tự (ví dụ LOVE26 chỉ là demo), QR chứa token mời có entropy cao. Mã một lần, TTL đề xuất 15 phút, không chứa UID hoặc dữ liệu cá nhân thô.
3. B nhập mã hoặc quét QR; backend xác thực TTL, rate limit, tình trạng tài khoản và trả preview tối thiểu.
4. B xác nhận yêu cầu; A xác nhận B. Có thể hủy trước khi hoàn tất.
5. Backend dùng Firestore transaction kiểm tra cả hai vẫn hợp lệ, ghi membership và activeCoupleId nhất quán, consume invite, cập nhật trạng thái. Không cho tự ghi membership từ client.
6. Cả hai nhận snapshot Couple chung, bắt đầu listeners. B dùng ngày yêu của A; nếu B đã có dữ liệu cá nhân thì yêu cầu quyết định merge/giữ riêng trước khi chuyển, không ghi đè âm thầm.

```mermaid
sequenceDiagram
  participant A as iPhone A
  participant F as Cloud Functions
  participant D as Firestore
  participant B as iPhone B
  A->>F: createInvite
  F->>D: Store invite hash + expiry
  F-->>A: Mã và QR
  B->>F: requestPair(code/token)
  F-->>B: Preview người mời
  B->>F: confirm request
  F-->>A: Yêu cầu ghép nối
  A->>F: approvePair
  F->>D: Transaction: membership + consume invite
  D-->>A: Couple snapshot
  D-->>B: Couple snapshot
```

Invite hết hạn, đã dùng, sai mã, tự ghép với mình, đã ghép, nhiều người nhập cùng mã, hai thiết bị cùng approve, request retry đều phải xử lý. Backend kiểm tra expiry ngay khi truy cập; TTL cleanup không thay thế validation. Lưu hash/HMAC mã mời và token, giới hạn brute force theo UID và tín hiệu phù hợp, App Check hỗ trợ chống abuse; không log mã thô. QR có thể là universal link khi cấu hình domain/associated domains, nhập tay là fallback.

### 11.2. Dữ liệu chung và riêng

| Chung | Riêng |
|---|---|
| Ngày yêu, timezone cặp đôi, tên cặp đôi | Hồ sơ cá nhân, biệt danh riêng |
| Memories, album, calendar, goals | Theme, bố cục, ảnh nền cá nhân |
| Tương tác đã gửi, thư/câu hỏi theo quyền | Giờ và nội dung chào sáng/tối trên từng máy |
| Streak, milestone, tổng kết | Face ID, quyền thông báo, cache, draft |

### 11.3. Hủy ghép và đổi máy

Cần xác nhận hủy ghép rõ ràng, không cần đối phương cho phép để rời. Backend thu hồi quyền, hủy invite, chặn push mới, dừng listeners và purge cache/snapshot trên máy khi nhận thay đổi. Không thể thu hồi bản sao đã tải hoặc xuất trên máy khác. Đề xuất archive không gian cũ, không tự chuyển nội dung sang người mới; chính sách quyền đọc/xuất/xóa sau hủy ghép phải chốt trước release. Cho người dùng biết tác động trước thao tác. Đăng nhập lại bằng Apple ID cũ khôi phục dữ liệu cloud đã sync nếu quyền còn hiệu lực. Token thiết bị cũ phải được thu hồi khi logout, xử lý token rotation và nhiều thiết bị của một UID.

## 12. Firestore data model — đề xuất

```text
users/{uid}
  displayName, avatarPath, activeCoupleId, createdAt, updatedAt
users/{uid}/devices/{deviceId}
  fcmToken, platform, pushPreferences, updatedAt
users/{uid}/privateSettings/{documentId}
  optional user-level settings (không đồng bộ giờ riêng từng máy mặc định)
couples/{coupleId}
  memberIds[], relationshipStartDate (YYYY-MM-DD), startTime?, timezone,
  name, status (solo|active|archived), createdBy, createdAt, updatedAt
couples/{coupleId}/memories/{memoryId}
  authorId, title, body, occurredOn, mood, locationText?, mediaIds[], type,
  createdAt, updatedAt, version
couples/{coupleId}/albums/{albumId}
  authorId, title, coverMediaId?, createdAt, updatedAt
couples/{coupleId}/media/{mediaId}
  uploaderId, albumId?, storagePath, thumbnailPath?, mimeType, sizeBytes,
  status, createdAt
couples/{coupleId}/events/{eventId}
  authorId, title, kind, date, time?, timezone?, recurrence, reminderPolicy, notes
couples/{coupleId}/goals/{goalId}
  authorId, title, note, category, dueDate?, isDone, completedAt?, completedBy?
couples/{coupleId}/interactions/{interactionId}
  senderId, recipientId, type, createdAt, clientRequestId
invitations/{inviteId}            # Backend-only
  issuerId, coupleId, codeHash, tokenHash, expiresAt, status, consumedAt?
pairRequests/{requestId}          # Backend-controlled; scoped preview
  inviteId, requesterId, issuerId, status, expiresAt
couples/{coupleId}/loveLetters/{letterId}   # V2 restricted
couples/{coupleId}/questionSessions/{dateKey} # V2 metadata/reveal status
privateAnswers/{answerId}         # V2 backend-enforced visibility
couples/{coupleId}/checkIns/{dateKey} # V2
couples/{coupleId}/rewards/{rewardId} # V2
```

Ví dụ (ID và ngày minh họa):

```json
{
  "memberIds": ["user_001", "user_002"],
  "relationshipStartDate": "2026-05-30",
  "timezone": "Asia/Ho_Chi_Minh",
  "name": "Our little world",
  "status": "active"
}
```

Dùng Firestore server timestamps cho createdAt/updatedAt; date-only lưu dạng YYYY-MM-DD tránh lệch ngày. Timestamp tuyệt đối cho sự kiện có giờ. Thêm index theo occurredOn, createdAt, category/status tùy query thực tế. Không lưu media binary trong Firestore. Storage path dạng couples/{coupleId}/media/{mediaId}/original, thumbnail; giới hạn size và MIME, xác minh server khi cần, dọn orphan uploads. Không công khai URL download dài hạn hoặc chứa token nếu nội dung riêng tư; dùng truy cập được xác thực và kiểm soát cache.

## 13. Backend contracts, security và đồng bộ

Các callable functions đề xuất: createInvite, previewInvite/requestPair, approvePair, cancelInvite/cancelPairRequest, unlinkCouple, sendInteraction, registerDevice/unregisterDevice, requestDataExport, deleteAccount; V2 submitAnswer/revealAnswers, openLetter, checkIn, claimReward. Mỗi function kiểm tra auth, membership và input; không tin senderId/recipientId từ client, suy ra từ UID và couple record. Backend Admin SDK bypass Rules nên cần kiểm tra quyền riêng trong function.

**Luồng gửi tương tác:** client tạo request ID → sendInteraction xác minh cặp đang active, rate limit → ghi interaction một lần (idempotent) → tác vụ gửi FCM đến device token hợp lệ của người nhận → APNs → deep link. Retry không nhân đôi dữ liệu; dedupe notification theo interactionId ở client khi có thể. Push best effort, inbox là nguồn dữ liệu bền vững. Không gửi nội dung thư riêng hoặc ảnh nhạy cảm trong payload mặc định.

**Rules:** deny by default; chỉ owner đọc/sửa hồ sơ riêng và token; member active đọc dữ liệu chung; quyền sửa từng loại record phải kiểm tra author/membership, field allowlist, timestamp và immutable fields; memberIds/status/activeCoupleId chỉ backend chỉnh. Query Firestore phải phù hợp Rules (rules không phải filter). Storage Rules kiểm tra membership hiện tại, uploader, kích thước, MIME. Thư/câu trả lời V2 bị khóa phải được kiểm soát server, không chỉ ẩn bằng UI. Kiểm thử rules bằng emulator với A, B, outsider C, người đã hủy ghép và unauthenticated.

**Realtime/offline:** listeners theo màn hình/couple; pagination lịch sử; optimistic update cho goal/memory nếu phù hợp, hiển thị pending sync hoặc lỗi. Ghép nối, hủy ghép, gửi tương tác bắt buộc online; không giả báo thành công offline. Xử lý concurrent edits qua version/transaction ở nghiệp vụ quan trọng; thông báo conflict nếu cần. Cache media có giới hạn và purge khi logout; cân nhắc Firestore persistent cache khi dùng chung thiết bị, không hiển thị cache tài khoản cũ sau khi đổi UID. Không khẳng định có mã hóa đầu-cuối: Firebase có bảo mật truyền/lưu trữ, nhưng E2EE cần thiết kế riêng.

**Face ID:** khóa app cục bộ, LocalAuthentication, Keychain cho secret phù hợp, xử lý mất quyền Face ID, background snapshot và thời gian tự khóa. Không dùng Face ID thay thế backend auth. Export dữ liệu có kiểm soát quyền, file tạm được xóa sau khi dùng. Cung cấp chính sách quyền riêng tư và xóa tài khoản/dữ liệu; chốt retention trước public release.

## 14. Trạng thái UX và tiêu chí nghiệm thu

| Trạng thái | UI / hành vi |
|---|---|
| Chưa ghép đôi | CTA mời; tính năng riêng vẫn dùng được |
| Mã sai/hết hạn | Giải thích, nhập lại/tạo mã mới |
| Loading | Skeleton hoặc spinner, không khóa toàn app vô lý |
| Chưa có kỷ niệm | “Mọi câu chuyện đều bắt đầu từ một khoảnh khắc” + CTA |
| Chưa có mục tiêu | Gợi ý tạo mục tiêu đầu tiên |
| Offline | Badge chưa đồng bộ, đọc cache, retry |
| Upload lỗi | Progress, lỗi cụ thể, retry/cancel |
| Permission denied | Mô tả lợi ích, mở Settings, vẫn dùng chức năng khác |
| Face ID lỗi | Fallback phù hợp, không lộ nội dung |
| Xóa/hủy ghép | Xác nhận hậu quả, thu hồi quyền |
| Session hết hạn | Đăng nhập lại, bảo vệ draft hợp lý |

Nghiệm thu V1: cài app trên hai iPhone, đăng nhập bằng hai Apple ID, tạo/nhập mã và xác nhận hai chiều; ngày yêu giống nhau; người A tạo kỷ niệm/goal, B thấy update; B gửi tim, A nhận push nếu có quyền; cả hai đặt hai khung giờ sáng/tối khác nhau, thay giờ/tắt không ảnh hưởng người kia; widget hiển thị đúng quy ước ngày; dữ liệu outsider bị từ chối; hủy ghép chặn truy cập mới; app vẫn đọc dữ liệu hợp lệ đã cache khi offline; không có bất kỳ chức năng theo dõi hoạt động điện thoại nào.

## 15. Testing và chất lượng

- Unit: bộ đếm elapsed/calendar, milestone 200/365/anniversary, leap year/DST/timezone, validation, ViewModel states, notification schedule, theme, goal progress khi 0.
- Integration: Auth mock/emulator, invite TTL, transaction race, idempotency, offline/resync, media upload retry, token rotation, rules và quyền sau unlink.
- UI: onboarding/skip, pairing lỗi/thành công, navigation/deep link, create memory, goal, Settings, large Dynamic Type, Light/Dark, Reduce Motion, VoiceOver.
- Thiết bị thật: APNs/FCM foreground/background/app đóng, local notification offline/Focus, thay giờ, Face ID, widget reload, memory/battery, media permissions. Emulator không thay thế test APNs trên iPhone.
- Performance: đo bằng Instruments, ưu tiên animation 60 FPS khi phù hợp, lazy lists, thumbnails, không tải toàn bộ ảnh/video, hạn chế listeners và read amplification.
- CI: build/test trên macOS runner, lint/format (SwiftLint/SwiftFormat tùy chọn), backend tests/emulator, secrets qua CI. Không coi test thành công nếu chưa chạy; báo rõ lệnh và lỗi.

## 16. Roadmap triển khai theo dependency

| Phase | Công việc | Exit criteria |
|---|---|---|
| 0 | Chốt product decisions, tạo repo, Xcode/Firebase dev, Figma | Build skeleton trên Mac; design tokens chốt |
| 1 | Design foundation + mock UI | Component, 5 vị trí navigation, Light/Dark, preview |
| 2 | Auth, onboarding, pairing, Home/counter | Hai UID ghép được; counter và rules test |
| 3 | Memories, album, editor, calendar, goals | CRUD, media, realtime, offline được kiểm thử |
| 4 | Interaction, notifications, Settings | Push hai iPhone, giờ sáng/tối riêng, retry |
| 5 | Widget, Face ID, privacy, export/delete, polish | V1 acceptance trên thiết bị thật |
| 6 | V2 emotional features | Love Jar, Daily Question, streak, rewards |
| 7 | V2 premium experience | Special Mode, Wrapped, Live Activities, watchOS |

Không bắt đầu V2 khi V1 chưa ổn. Có thể làm local notifications sớm ngay sau Home để kiểm thử yêu cầu trọng tâm. Tách milestone thành PR nhỏ có test và tiêu chí nghiệm thu; feature chưa làm thì ẩn khỏi bản release thay vì nút không hoạt động.

## 17. Chi phí, môi trường và release

Swift/SwiftUI/Xcode miễn phí; GitHub/Figma/Rive có lựa chọn miễn phí tùy điều khoản. Firebase Auth/Firestore có quota miễn phí, Storage/Functions cần kiểm tra billing và quota hiện hành; dự kiến dùng Blaze cho backend và storage, đặt budget alerts (không phải hard cap), rate limits, media compression, retention. Apple Developer Program mức phí tham khảo thường 99 USD/năm, có thể khác theo khu vực/thuế; xác minh trước đăng ký. Không có báo giá đã kiểm chứng tại ngày tài liệu.

Native iOS cần macOS/Xcode để build, ký và chạy simulator. Windows có thể viết code, dùng Claude Code/Codex/VS Code, chạy một số backend tests, nhưng không thay thế Mac cho iOS build/signing. Cần Mac thật hoặc Mac cloud/CI hợp lệ, hai iPhone thực tế và tài khoản developer phù hợp để phân phối TestFlight/App Store. Signing, App IDs, capabilities (Sign in with Apple, push, App Groups), APNs credential và Firebase configuration cần người sở hữu dự án thiết lập. Không commit private keys. Trước release kiểm tra App Store Review Guidelines, privacy disclosure, account deletion, export compliance, permission strings, screenshots và support/privacy URL theo yêu cầu hiện hành.

## 18. Hướng dẫn dành cho Claude Code / Codex

Dùng file này làm source of truth. Yêu cầu trực tiếp của người dùng có ưu tiên cao hơn các đề xuất trong tài liệu.

1. Đọc toàn bộ đặc tả và kiểm tra repository, môi trường, Xcode/Firebase trước khi sửa. Lập implementation plan theo phase, liệt kê dependency và blocker thực tế.
2. Không tự thay đổi nền tảng iOS, đưa tính năng giám sát trở lại, mở rộng scope ngoài V1/V2, hoặc làm mất yêu cầu giờ thông báo riêng từng máy.
3. Tạo design tokens và component reusable, preview bằng mock repositories. Không hardcode dữ liệu demo vào production. UI tiếng Việt; localization keys; typography hỗ trợ dấu tiếng Việt.
4. Áp dụng SOLID/DRY vừa đủ, protocol-based repositories, DI, async/await, error handling, validation, concurrency safety; không overengineer. Tách UI khỏi Firebase calls. Không thêm thư viện chỉ để làm điều native API đã đáp ứng.
5. Xây dựng backend security rules và tests cùng feature; không để rules mở toàn bộ hoặc bỏ xác thực vì demo. Không lưu secrets/log dữ liệu riêng tư. Không deploy production hay xóa dữ liệu nếu chưa được người dùng cho phép.
6. Sau mỗi phase chạy test khả dụng, ghi lệnh, kết quả và phần chưa test; cập nhật README, setup, changelog và checklist. Không claim đã build/test iOS nếu đang trên Windows và không có macOS runner.
7. Ưu tiên chức năng hoạt động thật, sau đó polish animation. Dùng asset placeholder có nhãn rõ cho tới khi có asset được cấp phép. Không tự tạo tài khoản trả phí hay bật billing.
8. Nếu có quyết định chưa chốt, chọn mặc định có thể đảo ngược cho prototype, ghi assumption; quyết định ảnh hưởng quyền dữ liệu, billing hoặc production cần người dùng duyệt trước.

### Prompt khởi động gợi ý

> Hãy đọc toàn bộ Our_Days_Project_Specification.md. Bạn là senior iOS engineer và backend engineer phụ trách Our Days. Kiểm tra môi trường và repository, lập roadmap có acceptance criteria theo tài liệu, rồi triển khai Phase 0 và Phase 1 bằng Swift/SwiftUI, MVVM, design system, mock repository và navigation. Không triển khai tracking hoạt động đối phương. Không bật billing hoặc deploy production. Viết test phù hợp, báo trung thực phần chưa thể chạy vì thiếu macOS/Xcode hoặc cấu hình Firebase. Giữ UI tiếng Việt và mọi yêu cầu đã thống nhất. Khi hoàn thành phase, trình bày cây thư mục, thay đổi, cách chạy, test result và các việc cần người dùng quyết định trước phase tiếp theo.

## 19. Quyết định cần duyệt / giới hạn tài liệu

- Tên Our Days, slogan, logo, 8 theme, màu sắc, 5 vị trí điều hướng và 3 bố cục Home là đề xuất thiết kế; cần duyệt visual cuối cùng.
- 07:00/22:30, invite 6 ký tự/15 phút, iOS 17+, quy ước elapsed days và timezone chung là mặc định đề xuất; không phải tất cả đã được người dùng xác nhận riêng.
- Chính sách sửa/xóa nội dung chung, merge dữ liệu solo, archive/export sau hủy ghép, retention, kích thước media và quota cần chốt trước production.
- Chưa có Figma file, ảnh/animation asset chính thức, mã nguồn SwiftUI/Firebase hay credentials. Wireframe trong Markdown là mô tả thiết kế, không phải prototype tương tác độc lập.
- Giá dịch vụ, phiên bản SDK và quy định App Store có thể thay đổi; cần kiểm tra tài liệu chính thức trước triển khai. Các mục kỹ thuật ở đây là đặc tả đề xuất, chưa được xác nhận bằng test trên thiết bị thật.

**Tài liệu tham chiếu kỹ thuật để tra cứu khi build:**
- Apple SwiftUI: https://developer.apple.com/documentation/swiftui
- Apple UserNotifications: https://developer.apple.com/documentation/usernotifications
- Apple WidgetKit: https://developer.apple.com/documentation/widgetkit
- Apple ActivityKit: https://developer.apple.com/documentation/activitykit
- Firebase iOS: https://firebase.google.com/docs/ios/setup
- Firestore: https://firebase.google.com/docs/firestore
- Firebase Security Rules: https://firebase.google.com/docs/rules
- Firebase Cloud Messaging: https://firebase.google.com/docs/cloud-messaging/ios/client

---
**Kết luận:** Our Days tập trung vào hành trình tình yêu chung, kết nối hai người tự nguyện và lời yêu thương mỗi ngày; không theo dõi điện thoại. V1 phải hoạt động ổn định trên hai iPhone trước khi mở rộng các trải nghiệm V2.
