# Qubit-agent — QA Test Plan (v2 Manual / Device)

> Automated gates (run on host):
> - `flutter analyze --no-pub` → **No issues found**
> - `flutter test --no-pub --timeout 120s` → **142 tests passed**
> - `flutter build apk --release --no-pub` → **Built** `build/app/outputs/flutter-apk/app-release.apk`
>
> Build notes:
> - Application ID / namespace: `com.qubitagent.app` (iOS bundle id aligned).
> - The APK is signed with a local keystore/debug signing for QA/sideloading — **not** for store publishing.
> - Manifest requests only `INTERNET`; file access uses the system picker / SAF.
>
> Host automated coverage maps to spec §8:
> - Export matrix formats + primary-first ordering, UTF-8 Arabic HTML, zero CDN/remote assets, interactive hooks, note text formats, quiz answer-key PDF, DOCX/APKG binary generators, whiteboard/visual JSON/SVG/MMD.
> - SAF bridge (mocked MethodChannel): pick directory, write `QubitAgent/<Notebook>/<ArtifactType>/<Title>_<YYYYMMDD>.<ext>`, open/share/delete, error mapping without leaking details, non-Android fallback.
> - MCP: token only in secure storage, never in SQLite/backup, `tools/list`, per-tool toggles, schema validation, confirmation classification, unreachable-server failure + recovery.
> - Visual node details grounding, audio MP3 segment concat + ID3/TAG stripping, v2 migration, ARB parity, widget smoke (general chat launch, notebooks empty state, notebook creation).

## 0) Install & smoke
- [ ] Install the release APK on an Android device/emulator (allow install from unknown sources).
- [ ] App label under launcher icon is **Qubit-agent**, no crash on first launch; default launch screen is **Agent Chat** (general chat), not Notebooks.
- [ ] Top-leading floating glass menu button opens the glass drawer; zero rectangular AppBar/NavigationBar.
- [ ] Rotate device / open on a tablet or resizable emulator; no overflow or clipped controls.

## 1) Localization, Theme, Visual System & RTL/LTR
- [ ] Settings → Language: switch System / English / Arabic. Every screen flips direction: LTR for English, RTL for Arabic.
- [ ] Theme: System / Light / Dark; all glass cards, dialogs, bottom sheets and diagram/whiteboard palettes remain readable.
- [ ] Restart app: locale + theme persist.
- [ ] Arabic strings contain no `???`/tofu; mixed Arabic/English text keeps Latin words readable (per-message BiDi isolation).
- [ ] Floating circular/pill glass controls sit inside SafeArea and survive narrow widths (320–360dp) with zero overflow in both directions.
- [ ] No heavy BackdropFilter appears inside scrolling lists; lists scroll smoothly.
- [ ] Notebooks, Studio lists animate in with a 200–240ms easeOutCubic stagger.
- [ ] Composer morphs smoothly when the multiline input grows (AnimatedSize/spring), no jump or overflow.
- [ ] Streaming chat answer reveals tokens without rebuilding the whole drawer; open/close drawer while streaming is smooth.
- [ ] Tapping an artifact card flies a Hero sheet into the viewer (whiteboard/visual/audio/text viewers).
- [ ] Floating actions, citation opens and quiz answer checks fire light haptic feedback (device feel check).

## 2) Navigation Shell (spec §3)
- [ ] Drawer header shows brand + `+ New Chat`; `+ New Chat` starts a fresh general chat and closes the drawer.
- [ ] Mode segments: Agent Chat / Notebooks / Exported Files navigate correctly and highlight the active mode.
- [ ] Recent Conversations load from local DB; empty state reads "No recent chats yet" (localized), opening one restores its messages.
- [ ] Rename and delete a recent conversation; deleted chat disappears and does not reappear after restart.
- [ ] Pinned rail: MCP Servers / BYOK & Models / Settings open their screens and return cleanly.
- [ ] Drawer state/rebuilds stay isolated from streaming token updates.

