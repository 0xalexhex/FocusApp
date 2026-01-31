# Focus Sessions — Manual QA Checklist

A full manual QA pass for the Focus Sessions app. Every interactive control and
every feature area is listed as a checkbox with exact steps, the expected result,
and a platform tag.

## How to use this document

- Work top to bottom. Check a box only when the **Expected** result is observed exactly.
- If a step fails, note the actual behavior next to the item before moving on.
- Each item is tagged with the platform(s) it applies to:
  - **[macOS]** — only on the Mac app.
  - **[iOS]** — only on the iPhone/iPad build.
  - **[Android]** — only on the planned Android (Kotlin) app.
  - **[all]** — behavior should hold on every platform.
- Where platforms diverge, the difference is called out in the item text.
- **Debug builds seed fake "today" sessions** (`SessionManager.addTestSessions()`, `#if DEBUG`).
  Do analytics/empty-state testing on a **Release** build or after clearing data, or the seeded
  data will mask real behavior.

## Platform status

| Platform | Status |
|---|---|
| **macOS** | **Shippable / testable now.** SwiftUI + AppKit, the canonical build. Unsandboxed direct-distribution (network entitlement for AI). All items tagged [macOS]/[all] are testable today. |
| **iOS** | **Shared logic ready, UI in progress.** The models, view-models, AI/DND logic compile cross-platform (see `Platform.swift` shims), but the iOS UI is not finished and several paths are stubbed (CSV export/import show "available on the Mac app"). [iOS] items are aspirational/partial — verify only what builds. |
| **Android** | **Planned only — not built.** A from-scratch Kotlin + Jetpack Compose rewrite per `docs/ANDROID_PORT.md`. None of this is testable yet. [Android] items are the acceptance criteria for that future build; mark N/A until the app exists. |

> Note: macOS exposes **no** API to toggle system Focus/DND directly; iOS likewise. **Android can**
> do real system DND via the `ACCESS_NOTIFICATION_POLICY` permission (planned). Verify in-app DND
> and the optional Shortcuts trigger on macOS; verify real system DND only on Android.

---

## 1. Timer

