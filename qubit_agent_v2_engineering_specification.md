# qubit_v2_plan.md — Qubit-agent V2 Engineering & Execution Specification

## 1. Non-Negotiable Constraints & Engineering Contract
- **Product Name / Package:** `Qubit-agent` / `qubit_agent`
- **Runtime:** 100% **Flutter / Dart 3** (no Python runtime, no Android `AccessibilityService`, no floating `Overlay`, no background automation loops, no unbounded `maxSteps` loops).
- **Zero Mock Data Policy:** No hardcoded sample notebooks, fake search results, placeholder chats, or simulated MCP tools in production code paths. Empty states must reflect real SQLite state and expose explicit user actions.
- **Dependency Freshness:** Every package added to `pubspec.yaml` must resolve to the latest stable version compatible with the installed stable Flutter/Dart SDK. Zero deprecated APIs (`PopScope` instead of `WillPopScope`, `withValues(alpha: ...)` instead of `withOpacity`, Material 3 `TextTheme` roles only, directional layout APIs exclusively).
- **Dual-Language First-Class Support:** English (`en`, LTR) and Arabic (`ar`, RTL) via `flutter_localizations`, `intl`, and `gen-l10n` (`app_en.arb`, `app_ar.arb`). Automatic per-message BiDi detection for mixed Arabic/English academic text, code blocks, and citation chips.
- **Security:** API keys (BYOK) and MCP auth tokens are stored exclusively in `flutter_secure_storage`. Never log, print, write to SQLite, or include secrets in exported backups/files.

---

## 2. Visual System & Frameless Floating UI (`References/`)
- **Reference Source:** Before writing UI widgets, inspect all screenshots placed in the project root directory **`References/`** and mirror their spatial hierarchy, spacing rhythm, and Gemini-inspired mobile navigation flow.
- **Color Palette (Strict):**
  - **Dark Mode:** Pure Black base (`#000000` / `#0A0A0C`), high-contrast white typography (`#FFFFFF` / `#E5E7EB`).
  - **Light Mode:** Crisp Pure White base (`#FFFFFF` / `#F8F9FA`), deep black typography (`#0A0A0C` / `#1F2937`).
- **Surface Material (Lightweight Glass Cards):**
  - Translucent container fill with subtle hairline border (`1px` low-alpha stroke) and minimal elevation.
  - Do **not** stack heavy `BackdropFilter` blurs inside scrolling lists; reserve blur only for persistent floating pills, the side drawer, and modal sheets where frame budget allows.
- **Frameless Floating Controls (Zero Rectangular Bars):**
  - Do **not** render solid rectangular top `AppBar` or bottom `NavigationBar` widgets.
  - Place all actions, mode switchers, and navigation controls as **floating circular or pill-shaped glass buttons** positioned within `SafeArea` insets directly over edge-to-edge scrolling content.
- **Lightweight Event-Driven Animations:**
  - Floating pill/composer morphing via `AnimatedSize` / spring curve on user interaction.
  - Staggered entrance (`200–240ms`, `Curves.easeOutCubic`) on Notebooks/Studio lists.
  - Streaming token reveal inside a `RepaintBoundary` leaf widget to prevent full-tree rebuilds.
  - `Hero` transitions from glass cards into full artifact sheets or Whiteboard canvas.
  - `HapticFeedback.lightImpact()` on floating actions, citation opens, and quiz answer checks.
  - Zero idle `Ticker` loops or decorative background animations.

---

