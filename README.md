# Qubit-agent

A Flutter (Dart 3) mobile AI study and assistant app with Bring-Your-Own-Key (BYOK) models, offline-first local storage, notebook-grounded chat, a full study Studio, and external file export.

Built to the v2 engineering specification in [`qubit_agent_v2_engineering_specification.md`](qubit_agent_v2_engineering_specification.md).

## Download

Ready-to-install APK builds are published on the
[GitHub Releases page](https://github.com/badrramy2005-hue/QUbit-mobile-agent/releases/latest).
Download the latest `Qubit-agent-vX.Y.Z.apk` asset and install it on an Android
device (enable installation from unknown sources). The APK is currently signed
with a local QA key, so it is suitable for sideloading/testing rather than
store publishing.

### Versioning

- Release tags use semantic versioning: `vMAJOR.MINOR.PATCH`.
- `pubspec.yaml` uses `version: MAJOR.MINOR.PATCH+BUILD`, where the build
  number is the Android `versionCode` and must increase for every release.
- Each release includes the APK asset and release notes in [`CHANGELOG.md`](CHANGELOG.md).
- To prepare a new release: bump `version` in `pubspec.yaml`, update
  `CHANGELOG.md`, run the verification commands below, build the APK, commit,
  tag `vX.Y.Z`, push the tag, and publish the APK on GitHub Releases.

## Features

- **General Agent Chat (Mode A)**
  - Default launch screen with an intent router (`casual_meta` / `tool_action` / `grounded_query`).
  - Web search, link & media extraction (URLs, YouTube, Google Drive, images, audio STT, documents), and file generation.
  - Inline Tool Activity Pill with actions such as **Open File**.
- **Notebooks (Mode B)**
  - Strict per-notebook data isolation (`notebookId`).
  - Grounding pill: `Sources Only` | `Hybrid (Sources + Web)` | `Free Chat`.
  - Clickable citation chips that open the exact stored source chunk with its locator (page/time).
  - Source ingestion: pasted text, URLs, PDF, DOCX, TXT/MD, HTML, JSON, CSV, images (vision OCR), and audio (STT).
  - Full-text search powered by SQLite FTS5 with Arabic text normalization.
- **Studio**
  - Notes, summary, study guide, concept outline, flashcards, quizzes (MCQ + true/false), audio overviews (monologue/dialogue), whiteboard timelines, and visual diagrams (image, Mermaid, or sanitized SVG).
  - Grounded visual node details (definition, examples, source citation).
- **Export Matrix (Android SAF)**
  - All exports are written to `QubitAgent/<NotebookSlug>/<ArtifactType>/<TitleSlug>_<YYYYMMDD>.<ext>`.
  - Self-contained `.html` exports with inline CSS/JS/SVG (no CDN or remote assets), dark/light themes, RTL/LTR support, and offline interactivity.
  - Formats: `.md`, `.txt`, `.pdf`, `.html`, `.docx`, `.json`, `.opml`, `.csv`, `.apkg`, `.mp3`, `.srt`, `.vtt`, `.png`, `.svg`, `.mmd`.
  - Quiz PDF exports the questions PDF plus a separate `_answer_key.pdf`.
  - Export history is tracked in **Exported Files** with open/share/delete actions.
- **BYOK Providers**
  - OpenAI-compatible profiles with configurable base URL, models, and capabilities (text, streaming, vision, image generation, audio TTS/STT).
  - API key validation, model fetching, optional fallback routing, and capability gating.
  - API keys and MCP tokens are stored **only** in `flutter_secure_storage`; they are never logged, stored in SQLite, or included in backups/exports.
- **MCP Client**
  - HTTP and legacy HTTP+SSE transports with JSON-RPC 2.0.
  - `tools/list` discovery, per-tool enable/disable toggles, local JSON-schema validation, conservative confirmation for write/destructive actions, and recovery when a server becomes reachable again.
- **Localization & UI**
  - English and Arabic via `flutter_localizations` + `intl` (`gen-l10n`), per-message BiDi isolation.
  - Glass visual system: pure black/white palettes, translucent cards, floating circular/pill controls, zero rectangular AppBar/NavigationBar.
  - Adaptive layout for phone/tablet/desktop widths, Hero transitions, staggered list entrances, light haptic feedback, and 100% Flutter/Dart implementation (no Python, no `AccessibilityService`, no floating overlays, no unbounded loops).

## Tech Stack

- Flutter 3.47.9 / Dart 3.13.7
- Riverpod 3, GoRouter, Drift (SQLite), Dio, flutter_secure_storage
- `pdf` / `printing` for PDF generation (with bundled Tahoma fonts for Arabic RTL)
- `archive`, `sqlite3`, `crypto`, `xml` for DOCX/APKG/SVG generation
- `file_picker`, `just_audio`, `flutter_tts`, `flutter_svg`

## Getting Started

Requirements: Flutter SDK (stable channel) with Android toolchain. iOS builds require macOS/Xcode.

```powershell
flutter pub get
flutter gen-l10n
flutter run
```

Build the release APK:

```powershell
flutter build apk --release
```

> The APK in QA builds is locally signed for sideloading; configure your own release keystore before store publishing.

## Verification

Automated host checks:

```powershell
flutter analyze --no-pub
flutter test --no-pub --timeout 120s
flutter build apk --release --no-pub
```

- `flutter analyze`: No issues found
- `flutter test`: 142 tests passing
- Release APK builds successfully (`build/app/outputs/flutter-apk/app-release.apk`)

Manual/device QA gates (SAF picker and file-manager visibility, offline HTML in a real browser/WebView, real TTS/MP3 playback, RTL/LTR on device, live MCP server) are documented in [`QA_TEST_PLAN.md`](QA_TEST_PLAN.md).

## Project Structure

```text
lib/
  app/            App bootstrap, router, DI providers
  core/           Database, export, MCP client/services, network, security, isolates
  features/       assistant, audio_overview, byok, chat, exports_vault, notebooks,
                  settings, sources, studio, visuals, whiteboard
  l10n/           ARB files and generated localizations
  shared/         Theme, localization helpers, glass widgets, adaptive scaffold
assets/
  fonts/          Bundled PDF fonts (Tahoma regular/bold)
  app icon/       Source application icon
test/             Unit and widget tests
```

## Notes & Known Limits

- Android manifest requests only `INTERNET`; file import/export uses the system picker and Storage Access Framework (no storage permissions).
- Audio overview export provides `.mp3` (via a BYOK TTS-capable profile), `.srt`, `.vtt`, and self-contained `.html`; `.m4a` is not produced because there is no AAC encoder in the app.
- Without a TTS-capable BYOK profile, MP3 export shows a localized guidance error and audio HTML falls back to in-page speech synthesis/transcript.
- The app is designed to work with user-supplied API keys; no keys, tokens, or secrets are bundled in the repository.