- [ ] **Start a session** — From the main view, click **Start Session**. **Expected:** button set changes to **Pause**; the 15 minute bars begin filling left-to-right; the countdown is 15:00 → counting down (900 s hardcoded). **[all]**
- [ ] **Pause** — While running, click **Pause**. **Expected:** countdown stops; button set returns to **Resume** / **Reset** / **Add Previous**; bars freeze at current fill. **[all]**
- [ ] **Resume** — After pausing (timeRemaining < 900), click **Resume**. **Expected:** label reads "Resume" (not "Start Session") because timeRemaining < 900; countdown continues from where it stopped. **[all]**
- [ ] **Reset** — After starting then pausing, click **Reset**. **Expected:** timer returns to 15:00, bars empty, button shows "Start Session"; **Reset** button disappears (only shown when timeRemaining < 900). **[all]**
- [ ] **Reset button hidden at full** — Before starting (timeRemaining == 900). **Expected:** no Reset button is shown; only Start Session + Add Previous. **[all]**
- [ ] **Segmented minute bars fill** — Start the timer and watch. **Expected:** there are exactly **15** bars; each bar fully fills over one minute of elapsed time; the currently-elapsing bar shows partial (gradient) fill; not-yet-reached bars stay the base blue (#0ea5e9). **[all]**
- [ ] **Continuing label (compact only)** — Enter compact mode after a prior session with a saved folder. **Expected:** "Continuing: <lastFolder>" appears above the bars; only in compact mode and only if `lastSelectedFolder` is non-empty. **[all]** (label logic), display is the same on iOS/Android.
- [ ] **Toggle to compact mode** — Click the chevron-up button under the timer. **Expected:** UI collapses to the timer section only; window animates to 600×260 and re-centers. **[macOS]** (window resize). On **[iOS]/[Android]** there is no resizable window — verify only the compact layout switch, no resize.
- [ ] **Toggle back to full mode** — In compact mode click chevron-down. **Expected:** full UI returns; window animates to 680×1131 and re-centers. **[macOS]**; layout-only on **[iOS]/[Android]**.
- [ ] **Window honors min sizes** — Try to shrink the macOS window. **Expected:** can't go below 680×600 in full mode (600×260 in compact). **[macOS]** only.
- [ ] **Completion overlay triggers** — Let the timer reach 0:00 (or use the debug `testCompleteSession()` which sets timeRemaining to 1). **Expected:** `sessionComplete` becomes true; a dimmed black overlay (0.8 opacity) appears with the "Session Complete! 🎉" attribution card. **[all]**
- [ ] **Completion sound** — When the block completes. **Expected:** the system chime plays (NSSound "Glass" on macOS; AudioServices 1057 on iOS). If in-app DND is on AND focusing, in-session sounds are suppressed — but the completion chime still fires because focus ends before the chime. **[all]**
- [ ] **Completion expands window if compact** — Complete a block while in compact mode. **Expected:** window expands to 680×630 to show the attribution card; on dismiss it restores to compact 600×260. **[macOS]** only; iOS/Android show the sheet/overlay full-screen.
- [ ] **Auto-restart after save** — Complete a block, fill attribution, click **Save & Continue**. **Expected:** session is saved, overlay dismisses, AND a brand-new timer starts automatically (timeRemaining 900 → running). **[all]**
- [ ] **Exit without saving** — On the completion overlay, click **Exit**. **Expected:** timer resets to 15:00, selectedCategories cleared, overlay dismisses; **no** new timer auto-starts and **no** session is saved. **[all]**

---

## 2. Session completion / attribution

(`SimpleSessionCompleteView`, inline in `ContentView.swift`)

- [ ] **Folder selection drives task list** — On the completion overlay, click a folder button (Work folders shown as colored chips). **Expected:** the selected folder highlights; the "How did you spend your time?" section appears showing that folder's **projects**, each with its **tasks** as increment buttons. **[all]**
- [ ] **Task increment** — Tap a task button. **Expected:** its count goes to 1; tapping again increments (1→2→3…). The colored count badge and a minus button appear. **[all]**
- [ ] **Task decrement** — Tap the minus on a task with count ≥ 1. **Expected:** count decrements; at 0 the task key is removed from selection entirely. **[all]**
- [ ] **Procrastinating always available** — Regardless of which folder is selected. **Expected:** a "Procrastinating" (configurable name/color) button is always shown under the projects, keyed `"procrastinating"`. **[all]**
- [ ] **Multi-task proportional preview bar** — Select two+ tasks with different counts (e.g. Strategy=3, Research=1). **Expected:** the preview bar fills proportionally (75% / 25%), each segment in the task's color; sorted by key. **[all]**
- [ ] **Preview bar hidden when empty** — With no tasks selected. **Expected:** no preview bar shown. **[all]**
- [ ] **Notes entry** — Type into "What did you accomplish?". **Expected:** placeholder disappears; text is captured into `sessionNotes`. **[all]**
- [ ] **Set as default (notes)** — With non-empty notes, click **Set as default**. **Expected:** button reads "Default saved!" for ~2s then reverts; the notes are stored (`defaultSessionNotes`) and pre-fill the next completion. Button is **disabled** when notes are empty. **[all]**
- [ ] **Reset clears everything** — Click **Reset** in the notes header. **Expected:** selectedFolder, selectedCategories, and notes all clear; `lastSelectedCategories` and `lastSelectedFolder` are removed from storage. **[all]**
- [ ] **Validation: no folder** — Click **Save & Continue** with no folder selected. **Expected:** "Missing Information" alert: "Please select what you were working on!" **[all]**
- [ ] **Validation: no task** — Select a folder but no tasks, click **Save & Continue**. **Expected:** alert: "Please select how you spent your time!" **[all]**
- [ ] **Save with valid data** — Select folder + ≥1 task, click **Save & Continue**. **Expected:** session saved with description `"[folderName] notes"`; overlay dismisses; new timer starts. **[all]**
- [ ] **totalCount correctness** — Save with task counts e.g. 3 + 1 + 2. **Expected:** the saved session's `totalCount` equals the sum (6). Verify in the timeline tooltip / analytics that proportions reflect 3:1:2. **[all]**
- [ ] **categoryName is stored** — Save a session, then later **rename or delete** that task in the editor, then view analytics/CSV. **Expected:** the session still shows the **original** task name (the name is captured at logging time into `CategoryData.categoryName`), not the raw UUID key. **[all]**
- [ ] **Last selections persist** — Save a session, complete another block. **Expected:** the next completion overlay pre-selects the previously chosen folder and pre-fills the previous category counts (`lastSelectedFolder` / `lastSelectedCategories`). **[all]**
- [ ] **Edit folders from overlay** — Click **Edit** in the overlay header. **Expected:** the Work Folder editor sheet opens; changes are reflected immediately in the folder/task chips. **[all]**

---

## 3. Manual "Add Previous" session

(`ManualSessionView`, opened from the **Add Previous** button under the timer)

- [ ] **Open the sheet** — Click **Add Previous** (only visible when timer not running). **Expected:** "Add Previous Session" sheet opens. **[all]**
- [ ] **Date picker** — Change the **Date**. **Expected:** a compact date picker; the selected date becomes the session's `date`. **[all]**
- [ ] **Start/End time range** — Set Start and End times. **Expected:** "Duration: N minutes" updates live to the difference (minimum 1 minute). **[all]**
- [ ] **Folder selection** — Pick a Work Folder. **Expected:** folder highlights; the **Task** section appears. **[all]**
- [ ] **Task list source** — Inspect the task choices. **Expected:** tasks come from `sessionManager.categories` (the two legacy entries: **Strategy**, **Research**) plus a **Procrastinating** button. NOTE: this view uses the legacy category list, **not** the selected folder's hierarchy — confirm this is intended vs. the completion overlay which uses the real hierarchy. **[all]**
- [ ] **Task is actually recorded (regression)** — This was a bug. Select a folder + a task + duration, save, then open the session in the timeline/history. **Expected:** the saved session carries a real category (count 1, totalCount 1) with the task's name and color — it is **not** an empty/uncategorized block. **[all]**
- [ ] **Notes** — Type optional notes. **Expected:** description becomes `"[folder] notes"`, or `"[folder]"` if notes empty. **[all]**
- [ ] **Validation: no folder** — Save with no folder. **Expected:** "Please select a work folder" alert. **[all]**
- [ ] **Validation: no task** — Save with folder but no task. **Expected:** "Please select a task" alert. **[all]**
- [ ] **Saved session uses Start time as timestamp** — Save with date X and start time T. **Expected:** the session's `timestamp` is the start time, `date` is the chosen date, `duration` is the computed minutes. Confirm it lands at the correct position on that day's timeline. **[all]**
- [ ] **Cancel** — Click **Cancel**. **Expected:** sheet dismisses, nothing saved. **[all]**

---

## 4. Analytics

(`AnalyticsView` / `TimelineView`)

- [ ] **Today / Week / Month tabs** — Toggle the segmented picker. **Expected:** all stat cards, timeline, and breakdown recompute for the selected range (today = `isDateInToday`; week = last 7 days; month = last 30 days). **[all]**
- [ ] **Stat card: Total Time** — **Expected:** shows `Xh Ym`, summing each session's real `duration` in range. **[all]**
- [ ] **Stat card: Sessions** — **Expected:** count of sessions in range. **[all]**
- [ ] **Stat card: Avg Session** — **Expected:** `Nm` = total minutes / session count (integer division); "0m" when no sessions. **[all]**
- [ ] **Stat card: Most Productive** — **Expected:** the hour with the most sessions, formatted "9 AM"/"2 PM"; "-" when there are none. **[all]**
- [ ] **Category breakdown proportional** — With a multi-task session. **Expected:** "Work Flow" lists each category with `Xh Ym` and a percentage bar; minutes are split **proportionally** (`data.count / totalCount × duration`), sorted by percentage descending. **[all]**
- [ ] **Breakdown empty state** — In a range with no sessions. **Expected:** "No work flow data yet". **[all]**
- [ ] **Today timeline rendering** — On Today. **Expected:** a horizontal 7 AM–11 PM timeline (80 px/hour, 1280 px wide) with hour grid lines and labels; each today session rendered as a block at its time, width scaled by duration (min 20 px). **[all]**
- [ ] **Multi-category timeline block** — A session with 2+ categories. **Expected:** the block is split into proportional colored segments. **[all]**
- [ ] **Week timeline** — Switch to Week. **Expected:** 7 day rows (today + 6 prior), each with that day's session bars and a "N sessions" count. **[all]**
- [ ] **Month timeline** — Switch to Month. **Expected:** 4 collapsible week rows; expanding a week reveals per-day rows; each week header shows a session count and top-3 category color dots. **[all]**
- [ ] **Plan overlay (planned blocks behind real sessions)** — On Today, with a saved day plan for today. **Expected:** each planned block appears as a **faint dashed** "intended" bar (`PlannedBlockBar`) behind the solid real-session blocks, labeled with the task/project name; tooltip "Planned: … — goal". Blocks outside 7 AM–11 PM are not drawn. **[all]**
- [ ] **Heatmap toggle** — Click **Show Detailed Hourly Heatmap**. **Expected:** a 7×24 weekly hourly heatmap appears (last 7 days, intensity scaled to max 5 sessions/hour); button label flips to "Hide…"; toggling again hides it. **[all]**
- [ ] **Session detail popover** — Click a timeline session block (not in add mode). **Expected:** a popover shows time, duration, date, description, per-category percentages, and an **Edit Session** button; clicking the same block again closes it. **[all]**
- [ ] **Edit session opens correct sheet (regression)** — In the popover click **Edit Session**. **Expected:** the `SessionEditView2` sheet opens for that session — **not** the "Debug: Session Edit Error" fallback. (The fallback only shows if the session no longer exists in the store.) **[all]**
- [ ] **Edit-session no longer crashes (regression)** — Open edit on a session, change notes, save; reopen edit and delete. **Expected:** no crash. Edits operate on a copy keyed by id, written back by id (no stale array-index binding). **[all]**
- [ ] **Delete from edit (regression)** — In the edit sheet click **Delete** → confirm. **Expected:** the session is removed from the store and the sheet dismisses; the timeline updates; no crash. **[all]**
- [ ] **Drag-to-add on today timeline** — On Today, click **Add**, then click-drag across the timeline. **Expected:** a blue selection overlay tracks the drag; on release (if ≥ 5 minutes) a **Quick Add** sheet opens prefilled with that start/end time. A drag shorter than 5 min does nothing. **[all]** (drag) — note touch-drag on **[iOS]/[Android]** vs mouse-drag on **[macOS]**.
- [ ] **Quick Add flow** — In the Quick Add sheet: pick folder → project → tasks → notes → **Save Session**. **Expected:** session saved at the dragged time range with proportional categories and description `"[folder - project] notes"`. Validation alerts for missing folder/project/tasks. **[all]**
- [ ] **Add-mode cancel** — Click **Cancel** (the Add button toggled to Cancel). **Expected:** add mode exits; clicking blocks selects them again (no drag). **[all]**

---

## 5. Day Plan

(`DayPlanView`)

- [ ] **Plan title reflects date** — Change the plan date picker. **Expected:** title shows "Today's Plan" for today, "Tomorrow's Plan" for tomorrow, else "Plan — EEE, MMM d". **[all]**
- [ ] **Date picker allows past AND future** — Move the date picker backward and forward. **Expected:** any date is selectable (the picker is unbounded here); the plan shown updates per day. Plans are keyed per start-of-day. **[all]**
- [ ] **Empty plan state** — On a day with no plan. **Expected:** "No plan yet. Tap 'Make a plan'…" message; the button label reads **Make a plan**. **[all]**
- [ ] **Plan rows render** — On a day with a saved plan. **Expected:** each block shows start time, duration, task/project name, goal, and an attribution line (folder › project) for task-backed blocks only (ad-hoc blocks show none); button label reads **Replan**. **[all]**
- [ ] **Per-block status menu** — Click a block's status chip → choose Planned / Done / Skipped / Procrastinated. **Expected:** the chip text and color update (Planned=gray, Done=green, Skipped=orange, Procrastinated=red); non-planned rows dim to 0.7 opacity; the change persists. **[all]**
- [ ] **Plan persists per day** — Set a plan for today and one for tomorrow; switch between days; relaunch the app. **Expected:** each day reloads its own plan; future-dated plans survive until that day passes; plans older than ~90 days are pruned on load. **[all]**

---

## 6. AI chat planner

(`PlanChatView`, opened via Make-a-plan / Replan)

- [ ] **Open chat** — Click **Make a plan** / **Replan**. **Expected:** the "Plan with AI" sheet opens with a greeting message and the input focused. **[all]**
- [ ] **Provider shown** — Inspect the header subtitle. **Expected:** "via <provider display name>" reflects the provider chosen in Settings (Claude (Anthropic) or DeepSeek). **[all]**
- [ ] **Streaming reply** — With a valid API key set, type fixed commitments + tasks (e.g. "calls at 9 and 3; need to read the book, do emails, and a deep-work session") and press Enter / click send. **Expected:** an assistant bubble streams in token-by-token; the raw ```plan JSON block is hidden from the bubble (prose only). **[all]**
- [ ] **Proposed-schedule preview** — As/after the reply completes. **Expected:** a "PROPOSED SCHEDULE" card lists each block (time, task/goal, duration); it only appears once a **complete** ```plan fence has arrived (never from a half-streamed fragment). **[all]**
- [ ] **Natural-language date moves target** — Ask it to "plan tomorrow instead". **Expected:** the assistant emits a plan with tomorrow's date; the header date picker auto-advances to that day (`targetDate` follows the plan's date). **[all]**
- [ ] **Save plan commits to the right day** — Click **Save plan**. **Expected:** the latest extracted plan is saved to `targetDate` (blocks sorted by start time); the Day Plan view jumps to that day and shows the blocks; the sheet dismisses. Button is disabled when there is no plan / empty plan. **[all]**
- [ ] **Multi-turn refinement** — After a plan, reply "move the deep-work block to the afternoon". **Expected:** the assistant returns a full updated schedule (all blocks, not just the change); the preview updates. **[all]**
- [ ] **Chat persistence per day** — Have a conversation for a day, close the sheet, reopen it for the same day. **Expected:** the prior messages reload and the latest plan is re-extracted from them. A conversation that is only the canned greeting is **not** persisted. **[all]**
- [ ] **Switching day reloads its chat** — In the sheet, change the date picker to another day. **Expected:** that day's saved conversation (or a fresh greeting) loads. **[all]**
- [ ] **Error when no API key** — With no key for the selected provider, send a message. **Expected:** inline red error "Add a <provider> API key in Settings first."; the empty assistant bubble is not left dangling. **[all]**
- [ ] **Network/API error surfaces** — Use an invalid key or kill the network, send a message. **Expected:** a readable error (HTTP status / network message) appears; the empty assistant placeholder is removed; streaming stops. **[all]**
- [ ] **Claude provider works** — Set provider = Claude, add an Anthropic key, plan. **Expected:** request hits the Anthropic Messages API (model `claude-opus-4-8`, `x-api-key` + `anthropic-version` headers); reply streams via `content_block_delta`/`text_delta`. **[all]**
- [ ] **DeepSeek provider works** — Set provider = DeepSeek, add a DeepSeek key, plan. **Expected:** request hits `api.deepseek.com/chat/completions` (Bearer auth); reply streams via `choices[].delta.content`; final `[DONE]` ends the stream. **[all]**
- [ ] **DeepSeek model picker** — In Settings with DeepSeek selected, switch between **deepseek-chat (fast)** and **deepseek-reasoner (R1)**, then plan. **Expected:** the chosen model is used in the request (`deepseekModel` in UserDefaults). **[all]**
- [ ] **Date picker range in chat** — Inspect the chat header date picker. **Expected:** range is today … +10 years (no past dates in this picker). **[all]**

