# Changelog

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
