import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';
import 'package:flutter_code_editor/src/search/result.dart';
import 'package:flutter_code_editor/src/search/match.dart';
import 'package:flutter_highlight/themes/monokai-sublime.dart';
import 'package:flutter_highlight/themes/github.dart';
import 'package:highlight/languages/dart.dart';

import '../../notebook/providers/notebook_provider.dart';
import '../../notebook/models/notebook_model.dart';
import '../../explorer/providers/workspace_provider.dart';

// ---------------------------------------------------------------------------
//  Intent for running the current cell via Ctrl+Enter
// ---------------------------------------------------------------------------

class _RunCellIntent extends Intent {
  const _RunCellIntent();
}

// ---------------------------------------------------------------------------
//  Main notebook editor (ConsumerWidget)
// ---------------------------------------------------------------------------

class NotebookEditor extends ConsumerStatefulWidget {
  const NotebookEditor({super.key});

  @override
  ConsumerState<NotebookEditor> createState() => _NotebookEditorState();
}

class _NotebookEditorState extends ConsumerState<NotebookEditor> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _cellKeys = {};

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notebookState = ref.watch(notebookProvider);
    final notebookNotifier = ref.read(notebookProvider.notifier);

    ref.listen<JumpTarget?>(jumpToCellProvider, (previous, next) {
      if (next != null) {
        final key = _cellKeys[next.cellId];
        if (key != null && key.currentContext != null) {
          Scrollable.ensureVisible(
            key.currentContext!,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
          );
        } else {
          final double estimatedOffset = next.index * 320.0;
          if (_scrollController.hasClients) {
            final double maxScroll = _scrollController.position.maxScrollExtent;
            _scrollController.animateTo(
              estimatedOffset.clamp(0.0, maxScroll),
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
            ).then((_) {
              Future.delayed(const Duration(milliseconds: 50), () {
                if (mounted && key != null && key.currentContext != null) {
                  Scrollable.ensureVisible(
                    key.currentContext!,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                  );
                }
              });
            });
          }
        }
      }
    });

    if (notebookState.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (notebookState.tabs.isEmpty) {
      return _buildLandingPage(context, theme, notebookNotifier);
    }

    final notebook = notebookState.notebook;
    if (notebook == null) {
      return _buildLandingPage(context, theme, notebookNotifier);
    }

    final activePath = notebookState.filePath ?? '';
    final filename = activePath.split(Platform.pathSeparator).last;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: Column(
        children: [
          _buildTabBar(context, notebookState, notebookNotifier, theme, isDark),
          if (notebookState.errorMessage != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: Colors.redAccent.withValues(alpha: 0.15),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      notebookState.errorMessage!,
                      style: const TextStyle(color: Colors.redAccent, fontSize: 13, height: 1.4),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.redAccent, size: 16),
                    onPressed: () {
                      notebookNotifier.clearError();
                    },
                  ),
                ],
              ),
            ),
          _buildToolbar(context, theme, filename, notebookNotifier, notebook),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(24),
              itemCount: notebook.cells.length + 1,
              itemBuilder: (context, index) {
                if (index == notebook.cells.length) {
                  return _buildAddCellButtons(notebookNotifier, notebook);
                }
                final cell = notebook.cells[index];
                final isExecuting = notebookState.executingCells.contains(cell.id);
                final cellKey = _cellKeys.putIfAbsent(cell.id, () => GlobalKey());
                return Container(
                  key: cellKey,
                  child: _CellContainer(
                    key: ValueKey(cell.id),
                    cell: cell,
                    index: index,
                    isExecuting: isExecuting,
                    onRun: () => notebookNotifier.executeCell(cell.id),
                    onDelete: () => notebookNotifier.deleteCell(cell.id),
                    onMoveUp: index > 0 ? () => notebookNotifier.reorderCell(index, -1) : null,
                    onMoveDown: index < notebook.cells.length - 1
                        ? () => notebookNotifier.reorderCell(index, 1)
                        : null,
                    onDuplicate: () => notebookNotifier.duplicateCell(index),
                    onContentChanged: (v) => notebookNotifier.updateCellSource(cell.id, v),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(
    BuildContext context,
    NotebookState notebookState,
    NotebookNotifier notifier,
    ThemeData theme,
    bool isDark,
  ) {
    final activeColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final inactiveColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textTheme = theme.textTheme;

    return Container(
      key: const ValueKey('notebook_tab_bar'),
      height: 38,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF090D16) : const Color(0xFFE2E8F0),
        border: Border(
          bottom: BorderSide(color: borderColor, width: 1),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: notebookState.tabs.map((tab) {
                  final isActive = tab.filePath == notebookState.activeTabPath;
                  final filename = tab.filePath.split(Platform.pathSeparator).last;
                  return GestureDetector(
                    onTap: () => notifier.selectTab(tab.filePath),
                    child: Container(
                      key: ValueKey('tab_${tab.filePath}'),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: isActive ? activeColor : inactiveColor,
                        border: Border(
                          right: BorderSide(color: borderColor, width: 1),
                          top: isActive
                              ? BorderSide(color: theme.colorScheme.primary, width: 2)
                              : BorderSide.none,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            filename,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                              color: isActive
                                  ? (isDark ? Colors.white : Colors.black)
                                  : (isDark ? Colors.grey[400] : Colors.grey[600]),
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () {
                              notifier.closeNotebook(tab.filePath);
                            },
                            child: Icon(
                              Icons.close,
                              size: 14,
                              color: isActive
                                  ? (isDark ? Colors.white54 : Colors.black54)
                                  : (isDark ? Colors.grey[600] : Colors.grey[400]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add, size: 18),
            tooltip: 'New Notebook',
            onPressed: () {
              final workspacePath = ref.read(workspaceProvider).workspacePath;
              final timestamp = DateTime.now().millisecondsSinceEpoch % 10000;
              final newPath = '$workspacePath${Platform.pathSeparator}untitled_$timestamp.dnb';
              notifier.createNewNotebook(newPath);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLandingPage(
    BuildContext context,
    ThemeData theme,
    NotebookNotifier notebookNotifier,
  ) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.rocket_launch, size: 64, color: theme.colorScheme.primary),
                const SizedBox(height: 24),
                Text('Welcome to DartLab', style: theme.textTheme.headlineMedium),
                const SizedBox(height: 12),
                Text(
                  'Open an existing .dnb notebook from the Explorer,\n'
                  'or create a new notebook to start experimenting with Dart JIT.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 32),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 16,
                  runSpacing: 12,
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Create New Notebook'),
                      onPressed: () {
                        final timestamp = DateTime.now().millisecondsSinceEpoch % 10000;
                        final absolutePath =
                            '${Directory.current.path}/notebooks/untitled_$timestamp.dnb';
                        notebookNotifier.createNewNotebook(absolutePath);
                      },
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      ),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.description_outlined),
                      label: const Text('Open Welcome Notebook'),
                      onPressed: () {
                        final absolutePath =
                            '${Directory.current.path}/notebooks/welcome.dnb';
                        notebookNotifier.openNotebook(absolutePath);
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar(
    BuildContext context,
    ThemeData theme,
    String filename,
    NotebookNotifier notebookNotifier,
    DnbNotebook notebook,
  ) {
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
            width: 1,
          ),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.play_arrow),
              tooltip: 'Run All Cells (Shift+Enter)',
              onPressed: () => notebookNotifier.executeAllCells(),
            ),
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Restart Kernel (Clear Outputs)',
              onPressed: () => notebookNotifier.restartKernel(),
            ),
            IconButton(
              icon: const Icon(Icons.save_outlined),
              tooltip: 'Save Notebook (Ctrl+S)',
              onPressed: () {
                final messenger = ScaffoldMessenger.of(context);
                notebookNotifier.saveNotebook().then((_) {
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Notebook saved successfully.')),
                  );
                });
              },
            ),
            const VerticalDivider(width: 20, thickness: 1),
            TextButton.icon(
              onPressed: () => notebookNotifier.addCell('code', notebook.cells.length),
              icon: const Icon(Icons.add_box_outlined, size: 16),
              label: const Text('Code'),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              icon: const Icon(Icons.text_fields_outlined, size: 16),
              label: const Text('Markdown'),
              onPressed: () => notebookNotifier.addCell('markdown', notebook.cells.length),
            ),
            const SizedBox(width: 24),
            Text(
              filename,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: 16),
            Text(
              'Kernel: Dart JIT',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: Colors.green,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.lens, color: Colors.green, size: 12),
            const SizedBox(width: 16),
            // Shortcut hint
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'Ctrl+Enter = Run Cell',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 11,
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddCellButtons(NotebookNotifier notifier, DnbNotebook notebook) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          ElevatedButton.icon(
            onPressed: () => notifier.addCell('code', notebook.cells.length),
            icon: const Icon(Icons.add),
            label: const Text('Code Cell'),
          ),
          ElevatedButton.icon(
            onPressed: () => notifier.addCell('markdown', notebook.cells.length),
            icon: const Icon(Icons.add),
            label: const Text('Markdown Cell'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
//  Cell Container widget
// ---------------------------------------------------------------------------

class _CellContainer extends ConsumerStatefulWidget {
  final DnbCell cell;
  final int index;
  final bool isExecuting;
  final VoidCallback onRun;
  final VoidCallback onDelete;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onDuplicate;
  final ValueChanged<String> onContentChanged;

  const _CellContainer({
    super.key,
    required this.cell,
    required this.index,
    required this.isExecuting,
    required this.onRun,
    required this.onDelete,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onDuplicate,
    required this.onContentChanged,
  });

  @override
  ConsumerState<_CellContainer> createState() => _CellContainerState();
}

class _CellContainerState extends ConsumerState<_CellContainer> {
  // Code editor controller (used for code cells)
  late CodeController _codeController;

  // Plain text controller (used for markdown editing)
  late TextEditingController _markdownController;

  bool _isFocused = false;
  bool _isCollapsed = false;
  bool _isEditingMarkdown = false;

  // Bracket pairs for auto-close
  static const _openToClose = {'(': ')', '[': ']', '{': '}'};
  static const _closers = {')', ']', '}'};

  // Prevent recursive listener calls
  bool _handlingBracket = false;

  @override
  void initState() {
    super.initState();
    _codeController = CodeController(
      text: widget.cell.source,
      language: dart,
    );
    _codeController.addListener(_handleBracketAutoClose);
    // Seed custom Dart completions beyond keywords
    _codeController.autocompleter.setCustomWords([
      'print', 'println', 'toString', 'length', 'isEmpty', 'isNotEmpty',
      'contains', 'startsWith', 'endsWith', 'substring', 'split', 'join',
      'map', 'where', 'toList', 'toSet', 'first', 'last', 'forEach',
      'async', 'await', 'Future', 'Stream', 'List', 'Map', 'Set',
      'String', 'int', 'double', 'bool', 'dynamic', 'Object', 'void',
      'null', 'true', 'false', 'this', 'super', 'new', 'const', 'final',
      'var', 'late', 'required', 'typedef', 'enum', 'class', 'extends',
      'implements', 'mixin', 'abstract', 'static', 'override', 'get', 'set',
      'return', 'if', 'else', 'for', 'while', 'do', 'switch', 'case',
      'break', 'continue', 'try', 'catch', 'finally', 'throw', 'rethrow',
      'import', 'export', 'library', 'part', 'show', 'hide',
      'DateTime', 'Duration', 'RegExp', 'Uri', 'File', 'Directory',
      'jsonDecode', 'jsonEncode', 'jsonDecode',
    ]);

    _markdownController = TextEditingController(text: widget.cell.source);
    _isEditingMarkdown =
        widget.cell.type == 'markdown' && widget.cell.source.isEmpty;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final query = ref.read(searchQueryProvider);
        _updateSearchHighlight(query);
      }
    });
  }

  /// Auto-close brackets: when user types `(`, `[`, or `{`, insert the
  /// matching closer and place the cursor between them.
  void _handleBracketAutoClose() {
    if (_handlingBracket) return;
    final value = _codeController.value;
    final text = value.text;
    final sel = value.selection;

    if (!sel.isCollapsed) return;
    final cursor = sel.baseOffset;
    if (cursor <= 0 || cursor > text.length) return;

    final lastChar = text[cursor - 1];

    // --- Auto-close opening bracket ---
    if (_openToClose.containsKey(lastChar)) {
      final closer = _openToClose[lastChar]!;
      // Don't double-insert if the next char is already the closer
      if (cursor < text.length && text[cursor] == closer) return;

      _handlingBracket = true;
      final newText =
          text.substring(0, cursor) + closer + text.substring(cursor);
      _codeController.value = value.copyWith(
        text: newText,
        selection: TextSelection.collapsed(offset: cursor),
        composing: TextRange.empty,
      );
      _handlingBracket = false;
      return;
    }

    // --- Skip-over closing bracket if it already exists ---
    if (_closers.contains(lastChar)) {
      // The character was just inserted at cursor-1.
      // If cursor < text.length and the char at cursor is the same closer,
      // it means we duplicated it — remove the one just typed and jump over.
      if (cursor < text.length && text[cursor] == lastChar) {
        _handlingBracket = true;
        final newText =
            text.substring(0, cursor - 1) + text.substring(cursor);
        _codeController.value = value.copyWith(
          text: newText,
          selection: TextSelection.collapsed(offset: cursor),
          composing: TextRange.empty,
        );
        _handlingBracket = false;
      }
    }
  }

  @override
  void didUpdateWidget(covariant _CellContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cell.source != widget.cell.source) {
      // Update code controller without triggering onContentChanged
      if (widget.cell.type == 'code' &&
          _codeController.fullText != widget.cell.source) {
        _codeController.fullText = widget.cell.source;
      }
      if (widget.cell.type == 'markdown') {
        _markdownController.text = widget.cell.source;
      }
    }
  }

  @override
  void dispose() {
    _codeController.removeListener(_handleBracketAutoClose);
    _codeController.dispose();
    _markdownController.dispose();
    super.dispose();
  }

  void _updateSearchHighlight(String query) {
    if (widget.cell.type != 'code') return;
    if (query.isEmpty) {
      if (_codeController.fullSearchResult.matches.isNotEmpty) {
        _codeController.fullSearchResult = SearchResult.empty;
        _codeController.value = _codeController.value;
      }
      return;
    }

    final text = _codeController.text;
    final matches = <SearchMatch>[];
    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();

    int start = 0;
    while (true) {
      final index = lowerText.indexOf(lowerQuery, start);
      if (index == -1) break;
      matches.add(SearchMatch(start: index, end: index + query.length));
      start = index + query.length;
    }

    _codeController.fullSearchResult = SearchResult(matches: matches);
    _codeController.value = _codeController.value;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(searchQueryProvider, (previous, next) {
      _updateSearchHighlight(next ?? '');
    });

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isCode = widget.cell.type == 'code';

    return Shortcuts(
      shortcuts: {
        const SingleActivator(LogicalKeyboardKey.enter, control: true):
            const _RunCellIntent(),
      },
      child: Actions(
        actions: {
          _RunCellIntent: CallbackAction<_RunCellIntent>(
            onInvoke: (_) {
              if (isCode) widget.onRun();
              return null;
            },
          ),
        },
        child: FocusScope(
          child: Focus(
            onFocusChange: (focus) => setState(() => _isFocused = focus),
            child: Container(
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _isFocused
                      ? theme.colorScheme.primary
                      : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                  width: _isFocused ? 2 : 1,
                ),
                boxShadow: _isFocused
                    ? [
                        BoxShadow(
                          color: theme.colorScheme.primary.withValues(alpha: 0.15),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        )
                      ]
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildCellHeader(context, theme, isDark, isCode),
                  if (!_isCollapsed) ...[
                    _buildCellBody(context, theme, isDark, isCode),
                    if (isCode &&
                        (widget.cell.outputs.isNotEmpty || widget.isExecuting))
                      _buildOutputArea(context, theme, isDark),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Cell header bar ────────────────────────────────────────────────────────

  Widget _buildCellHeader(
    BuildContext context,
    ThemeData theme,
    bool isDark,
    bool isCode,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF0F172A).withValues(alpha: 0.4)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(11),
          topRight: const Radius.circular(11),
          bottomLeft: _isCollapsed ? const Radius.circular(11) : Radius.zero,
          bottomRight: _isCollapsed ? const Radius.circular(11) : Radius.zero,
        ),
      ),
      child: Row(
        children: [
          // Cell type badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: isCode
                  ? theme.colorScheme.primary.withValues(alpha: 0.1)
                  : theme.colorScheme.secondary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              isCode ? 'DART' : 'MARKDOWN',
              style: theme.textTheme.labelLarge?.copyWith(
                fontSize: 10,
                color: isCode
                    ? theme.colorScheme.primary
                    : theme.colorScheme.secondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (isCode) ...[
            Text(
              widget.cell.executionCount != null
                  ? '[${widget.cell.executionCount}]'
                  : '[ ]',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontFamily: 'monospace',
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 8),
            // Shortcut hint on header
            Text(
              '⌃↵ run',
              style: TextStyle(
                fontSize: 10,
                color: isDark
                    ? const Color(0xFF64748B)
                    : const Color(0xFF94A3B8),
              ),
            ),
          ],
          const Spacer(),
          // Action buttons
          if (widget.onMoveUp != null)
            _headerBtn(
              icon: Icons.arrow_upward,
              tooltip: 'Move Up',
              onPressed: widget.onMoveUp!,
            ),
          if (widget.onMoveDown != null)
            _headerBtn(
              icon: Icons.arrow_downward,
              tooltip: 'Move Down',
              onPressed: widget.onMoveDown!,
            ),
          if (!isCode)
            _headerBtn(
              icon: _isEditingMarkdown ? Icons.visibility : Icons.edit,
              tooltip: _isEditingMarkdown ? 'Show Preview' : 'Edit Cell',
              onPressed: () => setState(() => _isEditingMarkdown = !_isEditingMarkdown),
            ),
          _headerBtn(
            icon: _isCollapsed ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up,
            tooltip: _isCollapsed ? 'Expand Cell' : 'Collapse Cell',
            onPressed: () => setState(() => _isCollapsed = !_isCollapsed),
          ),
          _headerBtn(
            icon: Icons.copy_outlined,
            tooltip: 'Duplicate Cell',
            onPressed: widget.onDuplicate,
          ),
          _headerBtn(
            icon: Icons.delete_outline,
            tooltip: 'Delete Cell',
            onPressed: widget.onDelete,
          ),
        ],
      ),
    );
  }

  Widget _headerBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      icon: Icon(icon, size: 14),
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints(),
      padding: const EdgeInsets.all(6),
    );
  }

  // ── Cell body ──────────────────────────────────────────────────────────────

  Widget _buildCellBody(
    BuildContext context,
    ThemeData theme,
    bool isDark,
    bool isCode,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left gutter: run button or markdown toggle
        Padding(
          padding: const EdgeInsets.only(left: 12, top: 12),
          child: isCode ? _buildRunButton() : _buildMarkdownToggleButton(),
        ),
        // Editor / preview area
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 12, 12),
            child: isCode ? _buildCodeEditor(isDark) : _buildMarkdownArea(theme),
          ),
        ),
      ],
    );
  }

  Widget _buildRunButton() {
    return widget.isExecuting
        ? const SizedBox(
            width: 32,
            height: 32,
            child: Padding(
              padding: EdgeInsets.all(8.0),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        : Tooltip(
            message: 'Run Cell',
            child: IconButton(
              icon: const Icon(Icons.play_arrow_rounded, color: Colors.green),
              onPressed: widget.onRun,
              iconSize: 24,
            ),
          );
  }

  Widget _buildMarkdownToggleButton() {
    return _isEditingMarkdown
        ? IconButton(
            icon: const Icon(Icons.check_circle_outline, color: Colors.green),
            tooltip: 'Render Markdown',
            onPressed: () => setState(() => _isEditingMarkdown = false),
            iconSize: 24,
          )
        : IconButton(
            icon: const Icon(Icons.edit_note, color: Colors.blueGrey),
            tooltip: 'Edit Markdown',
            onPressed: () => setState(() => _isEditingMarkdown = true),
            iconSize: 24,
          );
  }

  // ── Code editor (flutter_code_editor) ─────────────────────────────────────

  Widget _buildCodeEditor(bool isDark) {
    final codeTheme = isDark ? monokaiSublimeTheme : githubTheme;

    return CodeTheme(
      data: CodeThemeData(styles: codeTheme),
      child: Focus(
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.enter) {
            final isCtrlPressed = HardwareKeyboard.instance.isControlPressed;
            final isAltPressed = HardwareKeyboard.instance.isAltPressed;
            final isMetaPressed = HardwareKeyboard.instance.isMetaPressed;
            if (!isCtrlPressed && !isAltPressed && !isMetaPressed) {
              if (_codeController.popupController.shouldShow) {
                _codeController.insertSelectedWord();
                return KeyEventResult.handled;
              }
            }
          }
          return KeyEventResult.ignored;
        },
        child: CodeField(
          controller: _codeController,
          minLines: 3,
          textStyle: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 13.5,
            height: 1.5,
          ),
          gutterStyle: const GutterStyle(
            showLineNumbers: true,
            showErrors: true,
            showFoldingHandles: true,
            width: 52,
            margin: 8,
            textAlign: TextAlign.right,
          ),
          onChanged: (value) {
            widget.onContentChanged(_codeController.fullText);
          },
        ),
      ),
    );
  }

  // ── Markdown area ──────────────────────────────────────────────────────────

  Widget _buildMarkdownArea(ThemeData theme) {
    if (!_isEditingMarkdown) {
      return GestureDetector(
        onDoubleTap: () => setState(() => _isEditingMarkdown = true),
        child: Container(
          width: double.infinity,
          color: Colors.transparent,
          child: widget.cell.source.trim().isEmpty
              ? Text(
                  'Empty markdown cell. Double-click to edit.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: theme.disabledColor,
                  ),
                )
              : MarkdownBody(
                  data: widget.cell.source,
                  selectable: true,
                ),
        ),
      );
    }

    return TextField(
      controller: _markdownController,
      maxLines: null,
      onChanged: (val) => widget.onContentChanged(val),
      style: const TextStyle(fontSize: 14, height: 1.6),
      decoration: const InputDecoration(
        border: InputBorder.none,
        hintText: 'Enter markdown here...',
      ),
    );
  }

  // ── Output area ───────────────────────────────────────────────────────────

  Widget _buildOutputArea(BuildContext context, ThemeData theme, bool isDark) {
    return Column(
      children: [
        const Divider(height: 1),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(11),
              bottomRight: Radius.circular(11),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'OUTPUT',
                    style: theme.textTheme.labelLarge?.copyWith(fontSize: 10),
                  ),
                  if (widget.cell.executionTime != null)
                    Text(
                      'Took ${widget.cell.executionTime}ms',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontSize: 10,
                        color: theme.disabledColor,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (widget.isExecuting)
                Row(
                  children: [
                    const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 1.5),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Running on JIT Kernel...',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontStyle: FontStyle.italic,
                        fontSize: 13,
                      ),
                    ),
                  ],
                )
              else
                for (var output in widget.cell.outputs)
                  _buildOutputContent(context, output, isDark),
            ],
          ),
        ),
      ],
    );
  }

  // ── Output content renderers ───────────────────────────────────────────────

  bool _isValidJson(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    if (!((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
        (trimmed.startsWith('[') && trimmed.endsWith(']')))) {
      return false;
    }
    try {
      jsonDecode(trimmed);
      return true;
    } catch (_) {
      return false;
    }
  }

  String _formatJson(String text) {
    try {
      final decoded = jsonDecode(text.trim());
      return const JsonEncoder.withIndent('  ').convert(decoded);
    } catch (_) {
      return text;
    }
  }

  String _htmlToMarkdown(String html) {
    var md = html;
    md = md.replaceAll(RegExp(r'<(strong|b)>'), '**');
    md = md.replaceAll(RegExp(r'</(strong|b)>'), '**');
    md = md.replaceAll(RegExp(r'<(em|i)>'), '*');
    md = md.replaceAll(RegExp(r'</(em|i)>'), '*');
    md = md.replaceAll(RegExp(r'<p>'), '');
    md = md.replaceAll(RegExp(r'</p>'), '\n\n');
    md = md.replaceAll(RegExp(r'<br\s*/?>'), '\n');
    for (int i = 1; i <= 6; i++) {
      md = md.replaceAll(RegExp('<h$i>'), '${"#" * i} ');
      md = md.replaceAll(RegExp('</h$i>'), '\n\n');
    }
    if (md.contains('<table')) {
      md = md.replaceAll(RegExp(r'</?(table|tbody|thead|tfoot)>'), '');
      final rows = md.split('<tr>');
      final markdownRows = <String>[];
      bool firstRow = true;
      for (var row in rows) {
        final cleanRow = row.split('</tr>').first.trim();
        if (cleanRow.isEmpty) continue;
        final cellReg = RegExp(r'<(td|th)>(.*?)</(td|th)>', dotAll: true);
        final matches = cellReg.allMatches(cleanRow);
        final cells = matches.map((m) => m.group(2)?.trim() ?? '').toList();
        if (cells.isNotEmpty) {
          markdownRows.add('| ${cells.join(' | ')} |');
          if (firstRow) {
            markdownRows.add('| ${cells.map((_) => '---').join(' | ')} |');
            firstRow = false;
          }
        }
      }
      md = markdownRows.join('\n');
    }
    return md;
  }

  Widget _buildOutputContent(
      BuildContext context, DnbOutput output, bool isDark) {
    final theme = Theme.of(context);
    final isStderr = output.type == 'stderr';
    final content = output.content;
    final trimmedContent = content.trim();

    if (!isStderr && trimmedContent.isNotEmpty) {
      // 1. Base64 Image (data URI or bracket format)
      if (trimmedContent.startsWith('data:image/') && trimmedContent.contains(';base64,')) {
        final parts = trimmedContent.split(';base64,');
        if (parts.length == 2) {
          try {
            final bytes = base64Decode(parts[1].trim());
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Image.memory(bytes, fit: BoxFit.contain),
            );
          } catch (_) {}
        }
      }
      if (trimmedContent.startsWith('[image/') && trimmedContent.endsWith(']')) {
        final inner = trimmedContent.substring(1, trimmedContent.length - 1);
        final parts = inner.split(';base64,');
        if (parts.length == 2) {
          try {
            final bytes = base64Decode(parts[1].trim());
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Image.memory(bytes, fit: BoxFit.contain),
            );
          } catch (_) {}
        }
      }

      // 2. Network or File Image
      if (trimmedContent.startsWith('http://') || trimmedContent.startsWith('https://')) {
        if (trimmedContent.endsWith('.png') || trimmedContent.endsWith('.jpg') || trimmedContent.endsWith('.jpeg') || trimmedContent.endsWith('.gif')) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Image.network(trimmedContent, fit: BoxFit.contain),
          );
        }
      }
      if (trimmedContent.startsWith('/') || (trimmedContent.length > 2 && trimmedContent.substring(1, 3) == ':\\')) {
        final file = File(trimmedContent);
        if (file.existsSync() && (trimmedContent.endsWith('.png') || trimmedContent.endsWith('.jpg') || trimmedContent.endsWith('.jpeg') || trimmedContent.endsWith('.gif'))) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Image.file(file, fit: BoxFit.contain),
          );
        }
      }

      // 3. HTML table or structured markup
      if (trimmedContent.contains('<table') || trimmedContent.contains('</div>') || trimmedContent.contains('</p>') || trimmedContent.contains('<html>') || trimmedContent.startsWith('<!DOCTYPE')) {
        final markdown = _htmlToMarkdown(trimmedContent);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: MarkdownBody(data: markdown, selectable: true),
        );
      }

      // 4. Markdown Table
      if (trimmedContent.contains('|') && trimmedContent.contains('\n|')) {
        final hasSeparator = RegExp(r'\|[\s-]*:?[\s-]*\|[\s-]*:?[\s-]*\|').hasMatch(trimmedContent) ||
                             RegExp(r'\|[\s-]*---').hasMatch(trimmedContent);
        if (hasSeparator) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: MarkdownBody(data: trimmedContent, selectable: true),
          );
        }
      }

      // 5. JSON Array of Objects (re-format to Markdown table)
      if (trimmedContent.startsWith('[') && trimmedContent.endsWith(']')) {
        try {
          final decoded = jsonDecode(trimmedContent);
          if (decoded is List && decoded.isNotEmpty && decoded.first is Map) {
            final firstMap = decoded.first as Map;
            final headers = firstMap.keys.map((k) => k.toString()).toList();
            final sb = StringBuffer();
            sb.writeln('| ${headers.join(' | ')} |');
            sb.writeln('| ${headers.map((_) => '---').join(' | ')} |');
            for (final row in decoded) {
              if (row is Map) {
                final values = headers.map((h) => row[h]?.toString() ?? '').toList();
                sb.writeln('| ${values.join(' | ')} |');
              }
            }
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: MarkdownBody(data: sb.toString(), selectable: true),
            );
          }
        } catch (_) {}
      }

      // 6. JSON Object / Formatting fallback
      if (_isValidJson(trimmedContent)) {
        final prettyJson = _formatJson(trimmedContent);
        final emeraldColor =
            isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
        final cardBgColor = isDark
            ? const Color(0xFF064E3B).withValues(alpha: 0.2)
            : const Color(0xFFECFDF5);
        final cardBorderColor =
            isDark ? const Color(0xFF065F46) : const Color(0xFFA7F3D0);

        return Container(
          margin: const EdgeInsets.only(top: 4, bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cardBgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: cardBorderColor, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.data_object, size: 14, color: emeraldColor),
                  const SizedBox(width: 6),
                  Text(
                    'JSON Output',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: emeraldColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SelectableText(
                prettyJson,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  color: emeraldColor,
                  height: 1.4,
                ),
              ),
            ],
          ),
        );
      }
    }

    final textColor = isStderr
        ? Colors.redAccent
        : (isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7));

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: SelectableText(
        content,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontFamily: 'monospace',
          fontSize: 13,
          color: textColor,
        ),
      ),
    );
  }
}