---

## 7. Settings

(`SettingsView`)

- [ ] **Open Settings** — Click **Settings** in the header. **Expected:** the Settings sheet opens. **[all]**
- [ ] **Provider picker** — Switch the AI provider. **Expected:** selection persists (`aiProvider`); the API-key label and the "has key" state update for the newly-selected provider; the in-progress key field clears on switch. **[all]**
- [ ] **Per-provider API key save** — With a provider selected, paste a key and click **Save**. **Expected:** button reads "Saved!" ~1.5 s; the field clears; placeholder switches to "•••••••• (stored)"; the key is stored in the Keychain under that provider's account (`apiKey-claude` / `apiKey-deepseek`). **[all]** (Keychain on macOS/iOS; EncryptedSharedPreferences on **[Android]**).
- [ ] **One key per provider** — Save a Claude key, switch to DeepSeek (no key), switch back to Claude. **Expected:** Claude still shows "stored"; DeepSeek shows "Paste your API key" — keys are independent per provider. **[all]**
- [ ] **Clear key** — With a stored key, click **Clear**. **Expected:** key deleted from Keychain; field placeholder reverts to "Paste your API key"; the Clear button disappears. **[all]**
- [ ] **Save disabled when empty** — Empty key field. **Expected:** **Save** is disabled. **[all]**
- [ ] **DeepSeek model picker visibility** — **Expected:** the model picker appears only when DeepSeek is the selected provider. **[all]**
- [ ] **DND: in-app silence toggle** — Toggle "Silence the app's own sounds while focusing". **Expected:** persists (`dndInAppEnabled`, default ON). When ON and focusing, in-session sounds are suppressed. **[all]**
- [ ] **DND: auto-on toggle** — Toggle "Turn on DND automatically when a block starts". **Expected:** persists (`dndAutoOnSession`, default ON); gates the system-Focus shortcut firing. **[all]**
- [ ] **System Focus shortcut name** — Enter a Shortcuts shortcut name. **Expected:** persists (`dndShortcutName`); explanatory text states macOS can't toggle Focus directly and the shortcut receives "on"/"off". **[macOS]** (and **[iOS]** via Shortcuts). **[Android]** does this via the notification-policy permission instead — not a Shortcut.
- [ ] **Get-a-key link** — Click **Get a key**. **Expected:** opens the selected provider's key page (Anthropic console / DeepSeek platform). **[all]**
- [ ] **Focus-ring suppression** — Tab through / click buttons across the app (Start, Settings, History, Save, etc.). **Expected:** buttons marked `.focusable(false)` do not draw a macOS focus ring/highlight. **[macOS]** primarily.

