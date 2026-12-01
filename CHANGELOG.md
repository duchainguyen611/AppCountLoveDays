# Changelog

## [Unreleased] — 2026-12-01 — Phase 3–7

### Added
- Phase 3: memory/journal, event, goal editors on Firestore; author-only edit/delete; versioned memory updates; photo upload to private Storage with thumbnails, album grid and zoomable viewer; content + storage rules and tests.
- Phase 4: `sendInteraction` (idempotent, rate limited, FCM with loc-key), inbox, received-interaction effect; FCM device registration; local morning/night/event/milestone notifications from `NotificationPlanner`.
- Phase 5: widgets (home + lock screen) from an App Group snapshot; Face ID app lock with app-switcher cover; JSON export; account deletion.
- V2: Love Jar, Daily Question, streak check-in (server-enforced secrecy), badges, Special Mode banner, Year Together stories, Live Activity countdown, Apple Watch companion (separate target).
- CI: newest Xcode, error annotations readable without admin rights, watch build step.

### Fixed (from CI)
- `TogetherBreakdown` public initializer; missing backslash in an environment key path; main-actor default argument.

## [Unreleased] — 2026-12-01 — Phase 2 (auth & pairing)

### Added
- Cloud Functions (TypeScript 5.9, firebase-functions 7.4, firebase-admin 14.5): couple space, invites, preview, request/cancel, approve/reject, unlink. Pure `PairingService` + in-memory store with Firestore transaction semantics; 25 unit tests.
- Firestore Rules for users/devices/couples/pairRequests, backend-only invitations/rateLimits; composite indexes; TTL on invitations; rules tests for the emulator.
- iOS: onboarding, Sign in with Apple → Firebase Auth, `SessionStore` root flow, space choice, setup (start date, timezone), invite code + QR + countdown, QR scanner (VisionKit), join/preview/confirm/wait, approval, pairing animation, couple settings with unlink and sign out.
- iOS Firebase services (Auth, Functions, Firestore, App Check) used only when `GoogleService-Info.plist` is present; Firebase iOS SDK 13.2 via SPM.
- CI job for backend typecheck/tests/build and rules tests on the emulator.

### Not verified
- Swift still not compiled; Firestore rules tests not run locally (no Java).

## [Unreleased] — 2026-12-01 — Phase 0 + Phase 1

### Added
- Git repository, folder layout per spec §10.1, XcodeGen project spec (`ios/project.yml`, iOS 17+, vi development language).
- `OurDaysCore` Swift package: `LocalDate` (JDN arithmetic, month-end clamping), `LoveCounter` (elapsed days, y/m/d breakdown, couple timezone), `MilestoneCalculator`, `Recurrence` + `ReminderOffset`, `GoalProgress`, with XCTest suite.
- Design system: 10 palettes (default Light/Dark + 8 named themes), `ThemeStore` (per-device), spacing/radius/typography tokens, components (buttons, cards, counter, avatar, countdown, memory, goal row, interaction tile, empty/error/loading, toast, settings row, theme picker).
- Navigation: Home · Memories · + · Us · Profile; "+" opens the Create sheet and keeps the current tab.
- Screens with mock data: Home, Memories (timeline/album/calendar), Us (interactions, goals, inbox), Profile, Appearance, Notification settings (persisted per device), Accessibility.
- In-memory repositories, DEBUG-only sample data, `FeatureFlags` hiding unfinished features in Release.
- vi/en localization; `scripts/check-localization.mjs`, `scripts/check-contrast.mjs`.
- Firebase skeleton with deny-all Firestore/Storage rules; empty functions package.
- CI workflow (unverified), docs: ROADMAP, DECISIONS.

### Not verified
- No Swift code has been compiled or run (no macOS/Xcode available). See README "Đã kiểm chứng gì".
