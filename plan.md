Since you already have:

```text
✓ dnb-spec published
✓ dnb_validator published
✓ dartlab-kernel published
```

the Desktop plan should be adjusted to **reuse existing packages** instead of rebuilding notebook models and kernel logic.

# DartLab Desktop — Updated Plan

## Repository

```text
dartlab-desktop
```

## Dependencies

```text
✓ dnb_validator
✓ dartlab_kernel
✓ Flutter Desktop
```

---

# Phase 1 — Application Shell

## Goal

Get a working desktop application running.

### Deliverables

```text
✓ Window
✓ Menu Bar
✓ Sidebar
✓ Notebook Area
✓ Theme Support
✓ App Settings
```

### Layout

```text
┌─────────────────────────────────┐
│ Menu Bar                        │
├──────────┬──────────────────────┤
│ Sidebar  │ Editor               │
│          │                      │
└──────────┴──────────────────────┘
```

### Release

```text
v0.1.0-alpha
```

---

# Phase 2 — DNB Integration

## Goal

Use published DNB packages.

### Deliverables

```text
✓ Open .dnb file
✓ Parse notebook
✓ Validate notebook
✓ Save notebook
✓ Create notebook
```

### Use

```dart
import 'package:dnb_validator/dnb_validator.dart';
```

No custom parser.

### Release

```text
v0.2.0-alpha
```

---

# Phase 3 — Notebook Editor

## Goal

Display notebook contents.

### Deliverables

```text
✓ Render markdown cells
✓ Render code cells
✓ Add cell
✓ Delete cell
✓ Move cell
✓ Duplicate cell
✓ Collapse cell
```

### Release

```text
v0.3.0-alpha
```

---

# Phase 4 — Kernel Integration

## Goal

Use published kernel package.

### Use

```dart
import 'package:dartlab_kernel/dartlab_kernel.dart';
```

### Deliverables

```text
✓ Start kernel
✓ Execute cell
✓ Execute all
✓ Restart kernel
✓ Shutdown kernel
```

### MVP Test

Cell 1

```dart
var x = 10;
```

Cell 2

```dart
print(x);
```

Output

```text
10
```

### Release

```text
v0.4.0-alpha
```

---

# Phase 5 — Output Rendering

## Goal

Render kernel results.

### Deliverables

```text
✓ stdout
✓ stderr
✓ exceptions
✓ execution time
✓ json output
```

### Release

```text
v0.5.0-alpha
```

---

# Phase 6 — File Explorer

### Deliverables

```text
✓ Open Folder
✓ Workspace
✓ Recent Files
✓ Create Notebook
✓ Delete Notebook
```

### Inspired By

```text
VS Code
```

### Release

```text
v0.6.0-beta
```

---

# Phase 7 — Variable Explorer

## Data Source

```text
dartlab_kernel
```

### Deliverables

```text
✓ Variable List
✓ Type Information
✓ Value Preview
✓ Search Variables
```

### Release

```text
v0.7.0-beta
```

---

# Phase 8 — Notebook Outline

### Deliverables

```text
✓ Header Detection
✓ Outline Navigation
✓ Jump To Section
```

### Release

```text
v0.8.0-beta
```

---

# Phase 9 — Search

### Deliverables

```text
✓ Search Notebook
✓ Search Markdown
✓ Search Code
✓ Highlight Matches
```

### Release

```text
v0.9.0-beta
```

---

# Phase 10 — Stable Release

### Deliverables

```text
✓ Multi-tab Notebooks
✓ Keyboard Shortcuts
✓ Workspace Persistence
✓ Rich Outputs
✓ Images
✓ Tables
✓ HTML Rendering
```

### Release

```text
v1.0.0
```

---

# Folder Structure

```text
lib/
│
├── app/
│
├── core/
│   ├── services/
│   ├── constants/
│   └── theme/
│
├── shared/
│   ├── widgets/
│   └── providers/
│
├── features/
│   │
│   ├── notebook/
│   ├── editor/
│   ├── kernel/
│   ├── outputs/
│   ├── explorer/
│   ├── variables/
│   ├── outline/
│   ├── search/
│   └── settings/
│
└── main.dart
```

# Immediate Next Task

Build only these 4 things first:

```text
1. Flutter Desktop Window
2. Open .dnb File
3. Render Cells
4. Execute Cell Using dartlab_kernel
```

Once those work, you already have the core of a Dart notebook application. Everything else becomes incremental improvements.
