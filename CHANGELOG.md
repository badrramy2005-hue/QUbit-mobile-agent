# Changelog

All notable changes to Qubit-agent are documented in this file.

The project follows [Semantic Versioning](https://semver.org/) for release
tags (`vMAJOR.MINOR.PATCH`). The `+N` suffix in `pubspec.yaml` is the Android
`versionCode` and must be incremented for every published release.

## [2.1.0] - 2027-01-02

### Fixed

- Tool-calling pipeline: parses standalone and OpenAI-style `tool_calls` JSON,
  strips raw payloads from prose, executes real handlers, and renders
  collapsible Glass Tool Cards with running/completed status, duration,
  result summary, open/export actions and a Settings-gated raw JSON inspector.
- Markdown rendering: clean bold/italic/headings/lists, table rendering,
  fenced code blocks with language label + wrap toggle + localized copy
  button, citation chips, streaming cursor and per-block BiDi directionality
  (no raw `**` or broken code fences in chat bubbles).
- Header/disposer typography and layout: unified `Study Studio` naming,
  responsive drawer width with ellipsis, vertical safe-area clearance under
  the floating capsule top bar and non-clipping segmented mode pills.
- Grounding routing consistency between Sources Only / Hybrid / Free Chat and
  greeting/meta replies, plus RTL/LTR isolation for mixed Arabic/English.
- Study Studio menu is a viewport-bounded frosted sheet with backdrop blur.

### Added

- Hard external-export guarantee: every Studio action automatically writes a
  real, post-write-verified, non-empty file outside app data
  (`Documents/QubitAgent/<NotebookSlug>/...` on Android via MediaStore/SAF and
  desktop Documents), indexes it in `exported_files`, and offers retry recovery.
- 36 glassmorphic agentic UI/UX upgrades: capsule top bar, expandable glass
  composer, thinking/plan strip, citation preview sheet with highlighted quote,
  message action bar (copy/regenerate/branch/export/speak), tailored starter
  chips, drawer search + pinned chats + swipe-delete undo, notebook health
  badges, source indexing progress, Studio artifact filters/grouping/inline
  flashcard & quiz runners, Exported Files Hub with verify/missing badges +
  repair scan + in-app preview, BYOK status pill with latency test, MCP server
  cards with tool counts + connection ping, grounding/context meter, notebook
  swipe-archive with undo, scroll-to-bottom unread FAB, localized code block
  controls, contrast presets (Obsidian/Charcoal/White), export-path picker,
  batch source re-index/remove, audio speed/scrub controls, diagram/timeline
  zoom sheets, keyboard shortcuts (Ctrl+K / Ctrl+N / Ctrl+/), export
  diagnostics, and zero-mock empty guards.
- Tests for tool-call parsing, Markdown/RTL rendering, and a full external
  export matrix covering every Studio artifact action with file verification.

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
