# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-06-23

### Added
- Phase 10: Stable Release (Multi-tab Support, Shortcuts, Persistence, and Rich Outputs):
  - Refactored `NotebookState` to support `NotebookTab` sessions and concurrent notebooks.
  - Implemented workspace state persistence, saving and restoring open tabs and the active tab from local workspace config (`.dartlab_kernel/workspace_state.json`).
  - Added horizontal scrollable Tab Bar UI displaying file names with close buttons and a new tab button.
  - Added global keyboard shortcuts (`Ctrl+N` for New Notebook, `Ctrl+S` for Save, `Ctrl+W` for Close Tab, and `Ctrl+O` for Open Folder).
  - Implemented premium rich output renderers: base64/network/file images (`Image.memory`, `Image.network`, `Image.file`), basic HTML-to-markdown tags, HTML `<table>` parsing, and JSON list of objects formatting into markdown tables.
  - Resolved test pollution by ignoring state persistence during testing runs.
  - Added full widget test coverage verifying tab bar navigation, close actions, image/HTML/JSON-to-table output rendering.

## [0.9.0-beta] - 2026-06-23

### Added
- Phase 9: Search Notebook:
  - Added global `searchQueryProvider` to manage the active search query state.
  - Implemented `SearchResultItem` and a dynamic `searchNotebook` utility scanner to find query occurrences line-by-line in markdown and code cells.
  - Built `NotebookSearchPanel` sidebar widget containing a search input field, clear query button, matches count, and scrollable results list.
  - Rendered search results with cell metadata badges and highlighted query terms using styled `RichText` and `TextSpan` snippets.
  - Wired search results `onTap` to trigger scroll navigation using `jumpToCellProvider`.
  - Integrated Search tab toggle button into the app sidebar layout.
  - Added programmatic search matching highlights for `CodeField` editors by setting `fullSearchResult` in active code controllers when the query changes.

## [0.8.0-beta] - 2026-06-23

### Added
- Phase 8: Notebook Outline:
  - Added `OutlineHeader` and `JumpTarget` models to represent markdown header outline items and scroll-navigation targets.
  - Implemented `parseNotebookOutline()` utility to dynamically extract heading hierarchies (`#` to `######`) from markdown cells in real-time.
  - Added a state-shared `jumpToCellProvider` for coordinating editor jumps from the outline sidebar.
  - Converted the sidebar `NotebookOutline` to a `ConsumerWidget` to watch notebook changes dynamically, rendering headings with indented tag icons and custom typography.
  - Implemented an elegant "No Headers Found" empty-state panel for the outline sidebar.
  - Converted `NotebookEditor` to a stateful consumer widget with a `ScrollController` and dynamic cell-ID-to-`GlobalKey` maps to listen to jumps and scroll to cells with a smooth, self-healing alignment mechanism.

### Fixed
- Autocomplete Suggestion Selection:
  - Wrapped `CodeField` editors with a `Focus` widget that intercepts the `Enter` key (without control, alt, or meta modifiers) when the autocomplete popup is open.
  - Intercepted keys select and insert the active suggestion using `insertSelectedWord()`, consuming the event and preventing double-newlines from being inserted.

## [0.7.0-beta] - 2026-06-23

### Added
- Variable Explorer live panel (Phase 7):
  - Extended `NotebookState` with a `List<VariableInfo> variables` field to track active JIT variables.
  - Updated `NotebookNotifier` to capture `result.variables` automatically after every successful cell execution.
  - Implemented `refreshVariables()` method to poll the active JIT session without side effects.
  - Reset variables list to `[]` on `openNotebook`, `createNewNotebook`, and `restartKernel` to keep state clean.
  - Converted `VariableExplorer` sidebar panel to a `ConsumerStatefulWidget` watching the live `notebookProvider`.
  - Rendered variable rows displaying the variable **name** (brand primary), **type** (brand secondary), and **value preview** (monospace font).
  - Added real-time filter/search input that narrows the variable list by name or type.
  - Wired the "Refresh" icon button to trigger `refreshVariables()` with a spinner indicator.
  - Added comprehensive widget test covering variable tracking, search filtering, filter clearing, refresh, and kernel-restart reset.

## [0.6.0-beta] - 2026-06-23