---

## 8. DND behavior

(`DNDManager`, wired into `TimerViewModel`)

- [ ] **App goes silent during a block** — Enable in-app DND; start a block. **Expected:** `isFocusing` is true while the block runs; any in-session app sound is suppressed (`shouldSuppressAppSounds`). On completion focus ends first, so the end-of-block chime still plays. **[all]**
- [ ] **Focus ends on pause/reset/complete** — Start a block, then pause (or reset, or let it complete). **Expected:** `endFocus()` runs; `isFocusing` returns false. **[all]**
- [ ] **Shortcuts URL fires on start (if configured + auto-on)** — Set a valid shortcut name, auto-on ON, start a block. **Expected:** the `shortcuts://run-shortcut?name=…&input=text&text=on` URL is opened (Shortcuts app runs the shortcut). On block end, the same with `text=off`. **[macOS]**, **[iOS]**.
- [ ] **No shortcut when name empty** — Empty shortcut name, start a block. **Expected:** no URL is opened; in-app focus state still toggles. **[all]**
- [ ] **No system Focus toggle on macOS/iOS** — Confirm the app never silently flips system Focus/DND itself. **Expected:** only the user-built Shortcut can change system Focus. **[macOS]/[iOS]**.
- [ ] **Real system DND on Android (planned)** — Grant `ACCESS_NOTIFICATION_POLICY`, start a block. **Expected:** the app sets `NotificationManager.setInterruptionFilter` to enable real system DND, and restores it on block end. **[Android]** only — N/A until built.

