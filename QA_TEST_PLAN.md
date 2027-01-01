# Qubit-agent — QA Test Plan (Manual / Device)

> Automated gates (run on host):
> - `flutter analyze --no-pub` → **No issues found**
> - `flutter test --timeout 120s` → **123 tests passed**
> - `flutter build apk --release --no-pub` → **Built** `build/app/outputs/flutter-apk/app-release.apk` (~75.7 MB)
>
> Build notes:
> - Application ID / namespace: `com.qubitagent.app` (iOS bundle id aligned).
> - The APK is currently signed with the Flutter debug keystore — fine for QA/sideloading, **not** for store publishing.
> - Because the app id changed from the earlier scaffold, uninstall any previous `com.qubitagent.qubit_agent` build before installing.

## 0) Install & smoke
- [ ] Install `build/app/outputs/flutter-apk/app-release.apk` on an Android device/emulator (allow install from unknown sources).
- [ ] App label under launcher icon is **Qubit-agent**, no crash on first launch, Arabic/English localized empty state appears.
- [ ] Rotate device / open on a tablet or resizable emulator; no overflow or clipped controls.

## 1) Localization, Theme & RTL/LTR
- [ ] Settings → Language: switch System / English / Arabic. Every screen flips direction: LTR for English, RTL for Arabic.
- [ ] Settings row chevron points right in LTR and left in RTL.
- [ ] Theme: System / Light / Dark; all cards, dialogs, bottom sheets and diagram/whiteboard palettes remain readable.
- [ ] Restart app: locale + theme persist.
- [ ] Arabic strings contain no `???`/tofu; Arabic input in notebook/source/chat/studio works and is aligned correctly.
- [ ] Mixed Arabic/English text keeps Latin words readable (BiDi).

## 2) BYOK Profiles & Security
- [ ] Settings → BYOK: add a profile (OpenAI-compatible base URL, API key, models, capabilities). Save and verify it appears as active.
- [ ] **Validate Key** reports valid/invalid with localized messages; **Fetch Models** lists models and selects into text model field (needs network).
- [ ] Invalid base URL / missing base URL / 401 / 429 / network-off all show localized errors, not raw exceptions.
- [ ] Restart app: profile remains, key remains usable (stored in secure storage), key is shown only as “stored” hint (never displayed in clear).
- [ ] Clear stored key works.
- [ ] Fallback routing toggle persists after restart; with it off only active profile is used, with it on other enabled profiles are tried after failure.
- [ ] Export backup JSON and search the file: it must **never** contain an API key/secret.
- [ ] (Optional) `adb logcat` during a request: no API key or Authorization header printed.

## 3) Sources Ingestion
- [ ] Paste text → indexed and warning/error states localized.
- [ ] Add URL (valid/invalid) → invalid URL shows localized error.
- [ ] Add files: PDF (normal + 50+ page PDF), DOCX, TXT/MD, HTML, JSON, CSV.
- [ ] Unsupported extension / >50 MB / encrypted PDF / invalid DOCX show the correct localized error state.
- [ ] Image source with a vision-capable profile (OCR) works; without vision shows localized capability error.
- [ ] Audio source with an STT-capable profile / model works; without shows localized STT error.
- [ ] File picker cancel does nothing; picker failure does not crash.
- [ ] Delete source updates list and subsequent search/chat no longer cites it.
- [ ] **Performance gate:** importing a 50+ page PDF must not freeze the UI (scroll/rotate while importing); document device model + approximate time.

## 4) Chat, Streaming & Citations
- [ ] Ask a grounded question → answer streams token by token; UI stays responsive.
- [ ] Send button becomes Stop during streaming; Stop cancels cleanly and partial answer/error state is coherent.
- [ ] Citation chips `[1]` appear, tapping opens Citation Inspector with source title, locator (e.g. page), quote, and jump/close behavior.
- [ ] Follow-up question keeps conversation history and citations.
- [ ] No sources case shows the localized “no sources” error.
- [ ] Error card (simulate bad key / network off / rate limit): message localized; Retry, Continue (when partial), Switch Model work.
- [ ] Rapidly switch between two notebooks while chat is open/streaming: no state bleed between notebooks.
- [ ] Arabic question over Arabic source retrieves and cites the correct chunk.

## 5) Studio Artifacts & Backup/Restore
- [ ] Generate: Summary, Study Guide, Outline, Notes, Flashcards, MCQ quiz, True/False quiz. Each renders and survives leaving/reopening the notebook.
- [ ] Pin a note → visible in Pinned Notes sheet; delete artifact works.
- [ ] Export artifact to Markdown and PDF (native picker / share sheet); PDF with Arabic content renders and is RTL where applicable.
- [ ] Retry action appears in the SnackBar when generation fails (network off), and re-runs the action.
- [ ] Export backup JSON from home menu; restore it on a second device/empty install.
- [ ] **Restore replaces data:** on a device with existing notebooks, restoring a backup removes the old notebooks and replaces them with backup contents; chat/search (FTS) works on restored sources.
- [ ] Importing invalid JSON / unsupported version / malformed table shows backup failed message without corrupting current data.

