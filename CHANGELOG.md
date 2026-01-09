# Changelog

All notable changes to Focus Sessions, from the first prototype (July 2025) onward.

> **On dates & version control.** Focus Sessions has been in active development since
> **July 2025**. For most of that time it was *not* under Git — it lived as local Xcode
> projects and exported `.app` builds (versions up to **v1.1.3**), developed in bursts over
> many months across a macOS reinstall. A lot of that early material (older sources, the
> `V1.1.2`/`V1.1.3` build archives, CSV exports) was lost during a repository cleanup before
> the project was put on GitHub in **June 2026**. As a result the *commit graph* only shows
> mid-2026 onward, but that is an artifact of when version control started — **not** when the
> work happened. The history below reconstructs the real development arc from the surviving
> code and version bundles. See [HISTORY.md](HISTORY.md) for the development narrative.

The versioning below uses the pre-Git app versions (v0.1 – v1.1.3, 2025) and the
post-Git versions (v0.3.x, 2026) as they actually shipped/were built.

---

## [Unreleased]
- Automated XCTest suite for the shared logic layer.
- iOS share-sheet export/import (currently macOS-only).
- Android version (Kotlin/Compose) — planned, see `docs/ANDROID_PORT.md`.

## [0.3.4] — June 2026
First tagged Git release; macOS + a new iOS target.
### Added
- **iOS app target** (`FocusSessionsiOS`, iOS 17+): tab UI (Timer / Plan / Analytics /
  Settings) reusing the shared model/AI/persistence layer; a phone-native timer + completion sheet.
- Cross-platform layer (`Platform.swift`) so macOS and iOS share one source tree.
- XCTest suite; manual QA checklist (`docs/QA_CHECKLIST.md`); Android port plan (`docs/ANDROID_PORT.md`).
### Fixed
- Crash when deleting a session while its edit sheet was open (stale index binding).
- "Add Previous" manual session silently dropped the selected task.
- Work-folder editor: editing a task blanked the project/folder name.
- Plan parser accepted 12-hour times (misparsing "9:00 PM" as 09:00) — now strict 24-hour.
- Timeline tooltips showed raw category IDs instead of names.

## [0.3.0] — June 2026
The AI + focus-mode wave, and a large data-integrity hardening pass.
### Added
- **AI day-planner** with a streaming chat interface; provider-agnostic — ships with
  **Claude (Anthropic)** and **DeepSeek**, keys stored per-provider in the Keychain.
- Natural-language dates ("tomorrow"), per-day chat persistence, and a plan-vs-actual
  overlay on the timeline.
- **Do Not Disturb**: in-app sound suppression during a block + optional system-Focus Shortcut.
- Day plans for any date; Session History surfaced in the UI.
### Changed
- Dropped the App Sandbox (direct distribution) to allow AI network calls; API keys moved
  to the Keychain.
- Self-describing categories (names stored on each session); backward-compatible decoders
  and a load-failure guard to prevent silent data loss.
- Hardened CSV export/escaping and made import non-destructive.

---

## Pre-Git versions (2025)

> These versions were built and used locally before the project was on GitHub. Dates are
> the months development actually happened; exact days are unavailable (files lost in cleanup).

## [1.1.3] — Autumn 2025
### Changed
- Stability and polish pass on the session/analytics flow; refinements to the folder →
  project → task attribution and the timeline rendering.
- Interactive timeline editing (add/adjust sessions directly on the day view).

## [1.1.2] — Autumn 2025
### Added
- Import/export of session data as CSV (the analytics exports date from this era).
- Manual "add a previous session" entry for backfilling untracked time.

## [1.1.0] — Late Summer 2025
### Added
- Full **Analytics**: today / week / month timelines, category breakdown,
  most-productive-hour, and an hourly heatmap.
- Session editing and history.

## [1.0.0] — Summer 2025
### Added
- **Folder → Project → Task** hierarchy for attributing each 15-minute block.
- A configurable "Procrastinating" category as a first-class concept.
- Persistent categories and per-session notes.

## [0.1.0] — July 2025
### Added
- Initial macOS app: a **15-minute focus timer** with a circular/segmented countdown.
- Basic session logging and categorization.
- Compact/expanded window modes (an ambient timer that blooms into the full UI on completion).
- Early experiments as standalone Swift and WebKit-hosted prototypes before the SwiftUI app took shape.