### Added
- Live Workspace & File Explorer:
  - Created `workspaceProvider` to manage and watch the active workspace directory recursively.
  - Implemented dynamic, expandable/collapsible file tree view rendering directories, notebooks (`.dnb`), and files.
  - Implemented custom in-app "Open Folder" dialog for path input and switching workspaces.
  - Implemented new notebook creation dialog and file system creation under the active workspace.
  - Added safe file deletion action next to notebook files with delete confirmation dialogs.
  - Displayed a collapsible "RECENT FILES" panel listing recently opened notebook paths.
  - Integrated top menu bar hooks and sidebar shortcuts to open folders and create notebooks.
  - Added robust integration widget tests covering workspace switching, file trees, notebook creation, and deletion.

## [0.5.0-alpha] - 2026-06-23

### Added
- Cell execution time tracking:
  - Recorded milliseconds taken for cell compilation and evaluation from JIT VM Service.
  - Displayed execution duration (e.g. `Took 45ms`) on the right side of the code cell output header.
- Custom JSON pretty-printing output rendering:
  - Automatically detected if code cell standard output (`stdout`) contains valid JSON data.
  - Parsed and auto-formatted/pretty-printed the JSON output with a two-space indentation.
  - Rendered JSON outputs inside a custom, styled card container featuring emerald green syntax coloring.
- Copy-paste support:
  - Replaced plain `Text` widgets inside the output panels with `SelectableText` for easy text selection and copying.
- Custom `main()` method execution support:
  - Implemented an evaluation-time preprocessor that renames user-defined `main()` blocks to `userMain()` and appends execution trigger calls.
  - Avoided double-declaration compilation conflicts with the JIT execution template while preserving traditional learning styles.

## [0.4.0-alpha] - 2026-06-23

### Added
- Stateful JIT execution via `dartlab_kernel`:
  - Integrated published `dartlab_kernel` package (v0.3.0).
  - Managed child process VM Service session lifecycle with on-demand starts.
  - Implemented sequentially enqueued execution (`executeSequential`) of cells.
  - Mapped evaluated variable states and cumulative class declarations dynamically.
  - Supported stdout/stderr streams, VM compile errors, and runtime unhandled exception catches.
  - Wired editor toolbar "Restart Kernel" button to cleanly restart the VM session and clear cell states.
  - Cleaned up VM session subprocess and temporary files on active notebook switch or notifier disposal.

## [0.3.0-alpha] - 2026-06-23

### Added
- Rich Markdown rendering in Notebook Editor:
  - Integrated `flutter_markdown` (v0.7.3) to display formatted rich text.
  - Added double-tap gesture to toggle Markdown cells into edit mode.
  - Added "Edit Cell" and "Show Preview" toggle buttons in cell headers.
  - Introduced checkmark render button inside the content column when editing Markdown.
  - Added empty markdown placeholder state.
- Cell expand/collapse (folding):
  - Added expand/collapse action toggles in cell headers for all cells.
  - Collapsing a cell completely hides its source input and outputs.
  - Dynamic corner rounding adjustment when a cell is collapsed.

## [0.2.0-alpha] - 2026-06-23

### Added
- DNB Notebook Specification integration:
  - Integrated hosted package `dnb_validator` (v1.0.0) from package registry.
  - Added hosted package `dartlab_kernel` (v0.3.0) to dependencies.
  - Implemented `DnbNotebook`, `DnbCell`, and `DnbOutput` serialization models.
  - Created Riverpod `notebookProvider` managing file lifecycle and in-memory mutations.
  - Added `welcome.dnb` and `data_analysis.dnb` sample files to the filesystem.
  - Wired `FileExplorer`, `NotebookEditor`, and top `MenuBar` to the notebook provider.

## [0.1.0-alpha] - 2026-06-23

### Added
- Initial project structure for DartLab Desktop application.
- State management infrastructure using Riverpod.
- Premium Material 3 Dark and Light themes with custom styling.
- Desktop Shell Layout:
  - Menu Bar with File, Edit, View, Kernel, and Help menus.
  - Collapsible Sidebar with tabs for File Explorer, Variable Explorer, Outline, and Settings.
  - Interactive Notebook Editor mock with Markdown and Code cells.
  - Theme mode toggling.
  - Application Settings panels.