## 3) BYOK Profiles, Models & Security (spec §4.1/§8)
- [ ] Settings → BYOK: add a profile (OpenAI-compatible base URL, API key, models, capabilities). Save and verify it appears active.
- [ ] **Validate Key** reports valid/invalid with localized messages; **Fetch Models** lists models and selects into text model field (needs network).
- [ ] Invalid base URL / missing base URL / 401 / 429 / network-off all show localized errors, not raw exceptions.
- [ ] Restart app: profile remains, key remains usable (stored in secure storage), key is shown only as “stored” hint (never displayed in clear).
- [ ] Clear stored key works.
- [ ] Fallback routing toggle persists after restart; with it off only active profile is used, with it on other enabled profiles are tried after failure.
- [ ] Export backup JSON and search the file: it must **never** contain an API key, MCP token or secret; no key/token stored in SQLite tables.
- [ ] (Optional) `adb logcat` during chat, TTS and MCP requests: no API key, token or Authorization header printed.

## 4) Mode A — General Assistant (spec §4.1)
- [ ] Intent Router: casual/meta message (greeting, "what can you do") answers naturally without forcing tools/sources; a tool-style request (web search, fetch URL, generate file, call MCP tool) routes to the right action; a factual question uses answer path.
- [ ] Web Search: enabled search returns results with citations; provider failure shows localized error without crashing.
- [ ] Link & Media Extractor: paste a URL, direct media URL, YouTube link, Google Drive link, image file, audio file (STT) and document; each extracts or shows the correct localized failure/capability error.
- [ ] Audio STT: without an STT-capable BYOK profile shows localized capability error; with one uploads/transcribes correctly.
- [ ] File Generator: ask the assistant to generate a file → saved through SAF under `QubitAgent/` and recorded in Exported Files; inline Tool Activity Pill appears with action(s) such as **Open File**.
- [ ] Tapping **Open File** on the pill opens the generated file in an external viewer.
- [ ] Exported Files mode lists generated/exported files, open/share/delete actions work, empty state localized.

## 5) MCP Client (spec §4.1/§8)
- [ ] Settings → MCP Servers: add HTTP and SSE servers with endpoint + bearer token; token field shows only stored state, never in clear after save.
- [ ] Sync Tools calls `tools/list` and lists discovered tools with per-tool enable/disable toggles.
- [ ] Disabled tool is not sent to the model / cannot be called; enabled tool appears in tool activity when invoked.
- [ ] Read-only tools with `readOnlyHint` run without confirmation; write/destructive actions (e.g. `delete_*` or `destructiveHint`) show explicit confirmation before execution and cancel does nothing.
- [ ] Invalid tool arguments are rejected locally with a localized schema error (no server call with invalid args).
- [ ] Unreachable server / wrong endpoint / airplane mode shows localized "MCP server unreachable" style error; UI stays usable, no crash, no token in error text.
- [ ] Recovery: bring server back or fix URL, sync succeeds again and clears the error state.
- [ ] Server delete clears cached tools and removes stored token.

## 6) Notebooks, Sources & Grounding (Mode B, spec §4.2)
- [ ] Notebooks library lists cards (title, description, source count, updated date), search filters, edit/delete/archive work; empty state "No notebooks yet…" with visible create action.
- [ ] Create notebook from library dialog; appears immediately and survives restart.
- [ ] Open notebook workspace: sources pane, chat pane, studio pane usable at narrow/medium/wide widths; strict `notebookId` isolation (two notebooks never share chunks/chat/artifacts).
- [ ] Grounding pill switches `Sources Only` | `Hybrid (Sources + Web)` | `Free Chat`; mode persists per session and is shown in the UI.
- [ ] `Sources Only` refuses/qualifies when no indexed chunks exist; `Hybrid` can add web context; `Free Chat` answers without forcing citations.
- [ ] Citation chips `[1]` open the exact `source_chunks` excerpt + `locatorLabel` (page/timestamp); jump/close behavior works.
- [ ] Add sources: paste text, URL, PDF (normal + 50+ page), DOCX, TXT/MD, HTML, JSON, CSV, image (vision OCR), audio (STT). Unsupported/oversized/encrypted/invalid files show the correct localized error.
- [ ] Delete source updates list and subsequent search/chat no longer cites it.
- [ ] **Performance gate:** importing a 50+ page PDF does not freeze the UI; note device model + approximate time.

