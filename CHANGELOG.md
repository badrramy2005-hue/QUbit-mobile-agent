# Changelog

All notable changes to Qubit-agent are documented in this file.

The project follows [Semantic Versioning](https://semver.org/) for release
tags (`vMAJOR.MINOR.PATCH`). The `+N` suffix in `pubspec.yaml` is the Android
`versionCode` and must be incremented for every published release.

## [2.0.0] - 2027-01-01

### Added

- General Agent Chat (Mode A): intent router, web search, link & media
  extraction (URLs, YouTube, Google Drive, images, audio STT, documents),
  file generation, and inline Tool Activity Pill with Open File.
- Notebooks (Mode B): strict per-notebook isolation, grounding pill
  (`Sources Only` / `Hybrid (Sources + Web)` / `Free Chat`), clickable
  citations that open the exact source chunk + locator.
- Studio: notes, summary, study guide, concept outline, flashcards, quizzes,
  audio overviews, whiteboard timelines, and visual diagrams (image, Mermaid,
  sanitized SVG) with grounded node details.
- v2 export matrix to `QubitAgent/<NotebookSlug>/<ArtifactType>/<TitleSlug>_<YYYYMMDD>.<ext>`
  via Android SAF, with self-contained offline HTML exports, DOCX/APKG/PDF/
  subtitles/PNG/SVG generators, and quiz answer-key PDF.
- MCP client (HTTP and HTTP+SSE) with `tools/list`, per-tool toggles, schema
  validation, confirmation for write/destructive actions, and unreachable
  server recovery.
- BYOK audio TTS MP3 export for audio overviews.
- Glass v2 UI shell: floating controls, drawer with modes and recent chats,
  Exported Files, adaptive layout, Hero transitions, staggered lists, haptics,
  and full English/Arabic RTL/LTR support.
- Secure storage for API keys and MCP tokens; backups and SQLite never contain
  secrets.
- Automated test suite (142 tests) covering exports, SAF bridge, MCP, audio
  export, visual grounding, database migration, ARB parity, and widget flows.
- New application icon across Android, iOS, macOS, and web.

### Fixed

- UTF-8 encoding for all text-based exports (Arabic and emoji preserved).
- SAF write path trailing-separator normalization on file URIs.

## [1.0.0] - 2026-12-31

- Initial Flutter implementation: local SQLite database, notebook sources,
  grounded chat, BYOK profiles, basic Studio artifacts, and initial UI.
