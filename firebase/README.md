# Firebase backend — Our Days

Cloud Functions (TypeScript, Node 22) + Firestore/Storage Security Rules.

## Đã có (Phase 2)

| Callable | Việc làm |
|---|---|
| `createCoupleSpace` | Tạo không gian một mình (`solo`) với ngày bắt đầu, timezone, tên |
| `createInvite` / `cancelInvite` | Mã 6 ký tự + token QR, TTL 15', dùng 1 lần; chỉ lưu HMAC |
| `previewInvite` | Xem trước người mời (giới hạn số lần thử) |
| `requestPair` / `cancelPairRequest` | B gửi / rút yêu cầu ghép đôi |
| `approvePair` / `rejectPair` | A chấp nhận (transaction ghi membership) / từ chối |
| `unlinkCouple` | Một bên rời đi; couple → `archived`, cả hai mất `activeCoupleId` |

Mọi function lấy uid từ Firebase Auth, không tin uid do client gửi, và tự kiểm tra quyền (Admin SDK bỏ qua Rules).
Logic nằm trong `functions/src/pairing/service.ts`, không phụ thuộc Firebase, nên test được bằng bộ nhớ.

## Chạy test (không cần tài khoản Firebase)

```bash
cd firebase/functions
npm ci
npm run typecheck      # tsc trên src + test + test-rules
npm test               # 25 test logic ghép đôi (Node ≥ 22.18)
npm run build          # → lib/

# Rules tests: cần Java 11+ và Firestore emulator
cd ..
npx firebase-tools@15.37.0 emulators:exec --only firestore --project demo-ourdays "npm --prefix functions run test:rules"
```

## Chạy emulator đầy đủ cho app iOS

1. Tạo `functions/.secret.local` (đã git-ignore):
   ```
   INVITE_HMAC_KEY=<chuỗi ngẫu nhiên ≥ 32 ký tự, ví dụ: openssl rand -base64 48>
   ```
2. `cd firebase && npx firebase-tools@15.37.0 emulators:start --project demo-ourdays`
3. Chạy app Debug với launch argument `-useFirebaseEmulator` **và** có `GoogleService-Info.plist` (của project dev) trong target.

## Việc chủ dự án cần làm trước khi deploy (không tự động)

- Tạo Firebase project **dev** (và sau đó staging/prod), sao chép `.firebaserc.example` → `.firebaserc`.
- Bật Authentication → Sign in with Apple; cấu hình Services ID / key ở Apple Developer.
- Bật App Check (App Attest) cho app iOS.
- Gói **Blaze** là bắt buộc để deploy Cloud Functions — chỉ bật khi bạn quyết định, kèm budget alert.
- `firebase functions:secrets:set INVITE_HMAC_KEY`
- Deploy: `firebase deploy --only firestore:rules,firestore:indexes,functions` (dev trước).