## 7) Studio Artifacts & v2 Export Matrix (spec §5)
Every export lands in `QubitAgent/<NotebookSlug>/<ArtifactType>/<TitleSlug>_<YYYYMMDD>.<ext>` and is recorded in Exported Files. Every `.html` must be completely self-contained (inline CSS/JS/SVG, **zero CDN/remote fonts/scripts**), support Dark/Light toggle and RTL/LTR, use the glass aesthetic, and open **offline** in a mobile browser/WebView.

- [ ] **New note**: primary `.md`; also `.txt`, `.pdf`. Markdown/TXT contain UTF-8 Arabic correctly.
- [ ] **Summary**: primary `.html` with collapsible sections, keyword search, term tooltips; also `.pdf`, `.md`, `.docx` (opens in Word/Docs with Arabic intact).
- [ ] **Study guide**: primary `.html` with glossary detail drawer showing explanation, examples, source ref; also `.pdf`, `.md`.
- [ ] **Concept outline**: primary `.html` with expandable tree and branch filter; also `.md`, `.json`, `.opml`.
- [ ] **Flashcards**: primary `.html` with 3D flip, keyboard/tap flip, Know/Review Again counters; also `.apkg` (imports into Anki with front/back preserved), `.csv`, `.json`.
- [ ] **Quiz**: primary `.html` with instant grading, rationale, score summary, retry missed; also `.pdf` (questions PDF + separate `_answer_key.pdf`) and `.json`.
- [ ] **Audio overview**: primary `.html` with embedded player (when BYOK TTS succeeds) and synced clickable auto-highlighted transcript; also `.mp3` (BYOK TTS with `audioTts` capability + audio model), `.srt`, `.vtt`. Without a TTS-capable profile, MP3 export shows the localized "Audio export needs a BYOK profile…" message and HTML falls back to in-page speech synthesis/transcript.
- [ ] **Whiteboard timeline**: primary `.html` with Prev/Play/Pause/Next, scrubber, zoom/pan; also `.pdf` (1 step per page), `.png`, `.json`. Export button present in whiteboard viewer and Studio pane.
- [ ] **Visual diagram**: primary `.html` with interactive SVG nodes opening a detail panel containing definition, relations, examples and citation (grounded, not placeholders when the model supplied them); also `.svg`, high-res `.png`, `.mmd`. Export button present in visual viewer and Studio pane.
- [ ] Each artifact's export sheet lists the primary format first.
- [ ] Retry action appears in the SnackBar when generation fails (network off), and re-runs the action.
- [ ] Export failure (directory not picked / cancelled picker / write error) shows localized error, no crash. First use of export prompts/guides to choose the `QubitAgent` folder in Settings or via picker.
- [ ] **Android file-manager gate:** exported files are visible under `QubitAgent/...` in the device file manager and open from there; share sheet opens files correctly.
- [ ] **Offline HTML gate:** copy exported `.html` files to the device, enable airplane mode, open in Chrome/WebView: AR and EN render, dark/light toggle works, and every interactive feature (flashcards flip, quiz grading, whiteboard playback, audio transcript, visual node panel, summary search) works with zero network requests.

## 8) Visual & Diagram Generation
- [ ] Profile with `imageGen` capability + image model configured: Studio → Visual generates an image artifact (BYOK `/images/generations`, b64 or URL).
- [ ] Text-only profile: Visual falls back to a **Mermaid diagram** rendered by the in-app painter; JSON plan with `nodes` details is parsed into grounded node details + source citations; plain Mermaid code still works.
- [ ] If model returns raw `<svg>` (or Mermaid parse fails), app sanitizes and renders the SVG via `flutter_svg`.
- [ ] Dangerous SVG input (`<script>`, `onload`, `javascript:`, external `href`/`url()`, `foreignObject`, animations) is stripped/rejected; malformed SVG shows friendly “load failed” state instead of crashing.
- [ ] Viewers support pinch-zoom/pan; dark/light palette switches cleanly.
- [ ] **Device gate:** visual generation, HTML node detail panel, SVG/PNG exports and Arabic RTL labels verified on real device.