## 3. Navigation Architecture & Floating Side Bar (Home Chat Shell)
### 3.1 Glass Navigation Drawer (Side Bar)
- **Trigger:** Floating circular glass button in the top-leading corner (`Menu` / `☰`) over the transparent canvas — zero rectangular top AppBar.
- **Presentation:** Rounded, translucent glassmorphic `Drawer` / overlay sheet matching the pure dark/light surface palette, fully respecting **RTL/LTR** (`start`/`end` directionality).
- **Content Hierarchy (Top to Bottom):**
  1. **Header:** Brand mark (`Qubit-agent`) + compact `+ New Chat` glass button.
  2. **Primary Modes / Sections:**
     - **Agent Chat** — Free general chat with tool calling, web search, file generation, and MCP.
     - **Notebooks (Study Hub)** — Opens the Student Workspace / Notebooks Library (`Sources`, `Grounded Chat`, `Study Studio`).
     - **Exported Files** — Quick access browser for the public external `QubitAgent/` folder history.
  3. **Recent Conversations:** Chronological list of previous general agent chats persisted in Drift/SQLite (rename/delete via long-press or trailing menu). Render a clean empty state (`No recent chats yet`) when DB is empty.
  4. **Pinned Bottom Utility Rail:**
     - **MCP Servers** — Configure/toggle connected MCP endpoints and tool permissions.
     - **BYOK & Models** — API keys vault (`flutter_secure_storage`), provider routing, and capability checks.
     - **Settings** — Language (`English` / `العربية`), Theme (`System` / `Pure Dark` / `Pure White`), external export directory URI, and JSON backup/restore (excluding secrets).
- **Performance Rule:** Drawer state and rebuilds must be strictly isolated from streaming chat token updates.

---

## 4. Dual-Mode Agent Architecture
### 4.1 Mode A — General Assistant (Default Launch Screen)
- Opens directly into a **free-flowing Gemini-style chat** (not locked inside a notebook).
- **Intent Router (Fixes Prior Strict Refusal Bug):**
  - Classifies each turn before retrieval/tool dispatch:
    1. `casual_meta`: Greetings, developer/app identity questions, and conversational turns -> respond naturally using the active BYOK model without requiring notebook sources.
    2. `tool_action`: Web search, URL/YouTube/Drive summarization, file generation/export, or MCP tool invocation.
    3. `grounded_query`: Explicit or notebook-scoped factual query -> run FTS5 retrieval and attach clickable citations.
- **Built-in Tools (Non-Coding Mobile Scope):**
  - **Web Search Tool:** Query configured search provider API and return cited synthesis.
  - **Universal Link & Media Extractor:** Extract/summarize text from pasted content, web URLs, YouTube/video links, Google Drive links, images (vision/OCR), audio (STT/transcript), and documents.
  - **Universal File Generator & External Exporter:** Write generated files directly to a **public external folder outside Android `/data`** (e.g., `Documents/QubitAgent/` via Android SAF / persisted directory URI) so files are visible in any file manager.
- **MCP (Model Context Protocol) Client:**
  - Connect to user-configured remote **MCP servers** (HTTP/SSE endpoints with optional bearer token stored in `flutter_secure_storage`).
  - Dynamically discover tools (`tools/list`), validate input JSON schemas, allow per-tool enable/disable toggles, and require explicit user confirmation for external write/destructive actions.
  - Display an inline expandable **Tool Activity Pill** inside the chat bubble showing execution status (`running` -> `completed`/`failed`) and direct action buttons (e.g., `Open File`).

### 4.2 Mode B — Student Mode (Notebooks & Study Studio)
- Accessed instantly from the **Glass Side Bar** or floating mode switcher.
- Strict **`notebookId` isolation** for sources, FTS5 chunks, chat sessions, citations, and artifacts.
- **Dynamic Grounding Pill inside Notebook Composer:**
  - `Sources Only` | `Hybrid (Sources + Web)` | `Free Chat`
- **Citations:** Every factual claim grounded in sources uses clickable `CitationChip` widgets opening the exact `source_chunks` excerpt and `locatorLabel` (never plain unlinked `(Source 7)` text).

---

## 5. Study Studio Export Matrix (Interactive Self-Contained Files)
Every Study Studio item must support exporting directly to the external folder:
`QubitAgent/<NotebookSlug>/<ArtifactType>/<TitleSlug>_<YYYYMMDD>.<ext>`

All `.html` exports **must be 100% self-contained single files** (inline CSS, inline JS, inline SVG — zero CDN/internet dependencies), support both **Dark/Light** and **RTL/LTR**, and reuse the Qubit-agent glass card aesthetic.