---

## 9. Session History

(`SessionHistoryView`, opened from the header **History** button)

- [ ] **Open from header** — Click **History** in the main header. **Expected:** a 700×640 History sheet opens with a **Done** button. **[all]** (sheet); on **[iOS]/[Android]** it's a pushed/full-screen view.
- [ ] **Date picker** — Change the date. **Expected:** the day's sessions list and the day timeline update to that date. **[all]**
- [ ] **Per-day sessions list** — On a day with sessions. **Expected:** a day timeline (15-min blocks positioned by time) plus a scrollable list of session rows (date, time, category color stripes, description). **[all]**
- [ ] **Empty day** — Pick a date with no sessions. **Expected:** "No sessions on this date"; no day timeline. **[all]**
- [ ] **Export (macOS)** — Click **Export**. **Expected:** writes `FocusSessions_Export_<ts>.csv` to the Desktop and shows "Export Successful" alert. **[macOS]** only.
- [ ] **Export elsewhere** — On iOS/Android. **Expected:** export here is **not** implemented for those platforms yet (Desktop write is macOS-only; a share-sheet path is planned). Mark N/A. **[iOS]/[Android]**.

---

## 10. Import / Export

(`ImportExportView`, opened from the export icon in Analytics)

- [ ] **Open Import/Export** — Click the export icon (top-right of the Analytics heatmap/export row). **Expected:** the Import/Export sheet opens. **[all]**
- [ ] **CSV export** — Click **Export to CSV** → choose a location in the save panel. **Expected:** a CSV is written containing Summary Statistics, Category Breakdown, Daily Breakdown, and All Sessions Detail sections; minutes use each session's **real duration** and proportional split; success alert shown. **[macOS]** only (NSSavePanel). On **[iOS]/[Android]** the button shows "Export is available on the Mac app" (stubbed; share-sheet later).
- [ ] **CSV escaping** — Export sessions whose descriptions contain commas, quotes, or newlines. **Expected:** every field is wrapped in double quotes and interior quotes are doubled (RFC 4180 via `CSV.escape`); the file opens cleanly in Excel with correct columns. **[macOS]**.
- [ ] **Resolved category names in export** — Export after renaming a task. **Expected:** category columns use the **stored** display name (from `CategoryData.categoryName`), so UUID-keyed/renamed tasks export with readable names, not raw ids. **[macOS]**.
- [ ] **Import shows confirmation guard** — Click **Import from CSV**, pick a valid export. **Expected:** a destructive "Warning: Import will overwrite data" alert before anything changes. **[macOS]** (NSOpenPanel). iOS/Android stubbed → "Import is available on the Mac app".
- [ ] **Import wrong/empty file does NOT wipe data (critical)** — Import a non-export CSV or an empty file (and confirm the overwrite prompt). **Expected:** parsing yields 0 sessions, so existing data is **left untouched**; alert: "No sessions found… Your existing data was left unchanged." History remains intact. **[macOS]**.
- [ ] **Import valid file replaces data** — Import a real export and confirm. **Expected:** sessions parsed from the "ALL SESSIONS DETAIL" section replace the store via `replaceAllSessions` (which clears the load-failed guard); success count alert; de-dup within the imported batch by timestamp+description. **[macOS]**.
- [ ] **Round-trip** — Export current data, clear/replace, re-import that file. **Expected:** sessions reappear with matching times, descriptions, and category attributions (note: imported counts are stored as percentages with totalCount 100). **[macOS]**.