## 9) Audio Overview
- [ ] Generate monologue and dialogue scripts; title/segments/speakers render.
- [ ] Playback: play/pause, previous/next segment, segment slider, speed menu (0.75×–2×), speed changes persist during session.
- [ ] Local device TTS path (no audioTts model): speaks segments in order, stops on pause/dispose; Arabic locale uses `ar-SA`.
- [ ] BYOK TTS path (`audioTts` + audio model): calls `/audio/speech`; if request/playback fails, falls back to local TTS with the “fell back to local” notice.
- [ ] Audio viewer export button opens the shared export sheet with html/mp3/srt/vtt.
- [ ] **Device gate:** actual audio output, MP3 export playback, position slider (BYOK), lock-screen/background behavior, Arabic pronunciation.

## 10) Whiteboard
- [ ] Generate whiteboard timeline; play/pause advances steps; step slider/back/forward work.
- [ ] Audio sync toggle narrates current step; TTS unavailable falls back to timers.
- [ ] Viewer export button opens the shared export sheet (html/pdf/png/json); PDF has one step per page; Arabic title PDF uses embedded RTL font.
- [ ] Bottom sheet/viewer scrolls on small/landscape heights with no overflow errors.

## 11) Adaptive Layout
- [ ] Width < 600dp (phone portrait): floating segmented pill switches Sources / Chat / Studio / tools; no bottom NavigationBar; inspector reachable/closeable.
- [ ] Width 600–899dp: two-pane layout usable.
- [ ] Width ≥ 900dp: three-pane workspace (Sources | Chat | Studio) with independent scrolling.
- [ ] In RTL, panes and controls mirror correctly; in LTR they stay LTR.
- [ ] Keyboard open on phone: composer remains visible, no overflow.

## 12) Backup/Restore & Exported Files
- [ ] Export backup JSON from Settings; restore it on a second device/empty install.
- [ ] **Restore replaces data:** restoring a backup removes old notebooks and replaces them with backup contents; chat/search (FTS) works on restored sources; v2 backup includes `studio_artifacts`, `mcp_servers`, `exported_files`.
- [ ] Importing invalid JSON / unsupported version / malformed table shows backup failed message without corrupting current data.
- [ ] Exported Files history survives restart; delete removes history row and attempts external file deletion.

## 13) Error, Offline & Rate-limit Handling
- [ ] Airplane mode: source URL/file network paths, chat, studio, visuals, audio BYOK, MCP all fail gracefully with localized errors and retry affordances.
- [ ] 401 → invalid API key message; 429 → rate-limited message + cooldown honored; retry-after respected.
- [ ] No profile configured → localized “no BYOK profile” error and guidance.
- [ ] No raw exceptions/stack traces/debug text visible anywhere in UI.

## 14) Performance & Release Profiling (Device Gate)
- [ ] Cold start time on target device measured (`adb shell am start -W ...` or Flutter profile/devtools).
- [ ] 50+ page PDF import: frame drops/jank observed with `flutter run --profile` or DevTools; no ANR; memory stays reasonable.
- [ ] Long chat stream (many tokens) + long source list scroll smoothly; streaming uses leaf RepaintBoundary without whole-drawer rebuilds.
- [ ] 20–30 min mixed session: no memory growth/OOM, no leaked TTS/audio playback after closing viewers, no idle Ticker loops.
- [ ] Release APK installs and runs without debug-only assumptions; verify network calls succeed on release build.
- [ ] Narrow-width overflow audit (320dp / large font scale) in EN + AR across all v2 screens.

## 15) Known limits of host QA (must be done by you on device)
- Real secure-storage/keystore behavior and key/token leak audit on device (`adb`/backup extraction).
- Real SAF directory picker/`startActivityForResult`, file-manager visibility under `QubitAgent/`, and external open/share sheets.
- Offline HTML interactivity in a real Android browser/WebView (AR + EN, dark/light).
- Actual audio/TTS output, MP3 synthesis against a real BYOK provider, microphone/STT flow, and background audio behavior.
- Real-device visual RTL/LTR audit, Hero transitions, haptics and 3-pane layout on tablet/desktop-sized window.
- Real-device profiling: large PDF import, APK startup/memory, network connectivity, MCP against a live server.
- Store release signing and iOS build/signing (Windows host cannot build iOS).