| Studio Artifact | Primary Interactive Export | Additional Export Formats | Required Interactive Behavior in `.html` |
| :--- | :--- | :--- | :--- |
| **New note** | `.md` | `.txt`, `.pdf` | Clean editable markdown/print-ready export. |
| **Summary** | `.html` | `.pdf`, `.md`, `.docx` | Collapsible sections, instant in-page keyword search, clickable term tooltips. |
| **Study guide** | `.html` | `.pdf`, `.md` | **Interactive Glossary:** clicking any definition/term opens a detail drawer with full explanation, examples, and source reference. |
| **Concept outline** | `.html` | `.md`, `.json`, `.opml` | Expandable/collapsible concept tree with branch filtering. |
| **Flashcards** | `.html` | `.apkg` (Anki), `.csv`, `.json` | 3D flip cards, keyboard/tap controls, "Know / Review Again" local counter. |
| **Quiz (MCQ & True/False)** | `.html` | `.pdf` (questions + separate answer key), `.json` | Instant grading, rationale reveal per question, final score summary, retry missed items. |
| **Audio overview (monologue & dialogue)** | `.html` | `.mp3`/`.m4a` + `.srt`/`.vtt` | Embedded audio player synced with clickable, auto-highlighted transcript segments. |
| **Whiteboard timeline** | `.html` | `.pdf` (1 step/page), `.png`, `.json` | Step-by-step playback controls (`Prev`/`Play`/`Pause`/`Next`), scrubber, zoom/pan canvas. |
| **Visual diagram** | `.html` | `.svg`, `.png` (high-res), `.mmd` | **Interactive SVG Diagram:** clicking any node opens a detail panel showing its definition, relations, examples, and source citation. |

---

## 6. Folder Structure (`lib/`)
```text
lib/
├── main.dart
├── l10n/                         # app_en.arb, app_ar.arb, generated localizations
├── app/
│   ├── app.dart                  # MaterialApp, ThemeMode (Black/White), Locale, GoRouter
│   ├── di/                       # Riverpod providers & wiring
│   └── routing/                  # Declarative routes (Home Chat, Notebooks, Exports, MCP)
├── core/
│   ├── capabilities/             # BYOK capability matrix & pre-dispatch gating
│   ├── database/                 # Drift DB, migrations, FTS5 virtual table + triggers
│   ├── error/                    # Sealed failure types, localized messages, Retry/Continue
│   ├── export/                   # External SAF folder manager, HTML/PDF/SVG/CSV builders
│   ├── isolates/                 # Worker isolates for parsing, chunking, Arabic normalization
│   ├── mcp/                      # MCP HTTP/SSE client, tool discovery, confirmation gate
│   ├── network/                  # Dio clients, SSE streaming, redaction, CancelToken
│   ├── security/                 # flutter_secure_storage vault for BYOK & MCP tokens
│   └── utils/                    # BiDi helpers, Arabic normalizer, MIME detection
├── shared/
│   ├── theme/                    # Pure Black / Pure White tokens & GlassCard primitives
│   └── widgets/                  # FloatingGlassButton, GlassSideBar, CitationChip, ToolPill
└── features/
    ├── assistant/                # Default General Chat, Intent Router, Web Search, Tool trace
    ├── notebooks/                # Notebook library CRUD & isolation
    ├── sources/                  # Files, Images, Audio, URLs, YouTube, Drive extractors
    ├── chat/                     # Notebook grounded chat, grounding mode pill, streaming UI
    ├── citations/                # Inspector sheet & chunk highlight viewer
    ├── studio/                   # Generators + Export bottom sheet wired to Export Matrix
    ├── audio_overview/           # Script generator, TTS adapter, synced player
    ├── whiteboard/               # Timeline JSON schema, CustomPainter + InteractiveViewer
    ├── visuals/                  # Diagram validator (Mermaid/SVG) + BYOK image adapter
    ├── exports_vault/            # Browser for external QubitAgent/ folder (open/share/delete)
    └── settings/                 # BYOK profiles, MCP server manager, Theme/Locale prefs
```

---