---

## 11. Folder / Project / Task editor

(`WorkFolderEditorView`)

- [ ] **Open editor** — From the completion overlay or Quick Add **Edit** button. **Expected:** "Edit Work Folders" sheet (600×700). **[all]**
- [ ] **Add folder** — Click **Add New Work Folder**. **Expected:** a "New Folder" with a random color and one default project appears; persists. **[all]**
- [ ] **Rename folder** — Tap a folder name, edit text, commit (Enter). **Expected:** the name updates and saves. **[all]**
- [ ] **Recolor folder** — Use the folder's color picker. **Expected:** color updates and saves; name is preserved. **[all]**
- [ ] **Delete folder** — Click the folder trash icon. **Expected:** the folder is removed and saved. **[all]**
- [ ] **Add project** — Click **Add Project** under a folder. **Expected:** "New Project" added with a random color; becomes default if it's the folder's first project. **[all]**
- [ ] **Rename project** — Tap a project name, edit, commit. **Expected:** name updates and saves. **[all]**
- [ ] **Recolor project** — Use the project color picker. **Expected:** color updates; name and default flag preserved. **[all]**
- [ ] **Default project toggle** — Click the star on a project. **Expected:** that project becomes the folder's default; any other default in the same folder is unset (only one default per folder). **[all]**
- [ ] **Delete project** — Click the project minus icon. **Expected:** project removed and saved. **[all]**
- [ ] **Add task** — Click **Add Task** under a project. **Expected:** "New Task" added with a darkened shade of the project color. **[all]**
- [ ] **Editing a task leaves project & folder names intact (regression)** — Tap a task name, rename it, commit. **Expected:** ONLY the task name changes; the parent project name and folder name are **unchanged** (this previously blanked them out). Verify the project header still reads its real name afterward. **[all]**
- [ ] **Recolor task** — Use a task's color picker. **Expected:** task color updates; the task name is preserved (color update re-passes the existing name). **[all]**
- [ ] **Delete task** — Click a task minus icon. **Expected:** task removed and saved; bounds-checked (no crash on rapid edits). **[all]**
- [ ] **Default tasks: add** — Click **Add Default Task**. **Expected:** a "New Task" appears in the Default Tasks section ("Always included in every folder"); persists. **[all]**
- [ ] **Default tasks: rename/recolor** — Edit a default task name and color. **Expected:** updates and saves (`defaultTasks`). **[all]**
- [ ] **Default tasks: delete** — Remove a default task. **Expected:** removed and saved. **[all]**
- [ ] **Default tasks appear in Quick Add** — In the drag-to-add Quick Add sheet, after picking folder+project. **Expected:** the project's tasks **and** the default tasks are both offered as category buttons. **[all]**

