# Android Port Plan (Kotlin + Jetpack Compose, GrapheneOS-friendly)

> **Status:** plan only. The macOS/iOS app is Swift + SwiftUI; Android needs a **from-scratch rewrite in Kotlin** — Swift/SwiftUI does not run on Android. This document is the architecture and step-by-step build plan to implement in Android Studio. It shares the existing app's *design and API contracts*, not its code.

## Why a rewrite (not a port)

- The app is Swift + SwiftUI. Android is Kotlin/Java + (for modern UI) Jetpack Compose. None of the Swift UI or view code carries over.
- What *does* carry over conceptually: the data model, persistence shape, the AI chat protocol (Claude / DeepSeek HTTP contracts), the planning prompt, and the analytics math. Re-implement these in Kotlin.

## GrapheneOS considerations (good news: mostly easier)

GrapheneOS is hardened Android — a standard APK runs on it. The only real constraints:

- **No Google Play Services / no Firebase.** Don't use any Google-cloud SDK (we don't need one). Avoid Play-Services-dependent libraries (e.g. Google Maps, FCM, Play Billing).
- **Distribution:** ship a signed APK directly, or via **F-Droid** / **Obtainium** / **Accrescent** (Accrescent is GrapheneOS-recommended). No Play Store required.
- **Network permission:** the AI calls need `<uses-permission android:name="android.permission.INTERNET"/>`. That's it — no special GrapheneOS handling.
- **Secret storage:** use Android **EncryptedSharedPreferences** (Jetpack Security) or the **Keystore** for the API key — the analog of the macOS Keychain.

## Target stack

| Concern | Choice |
|---|---|
| Language | Kotlin |
| UI | Jetpack Compose (Material 3) |
| Min SDK | 26+ (covers all GrapheneOS-supported devices) |
| Async | Kotlin coroutines + `Flow` (maps cleanly to the Swift `async`/`AsyncStream` streaming) |
| HTTP / SSE | **Ktor client** (has SSE support) or OkHttp + manual SSE line parsing |
| JSON | `kotlinx.serialization` |
| Persistence | **DataStore (Preferences)** for the UserDefaults-style JSON blobs; or Room if you want querying |
| Secret storage | `EncryptedSharedPreferences` (androidx.security:security-crypto) |
| Build | Gradle (Kotlin DSL) |

## Architecture mapping (Swift → Kotlin)

Re-implement these, mirroring the existing files:

| Swift (this repo) | Kotlin equivalent |
|---|---|
| `Session`, `CategoryData`, `Category` (`Models 2/Session.swift`) | `data class` + `@Serializable`. Keep the same JSON keys for cross-app compatibility. Replicate the **decodeIfPresent defaults** as nullable fields with defaults. |
| `SessionManager` (load/save, analytics, `loadFailed` guard) | A repository class over DataStore. Keep the **load-failed guard** (don't overwrite a blob that failed to decode). Port `categoryBreakdown`, `mostProductiveHour`, `totalMinutes`, `exportToCSV`. |
| `DayPlan` / `PlanBlock` / `DayPlanManager` (per-day plans keyed by date) | `data class` + repository. Same per-day keying and `decodeIfPresent` tolerance. |
| `AIPlanner` / `AIChatPlanner` + `ClaudePlanner`/`DeepSeekPlanner` (`AIPlanner.swift`, `AIChat.swift`) | An `interface AiChatPlanner` with Claude and DeepSeek implementations using Ktor. **Reuse the exact request/response contracts** documented below. Stream via `Flow<String>`. |
| `ChatPrompt` / `PlanPrompt` (system prompt, `extractPlan`, `displayText`, `lastClosedPlanJSON`) | Port verbatim — the prompt text and the ```plan fenced-block extraction logic are platform-independent. |
| `DNDManager` | Android can't toggle system DND silently either, BUT it has a real API: `NotificationManager.setInterruptionFilter` requires the user to grant **DND access** (`ACCESS_NOTIFICATION_POLICY`). So Android can actually do *more* than macOS here — offer real DND toggling with a one-time permission grant. In-app sound suppression is trivial. |
| `Keychain` | `EncryptedSharedPreferences`, one entry per provider (`apiKey-claude`, `apiKey-deepseek`). |
| `ChatStore` (per-day chat persistence) | DataStore JSON map keyed by `yyyy-MM-dd`. |
| SwiftUI views | Compose screens (see UI section). |

## AI request/response contracts (reuse exactly)

**Claude (Anthropic Messages API)** — `POST https://api.anthropic.com/v1/messages`
- Headers: `x-api-key: <key>`, `anthropic-version: 2023-06-01`, `content-type: application/json`
- Body: `{ "model": "claude-opus-4-8", "max_tokens": 4096, "stream": true, "system": <prompt>, "messages": [{role, content}] }`
- SSE: lines `data: {...}`; take `content_block_delta` events where `delta.type == "text_delta"` → `delta.text`.

**DeepSeek (OpenAI-compatible)** — `POST https://api.deepseek.com/chat/completions`
- Headers: `Authorization: Bearer <key>`, `content-type: application/json`
- Body: `{ "model": "deepseek-chat" | "deepseek-reasoner", "max_tokens": 4096, "stream": true, "messages": [{role, content}] }`
- SSE: `data: {...}` (and a final `data: [DONE]`); take `choices[0].delta.content`.

Both: the assistant streams prose followed by a fenced ` ```plan {"date":"YYYY-MM-DD","blocks":[...]} ``` ` block. Extract the **last closed** plan fence only (never parse a half-streamed fragment), then map to `DayPlan`.

## UI (Compose) — phone-tailored

A bottom `NavigationBar` with tabs (this is the iOS-tailored layout adapted to Android):

1. **Timer** — circular/segmented 15-min countdown; start/pause/reset; on completion a bottom sheet to attribute the block (folder → project → task) and note accomplishments.
2. **Plan** — the day plan list with a date picker; "Plan with AI" opens the streaming chat screen (LazyColumn of message bubbles + input with send-on-enter; the proposed schedule renders inline; Save commits to the day).
3. **Analytics** — today/week/month; category breakdown; timeline with the plan overlaid (faint "intended" bars behind real sessions); most-productive-hour.
4. **Settings** — provider picker (Claude/DeepSeek) + per-provider key (EncryptedSharedPreferences); DND toggles (offer real system DND via the notification-policy permission); CSV export via Android share intent.

## Build steps

1. New Android Studio project, Empty Compose Activity, Kotlin DSL, min SDK 26.
2. Add deps: Compose BOM + Material3, `kotlinx-serialization-json`, Ktor client (CIO engine + SSE) **or** OkHttp, `androidx.datastore:datastore-preferences`, `androidx.security:security-crypto`.
3. Implement the data layer (models + repositories + DataStore) and unit-test the analytics math against the Swift results.
4. Implement the AI clients (Claude + DeepSeek) with streaming `Flow<String>`; verify against the contracts above.
5. Build the four Compose screens.
6. `INTERNET` permission in the manifest; EncryptedSharedPreferences for keys; optional DND permission flow.
7. Sign a release APK; distribute via Accrescent / F-Droid / direct APK (no Play Services).

## Effort

This is a multi-session, ground-up build in a different language and toolchain. It is **not** incremental on the existing Swift code. If a single shared codebase across Mac + iPhone + Android is the real goal, evaluate **Kotlin Multiplatform** (share the data/AI layer, native UI per platform) or **Flutter/React Native** (one UI everywhere) before committing to a separate native Android app — see the "cross-platform" discussion.