## 6) Visual & Diagram Generation (Phase 4)
- [ ] Profile with `imageGen` capability + image model configured: Studio → Visual generates an image artifact (BYOK `/images/generations`, b64 or URL).
- [ ] Text-only profile (no image model): Visual automatically falls back to a **Mermaid diagram**, rendered by the in-app painter; label wrapping/shapes/arrows readable.
- [ ] If model returns raw `<svg>` instead of Mermaid (or Mermaid parse fails), app sanitizes and renders the SVG via `flutter_svg`.
- [ ] Dangerous SVG input (`<script>`, `onload`, `javascript:`, external `href`/`url()`, `foreignObject`, animations) is stripped/rejected; malformed SVG shows friendly “load failed” state instead of crashing.
- [ ] Viewers support pinch-zoom/pan; dark/light palette switches cleanly.
- [ ] Exports: Image → PNG + PDF; Mermaid → PNG + PDF + SVG; SVG → SVG. Saved/shared files open correctly in gallery/PDF viewer.
- [ ] Large diagram / many sibling nodes renders without overlapping boxes (canvas expands; no clipped nodes).
- [ ] Export failure (cancel picker / permission error) shows localized failure message, no crash.
- [ ] **Device gate:** visual generation and viewer + exports verified on real device, including RTL Arabic labels.

## 7) Audio Overview (Phase 3)
- [ ] Generate monologue and dialogue scripts; title/segments/speakers render.
- [ ] Playback: play/pause, previous/next segment, segment slider, speed menu (0.75×–2×), speed changes persist during session.
- [ ] Local device TTS path (no audioTts model): speaks segments in order, stops on pause/dispose; Arabic locale uses `ar-SA`.
- [ ] BYOK TTS path (`audioTts` + audio model): calls `/audio/speech`; if request/playback fails, falls back to local TTS with the “fell back to local” notice.
- [ ] Error state (no TTS engine/audio failure) shows localized playback failure.
- [ ] **Device gate:** actual audio output, position slider (BYOK), lock-screen/background behavior, Arabic pronunciation.

## 8) Whiteboard (Phase 3)
- [ ] Generate whiteboard timeline; play/pause advances steps; step slider/back/forward work.
- [ ] Audio sync toggle narrates current step; TTS unavailable falls back to timers.
- [ ] Export PNG and PDF; Arabic title PDF uses RTL/embedded font when online, graceful fallback offline.
- [ ] Bottom sheet scrolls on small/landscape heights with no overflow errors.

## 9) Adaptive Layout
- [ ] Width < 600dp (phone portrait): bottom navigation with Chat / Sources / Studio (+ inspector access).
- [ ] Width 600–899dp (tablet portrait / split screen): two-pane layout usable.
- [ ] Width ≥ 900dp (tablet landscape / desktop window / resizable emulator): three-pane layout (Sources | Chat | Studio or plan-specified panes) with independent scrolling.
- [ ] In RTL, panes and navigation mirror correctly; in LTR they stay LTR.
- [ ] Inspector (citations) opens from chat pane and is reachable/closeable in all layouts.
- [ ] Keyboard open on phone: composer remains visible, no overflow.

## 10) Error, Offline & Rate-limit Handling
- [ ] Airplane mode: source URL/file network paths, chat, studio, visuals, audio BYOK all fail gracefully with localized errors and retry affordances.
- [ ] 401 → invalid API key message; 429 → rate-limited message + cooldown honored; retry-after respected.
- [ ] No profile configured → localized “no BYOK profile” error and guidance.
- [ ] No raw exceptions/stack traces/debug text visible anywhere in UI.

## 11) Performance & Release Profiling (Device Gate)
- [ ] Cold start time on target device measured (`adb shell am start -W ...` or Flutter profile/devtools).
- [ ] 50+ page PDF import: frame drops/jank observed with `flutter run --profile` or DevTools; no ANR; memory stays reasonable.
- [ ] Long chat stream (many tokens) + long source list scroll smoothly.
- [ ] 20–30 min mixed session: no memory growth/OOM, no leaked TTS/audio playback after closing viewers.
- [ ] Release APK (~75.7 MB) installs and runs without debug-only assumptions; verify network calls succeed on release build (INTERNET permission fixed).

## 12) Known limits of host QA (must be done by you on device)
- Real secure-storage/keystore behavior and key-leak audit on device (`adb`/backup extraction).
- Native file picker / share sheet flows for import/export.
- Actual audio/TTS output, microphone/STT flow, and background audio behavior.
- Device visual RTL/LTR audit and 3-pane layout on real tablet/desktop-sized window.
- Real-device profiling: large PDF import, APK startup/memory, network connectivity.
- Store release signing (currently debug keystore) and iOS build/signing (Windows host cannot build iOS).