---

## 12. Data integrity / edge cases

- [ ] **Empty analytics state** — Fresh install / cleared data, Release build (no debug seed). **Expected:** stat cards show 0 / 0m / "-"; "No work flow data yet"; empty timelines without crashing. **[all]**
- [ ] **Default folders seeded on first run** — Fresh install. **Expected:** four default folders (Audit - Cantina, Planning, App, Other) with their projects appear; a "Procrastinating" default task exists. **[all]**
- [ ] **Session with totalCount 0 (no divide-by-zero)** — Have a session whose totalCount is 0 (e.g. legacy/old data). **Expected:** analytics skip it (no NaN/inf percentages), breakdown stays correct, timeline/popover show 0% rather than crashing. **[all]**
- [ ] **Corrupt session data load guard** — Put intentionally malformed JSON in the `focusSessions` UserDefaults key and launch. **Expected:** `loadFailed` is set; the app does **not** overwrite the stored blob; subsequent saves are skipped (a console warning is logged), so the corrupt-but-recoverable data is preserved rather than wiped. Same guard for `workFoldersData` and `dayPlansData`. **[all]**
- [ ] **Load guard cleared by intentional replace** — After a load-failed state, perform a validated CSV import (`replaceAllSessions`) or save a new plan (`setPlan`). **Expected:** the guard clears and saving resumes. **[all]**
- [ ] **Backward-compat decode of old sessions** — Load data missing newer fields (no `duration`, no `categoryName`, only `date` and not `timestamp`, etc.). **Expected:** decode succeeds with sane defaults (duration→15, categoryName→nil, timestamp falls back to date or now, color→`#3b82f6`); no whole-array decode failure. **[all]**
- [ ] **Backward-compat decode of old plans** — Load a plan with missing block fields / unknown status string. **Expected:** defaults applied (duration→15, status→planned, empty strings) without failing the plan decode. **[all]**
- [ ] **Unknown category key resolves gracefully** — A session referencing a deleted task UUID. **Expected:** display name falls back to the stored `categoryName`, then a live lookup, then the raw key; color falls back to a default; no crash. **[all]**
- [ ] **Plan pruning** — Have a plan older than 90 days in storage and launch. **Expected:** it is pruned on load; recent past, today, and future plans are kept. **[all]**
- [ ] **Chat store skips greeting-only conversations** — Open the chat for a day, send nothing, close. **Expected:** no chat is persisted for that day (only the canned greeting). **[all]**
- [ ] **Dark mode only** — Switch the OS to Light mode. **Expected:** the app stays dark (`preferredColorScheme(.dark)`, black background) — it does not adopt light appearance. **[macOS]/[iOS]**.