## 7. Drift / SQLite + FTS5 Schema
- `notebooks`: `id TEXT PK`, `title TEXT`, `description TEXT`, `created_at INT`, `updated_at INT`, `is_archived INT`.
- `sources`: `id TEXT PK`, `notebook_id TEXT FK`, `title TEXT`, `mime_type TEXT`, `origin_type TEXT` (`file`|`image`|`audio`|`web`|`youtube`|`drive`|`paste`), `local_path TEXT`, `remote_url TEXT`, `status TEXT`, `error_code TEXT`, `created_at INT`.
- `source_chunks`: `rowid INTEGER PK`, `id TEXT UNIQUE`, `source_id TEXT FK`, `notebook_id TEXT FK`, `chunk_index INT`, `locator_label TEXT`, `raw_content TEXT`, `normalized_content TEXT`, `token_estimate INT`.
- `chunks_fts` (Virtual Table `fts5`): indexed on `normalized_content`, `locator_label` with `AFTER INSERT/UPDATE/DELETE` triggers syncing from `source_chunks`.
- `chat_sessions`: `id TEXT PK`, `scope TEXT` (`general`|`notebook`), `notebook_id TEXT NULL FK`, `grounding_mode TEXT` (`free`|`hybrid`|`sources_only`), `title TEXT`, `created_at INT`, `updated_at INT`.
- `chat_messages`: `id TEXT PK`, `session_id TEXT FK`, `turn_id TEXT`, `role TEXT`, `content TEXT`, `model_id TEXT`, `tool_trace_json TEXT NULL`, `status TEXT`, `error_code TEXT`, `created_at INT`.
- `message_citations`: `id TEXT PK`, `message_id TEXT FK`, `source_id TEXT FK`, `chunk_id TEXT FK`, `quote_snippet TEXT`, `order_index INT`.
- `studio_artifacts`: `id TEXT PK`, `notebook_id TEXT FK`, `type TEXT`, `title TEXT`, `payload_json TEXT`, `media_path TEXT NULL`, `exported_path TEXT NULL`, `created_at INT`.
- `mcp_servers`: `id TEXT PK`, `name TEXT`, `endpoint_url TEXT`, `transport TEXT` (`sse`|`http`), `is_enabled INT`, `allowed_tools_json TEXT`, `last_synced_at INT`.
- `byok_profiles`: `id TEXT PK`, `provider_id TEXT`, `display_name TEXT`, `base_url TEXT`, `default_text_model TEXT`, `default_vision_model TEXT`, `default_image_model TEXT`, `default_audio_model TEXT`, `capabilities_json TEXT`, `is_enabled INT`.
- `exported_files`: `id TEXT PK`, `notebook_id TEXT NULL`, `artifact_id TEXT NULL`, `file_name TEXT`, `format TEXT`, `external_uri TEXT`, `size_bytes INT`, `created_at INT`.

---

## 8. Execution Phases & Verification Gates
1. **Phase 1 — Visual Shell, Floating Controls & Glass Side Bar:**
   - Read screenshots in `References/`.
   - Implement Pure Black/Pure White themes, `GlassCard`, frameless floating buttons/pills (zero rectangular bars), the **Glass Navigation Drawer (Side Bar)**, and event-driven micro-interactions.
   - *Gate:* `flutter analyze --no-pub` clean; verify RTL/LTR layouts with zero overflow on narrow screens.
2. **Phase 2 — General Agent Home, Intent Router & External Exports:**
   - Implement launch-to-chat assistant, `casual_meta` / `tool_action` / `grounded_query` router, Web Search tool, URL/YouTube/Drive extractors, and public `QubitAgent/` export manager.
   - *Gate:* Greetings/meta questions respond naturally inside both General and Notebook chats; exported file is visible in Android file manager outside `/data`.
3. **Phase 3 — MCP Client & Tool Registry:**
   - Implement MCP server config UI, `tools/list` discovery, confirmation dialogs for write actions, and inline `ToolPill` trace inside chat bubbles.
   - *Gate:* Verified tool execution + clean error recovery on unreachable servers; zero secret leakage in logs.
4. **Phase 4 — Student Mode, Interactive Studio Exports & Polish:**
   - Wire all 9 Study Studio items to the **Export Matrix** (including self-contained interactive `.html` Glossary/Diagram/Flashcards/Quiz/Whiteboard exporters), enforce clickable `CitationChip` badges, Mermaid graph validator, and `InteractiveViewer` Whiteboard canvas.
   - *Gate:* All unit tests passing, exported `.html` files open cleanly offline with interactive nodes/definitions working in both Arabic and English.