import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dnb_validator/dnb_validator.dart';
import 'package:dartlab_kernel/kernel/kernel.dart';
import '../models/notebook_model.dart';
import '../../explorer/providers/workspace_provider.dart';

class NotebookTab {
  final String filePath;
  final DnbNotebook notebook;
  final String? errorMessage;
  final ValidationResult? validationResult;
  final bool isLoading;
  final Set<String> executingCells;
  final List<VariableInfo> variables;
  final NotebookSession? session;
  final int executionCounter;

  NotebookTab({
    required this.filePath,
    required this.notebook,
    this.errorMessage,
    this.validationResult,
    this.isLoading = false,
    this.executingCells = const {},
    this.variables = const [],
    this.session,
    this.executionCounter = 0,
  });

  NotebookTab copyWith({
    String? filePath,
    DnbNotebook? notebook,
    String? errorMessage,
    bool clearError = false,
    ValidationResult? validationResult,
    bool? isLoading,
    Set<String>? executingCells,
    List<VariableInfo>? variables,
    NotebookSession? session,
    int? executionCounter,
  }) {
    return NotebookTab(
      filePath: filePath ?? this.filePath,
      notebook: notebook ?? this.notebook,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      validationResult: validationResult ?? this.validationResult,
      isLoading: isLoading ?? this.isLoading,
      executingCells: executingCells ?? this.executingCells,
      variables: variables ?? this.variables,
      session: session ?? this.session,
      executionCounter: executionCounter ?? this.executionCounter,
    );
  }
}

class NotebookState {
  final List<NotebookTab> tabs;
  final String? activeTabPath;
  final bool isLoading;

  NotebookState({
    List<NotebookTab>? tabs,
    String? activeTabPath,
    this.isLoading = false,
    DnbNotebook? notebook,
    String? filePath,
    String? errorMessage,
    ValidationResult? validationResult,
    Set<String> executingCells = const {},
    List<VariableInfo> variables = const [],
  })  : tabs = tabs ??
            (notebook != null || filePath != null
                ? [
                    NotebookTab(
                      filePath: filePath ?? '',
                      notebook: notebook ?? DnbNotebook(cells: []),
                      errorMessage: errorMessage,
                      validationResult: validationResult,
                      executingCells: executingCells,
                      variables: variables,
                    )
                  ]
                : const []),
        activeTabPath = activeTabPath ?? filePath;

  NotebookState copyWith({
    List<NotebookTab>? tabs,
    String? activeTabPath,
    bool? isLoading,
  }) {
    return NotebookState(
      tabs: tabs ?? this.tabs,
      activeTabPath: activeTabPath ?? this.activeTabPath,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  NotebookTab? get activeTab {
    if (tabs.isEmpty) return null;
    if (activeTabPath == null) return tabs.first;
    return tabs.firstWhere(
      (t) => t.filePath == activeTabPath,
      orElse: () => tabs.first,
    );
  }

  DnbNotebook? get notebook => activeTab?.notebook;
  String? get filePath => activeTabPath;
  String? get errorMessage => activeTab?.errorMessage;
  ValidationResult? get validationResult => activeTab?.validationResult;
  Set<String> get executingCells => activeTab?.executingCells ?? const {};
  List<VariableInfo> get variables => activeTab?.variables ?? const [];
}

class NotebookNotifier extends StateNotifier<NotebookState> {
  final Ref _ref;
  NotebookNotifier(this._ref) : super(NotebookState()) {
    restoreState().then((_) {
      if (state.tabs.isEmpty) {
        final welcomePath = '${Directory.current.path}/notebooks/welcome.dnb';
        openNotebook(welcomePath);
      }
    });
  }

  final _validator = DnbValidator();

  void _updateTab(String path, NotebookTab Function(NotebookTab) updater) {
    state = state.copyWith(
      tabs: state.tabs.map((t) => t.filePath == path ? updater(t) : t).toList(),
    );
  }

  void _updateActiveTab(NotebookTab Function(NotebookTab) updater) {
    if (state.activeTabPath != null) {
      _updateTab(state.activeTabPath!, updater);
    }
  }

  void clearError() {
    _updateActiveTab((t) => t.copyWith(clearError: true));
  }

  Future<void> _saveWorkspaceState() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      final dir = Directory('.dartlab_kernel');
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      final file = File('.dartlab_kernel/workspace_state.json');
      final data = {
        'workspacePath': _ref.read(workspaceProvider).workspacePath,
        'openTabs': state.tabs.map((t) => t.filePath).toList(),
        'activeTabPath': state.activeTabPath,
      };
      await file.writeAsString(jsonEncode(data));
    } catch (_) {}
  }

  Future<void> restoreState() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      final file = File('.dartlab_kernel/workspace_state.json');
      if (file.existsSync()) {
        final content = await file.readAsString();
        final data = jsonDecode(content) as Map<String, dynamic>;

        final workspacePath = data['workspacePath'] as String?;
        if (workspacePath != null && Directory(workspacePath).existsSync()) {
          _ref.read(workspaceProvider.notifier).setWorkspace(workspacePath);
        }

        final openTabs = data['openTabs'] as List?;
        final activeTabPath = data['activeTabPath'] as String?;

        if (openTabs != null && openTabs.isNotEmpty) {
          state = state.copyWith(isLoading: true);
          final loadedTabs = <NotebookTab>[];
          for (var path in openTabs) {
            final filePath = path as String;
            final file = File(filePath);
            if (file.existsSync()) {
              try {
                final content = await file.readAsString();
                final validation = await _validator.validate(content);
                final json = jsonDecode(content) as Map<String, dynamic>;
                final notebook = DnbNotebook.fromJson(json);

                int maxExec = 0;
                for (var cell in notebook.cells) {
                  if (cell.executionCount != null && cell.executionCount! > maxExec) {
                    maxExec = cell.executionCount!;
                  }
                }
                loadedTabs.add(NotebookTab(
                  filePath: filePath,
                  notebook: notebook,
                  validationResult: validation,
                  executionCounter: maxExec,
                ));
              } catch (_) {}
            }
          }

          String? newActive = activeTabPath;
          if (newActive != null && !loadedTabs.any((t) => t.filePath == newActive)) {
            newActive = loadedTabs.isNotEmpty ? loadedTabs.first.filePath : null;
          }

          state = state.copyWith(
            tabs: loadedTabs,
            activeTabPath: newActive ?? (loadedTabs.isNotEmpty ? loadedTabs.first.filePath : null),
            isLoading: false,
          );
        }
      }
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> openNotebook(String path) async {
    final existingIndex = state.tabs.indexWhere((t) => t.filePath == path);
    if (existingIndex != -1) {
      state = state.copyWith(activeTabPath: path);
      _saveWorkspaceState();
      return;
    }

    state = state.copyWith(isLoading: true);
    try {
      final file = File(path);
      if (!await file.exists()) {
        state = state.copyWith(isLoading: false);
        return;
      }

      final content = await file.readAsString();
      final validation = await _validator.validate(content);

      if (!validation.valid) {
        final newNotebook = DnbNotebook(cells: []);
        final newTab = NotebookTab(
          filePath: path,
          notebook: newNotebook,
          errorMessage: 'Validation failed:\n${validation.getSummary()}',
          validationResult: validation,
        );
        state = state.copyWith(
          tabs: [...state.tabs, newTab],
          activeTabPath: path,
          isLoading: false,
        );
        _saveWorkspaceState();
        return;
      }

      final json = jsonDecode(content) as Map<String, dynamic>;
      final notebook = DnbNotebook.fromJson(json);

      int maxExec = 0;
      for (var cell in notebook.cells) {
        if (cell.executionCount != null && cell.executionCount! > maxExec) {
          maxExec = cell.executionCount!;
        }
      }

      final newTab = NotebookTab(
        filePath: path,
        notebook: notebook,
        validationResult: validation,
        executionCounter: maxExec,
      );

      _ref.read(workspaceProvider.notifier).addRecentFile(path);

      state = state.copyWith(
        tabs: [...state.tabs, newTab],
        activeTabPath: path,
        isLoading: false,
      );
      _saveWorkspaceState();
    } catch (e) {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> createNewNotebook(String path) async {
    final existingIndex = state.tabs.indexWhere((t) => t.filePath == path);
    if (existingIndex != -1) {
      state = state.copyWith(activeTabPath: path);
      _saveWorkspaceState();
      return;
    }

    state = state.copyWith(isLoading: true);
    try {
      final newNotebook = DnbNotebook(
        cells: [
          DnbCell(
            id: 'cell_1',
            type: 'markdown',
            source: '# New Notebook\n\nStart typing code or markdown here.',
          ),
          DnbCell(
            id: 'cell_2',
            type: 'code',
            source: 'print("Hello, DartLab!");',
          ),
        ],
      );

      final content = const JsonEncoder.withIndent('  ').convert(newNotebook.toJson());
      final file = File(path);
      final directory = file.parent;
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
      await file.writeAsString(content);

      final validation = await _validator.validate(content);
      final newTab = NotebookTab(
        filePath: path,
        notebook: newNotebook,
        validationResult: validation,
        executionCounter: 0,
      );

      _ref.read(workspaceProvider.notifier).addRecentFile(path);

      state = state.copyWith(
        tabs: [...state.tabs, newTab],
        activeTabPath: path,
        isLoading: false,
      );
      _saveWorkspaceState();
    } catch (e) {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> closeNotebook(String path) async {
    final targetIndex = state.tabs.indexWhere((t) => t.filePath == path);
    if (targetIndex == -1) return;

    final tab = state.tabs[targetIndex];
    if (tab.session != null) {
      await tab.session!.shutdown();
    }

    final newTabs = state.tabs.where((t) => t.filePath != path).toList();
    String? newActivePath = state.activeTabPath;

    if (newActivePath == path) {
      if (newTabs.isNotEmpty) {
        final nextIndex = targetIndex.clamp(0, newTabs.length - 1);
        newActivePath = newTabs[nextIndex].filePath;
      } else {
        newActivePath = null;
      }
    }

    state = state.copyWith(
      tabs: newTabs,
      activeTabPath: newActivePath,
    );
    _saveWorkspaceState();
  }

  void selectTab(String path) {
    if (state.tabs.any((t) => t.filePath == path)) {
      state = state.copyWith(activeTabPath: path);
      _saveWorkspaceState();
    }
  }

  Future<void> saveNotebook() async {
    final tab = state.activeTab;
    if (tab == null) return;

    try {
      final content = const JsonEncoder.withIndent('  ').convert(tab.notebook.toJson());
      final file = File(tab.filePath);
      await file.writeAsString(content);

      final validation = await _validator.validate(content);
      _updateActiveTab((t) => t.copyWith(validationResult: validation));
    } catch (e) {
      _updateActiveTab((t) => t.copyWith(errorMessage: 'Error saving notebook: $e'));
    }
  }

  void updateCellSource(String cellId, String newSource) {
    final tab = state.activeTab;
    if (tab == null) return;

    final updatedCells = tab.notebook.cells.map((cell) {
      if (cell.id == cellId) {
        return cell.copyWith(source: newSource);
      }
      return cell;
    }).toList();

    _updateActiveTab((t) => t.copyWith(
      notebook: t.notebook.copyWith(cells: updatedCells),
    ));
  }

  void addCell(String type, int index) {
    final tab = state.activeTab;
    if (tab == null) return;

    final id = 'cell_${DateTime.now().millisecondsSinceEpoch}';
    final newCell = DnbCell(
      id: id,
      type: type,
      source: '',
    );

    final updatedCells = List<DnbCell>.from(tab.notebook.cells);
    if (index >= 0 && index <= updatedCells.length) {
      updatedCells.insert(index, newCell);
    } else {
      updatedCells.add(newCell);
    }

    _updateActiveTab((t) => t.copyWith(
      notebook: t.notebook.copyWith(cells: updatedCells),
    ));
  }

  void deleteCell(String cellId) {
    final tab = state.activeTab;
    if (tab == null) return;

    final updatedCells = tab.notebook.cells.where((cell) => cell.id != cellId).toList();

    _updateActiveTab((t) => t.copyWith(
      notebook: t.notebook.copyWith(cells: updatedCells),
    ));
  }

  void reorderCell(int index, int direction) {
    final tab = state.activeTab;
    if (tab == null) return;

    final targetIndex = index + direction;
    if (targetIndex < 0 || targetIndex >= tab.notebook.cells.length) return;

    final updatedCells = List<DnbCell>.from(tab.notebook.cells);
    final cell = updatedCells.removeAt(index);
    updatedCells.insert(targetIndex, cell);

    _updateActiveTab((t) => t.copyWith(
      notebook: t.notebook.copyWith(cells: updatedCells),
    ));
  }

  void duplicateCell(int index) {
    final tab = state.activeTab;
    if (tab == null) return;

    final source = tab.notebook.cells[index];
    final id = 'cell_${DateTime.now().millisecondsSinceEpoch}';
    final duplicate = DnbCell(
      id: id,
      type: source.type,
      source: source.source,
      executionCount: source.executionCount,
      outputs: source.outputs,
    );

    final updatedCells = List<DnbCell>.from(tab.notebook.cells);
    updatedCells.insert(index + 1, duplicate);

    _updateActiveTab((t) => t.copyWith(
      notebook: t.notebook.copyWith(cells: updatedCells),
    ));
  }

  Future<NotebookSession> _ensureSessionForTab(String tabPath) async {
    final tabIndex = state.tabs.indexWhere((t) => t.filePath == tabPath);
    if (tabIndex == -1) throw Exception('Tab not found: $tabPath');

    var tab = state.tabs[tabIndex];
    if (tab.session == null || !tab.session!.isAlive) {
      final filename = tab.filePath.split(Platform.pathSeparator).last;
      final sanitizedId = filename.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');
      final session = NotebookSession(
        id: sanitizedId,
        sessionDir: '.dartlab_kernel/sessions',
      );
      await session.start();

      _updateTab(tabPath, (t) => t.copyWith(session: session));
      tab = state.tabs.firstWhere((t) => t.filePath == tabPath);
    }
    return tab.session!;
  }

  Future<void> restartKernel() async {
    final tab = state.activeTab;
    if (tab == null) return;

    if (tab.session != null) {
      await tab.session!.restart();
    }

    final updatedCells = tab.notebook.cells.map((cell) {
      if (cell.type == 'code') {
        return cell.copyWith(
          clearExecutionCount: true,
          clearExecutionTime: true,
          outputs: const [],
        );
      }
      return cell;
    }).toList();

    _updateActiveTab((t) => t.copyWith(
      notebook: t.notebook.copyWith(cells: updatedCells),
      executingCells: const {},
      variables: const [],
      executionCounter: 0,
    ));
  }

  Future<void> executeAllCells() async {
    final tab = state.activeTab;
    if (tab == null) return;

    for (var cell in tab.notebook.cells) {
      if (cell.type == 'code') {
        await executeCell(cell.id);
      }
    }
  }

  Future<void> executeCell(String cellId) async {
    final tab = state.activeTab;
    if (tab == null) return;
    final path = tab.filePath;

    int cellIndex = tab.notebook.cells.indexWhere((c) => c.id == cellId);
    if (cellIndex == -1) return;

    final cell = tab.notebook.cells[cellIndex];
    if (cell.type != 'code') return;

    final currentExecuting = Set<String>.from(tab.executingCells);
    currentExecuting.add(cellId);
    _updateTab(path, (t) => t.copyWith(executingCells: currentExecuting));

    try {
      final session = await _ensureSessionForTab(path);

      var processedCode = cell.source.replaceAll(RegExp(r'\bmain\s*\('), 'userMain(');
      if (processedCode.contains('userMain(')) {
        final hasParams = RegExp(r'\buserMain\s*\(\s*[^)\s]').hasMatch(processedCode);
        if (hasParams) {
          processedCode += '\n;userMain([]);';
        } else {
          processedCode += '\n;userMain();';
        }
      }

      final result = await session.executeSequential(processedCode);

      if (!mounted) return;

      final outputs = <DnbOutput>[];
      bool isDisposed = false;
      for (final out in result.outputs) {
        outputs.add(DnbOutput(
          type: out.type == OutputType.stderr ? 'stderr' : 'stdout',
          content: '${out.content}\n',
        ));
      }
      for (final err in result.errors) {
        outputs.add(DnbOutput(
          type: 'stderr',
          content: '${err.name}: ${err.message}\n${err.stackTrace ?? ""}\n',
        ));
        if (err.message.contains('Service connection disposed') ||
            err.message.contains('connection closed') ||
            err.message.contains('Connection closed')) {
          isDisposed = true;
        }
      }

      if (isDisposed) {
        final targetTab = state.tabs.firstWhere((t) => t.filePath == path);
        targetTab.session?.shutdown();
        _updateTab(path, (t) => t.copyWith(session: null));
      }

      final currentTab = state.tabs.firstWhere((t) => t.filePath == path);
      final newExecCount = currentTab.executionCounter + 1;

      final updatedCell = cell.copyWith(
        executionCount: newExecCount,
        executionTime: result.executionTime,
        outputs: outputs,
      );

      final updatedCells = List<DnbCell>.from(currentTab.notebook.cells);
      updatedCells[cellIndex] = updatedCell;

      final afterExecuting = Set<String>.from(currentTab.executingCells);
      afterExecuting.remove(cellId);

      _updateTab(path, (t) => t.copyWith(
        notebook: t.notebook.copyWith(cells: updatedCells),
        executingCells: afterExecuting,
        variables: isDisposed ? const [] : result.variables,
        executionCounter: newExecCount,
      ));
    } catch (e, stack) {
      if (!mounted) return;
      final currentTab = state.tabs.firstWhere((t) => t.filePath == path);
      final afterExecuting = Set<String>.from(currentTab.executingCells);
      afterExecuting.remove(cellId);

      final bool isDisposed = e.toString().contains('Service connection disposed') ||
          e.toString().contains('connection closed') ||
          e.toString().contains('Connection closed');

      if (isDisposed) {
        currentTab.session?.shutdown();
        _updateTab(path, (t) => t.copyWith(session: null));
      }

      final newExecCount = currentTab.executionCounter + 1;
      final updatedCell = cell.copyWith(
        executionCount: newExecCount,
        clearExecutionTime: true,
        outputs: [
          DnbOutput(type: 'stderr', content: 'Kernel Error: $e\n$stack'),
        ],
      );
      final updatedCells = List<DnbCell>.from(currentTab.notebook.cells);
      updatedCells[cellIndex] = updatedCell;

      _updateTab(path, (t) => t.copyWith(
        notebook: t.notebook.copyWith(cells: updatedCells),
        executingCells: afterExecuting,
        variables: isDisposed ? const [] : t.variables,
        executionCounter: newExecCount,
      ));
    }
  }

  Future<void> refreshVariables() async {
    final tab = state.activeTab;
    if (tab == null || tab.session == null || !tab.session!.isAlive) return;
    try {
      final result = await tab.session!.executeSequential('');
      if (!mounted) return;
      _updateActiveTab((t) => t.copyWith(variables: result.variables));
    } catch (_) {}
  }

  @override
  void dispose() {
    for (var tab in state.tabs) {
      tab.session?.shutdown();
    }
    super.dispose();
  }
}

final notebookProvider = StateNotifierProvider<NotebookNotifier, NotebookState>((ref) {
  return NotebookNotifier(ref);
});

// ---------------------------------------------------------------------------
//  Notebook Outline & Navigation Models
// ---------------------------------------------------------------------------

class OutlineHeader {
  final String cellId;
  final int cellIndex;
  final String title;
  final int level;

  OutlineHeader({
    required this.cellId,
    required this.cellIndex,
    required this.title,
    required this.level,
  });
}

class JumpTarget {
  final String cellId;
  final int index;
  final DateTime timestamp;

  JumpTarget(this.cellId, this.index, this.timestamp);
}

final jumpToCellProvider = StateProvider<JumpTarget?>((ref) => null);

List<OutlineHeader> parseNotebookOutline(DnbNotebook? notebook) {
  if (notebook == null) return [];
  final headers = <OutlineHeader>[];
  for (int i = 0; i < notebook.cells.length; i++) {
    final cell = notebook.cells[i];
    if (cell.type == 'markdown') {
      final lines = cell.source.split('\n');
      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.startsWith('#')) {
          int level = 0;
          while (level < trimmed.length && trimmed[level] == '#') {
            level++;
          }
          if (level < trimmed.length && trimmed[level] == ' ') {
            final title = trimmed.substring(level + 1).trim();
            if (title.isNotEmpty) {
              headers.add(OutlineHeader(
                cellId: cell.id,
                cellIndex: i,
                title: title,
                level: level,
              ));
            }
          }
        }
      }
    }
  }
  return headers;
}

// ---------------------------------------------------------------------------
//  Notebook Search State & Scanner Models
// ---------------------------------------------------------------------------

final searchQueryProvider = StateProvider<String>((ref) => '');

class SearchResultItem {
  final String cellId;
  final int cellIndex;
  final String cellType;
  final int lineIndex;
  final String lineContent;
  final int matchIndexInLine;
  final String query;

  SearchResultItem({
    required this.cellId,
    required this.cellIndex,
    required this.cellType,
    required this.lineIndex,
    required this.lineContent,
    required this.matchIndexInLine,
    required this.query,
  });
}

List<SearchResultItem> searchNotebook(DnbNotebook? notebook, String query) {
  if (notebook == null || query.isEmpty) return [];
  final results = <SearchResultItem>[];
  final lowerQuery = query.toLowerCase();

  for (int i = 0; i < notebook.cells.length; i++) {
    final cell = notebook.cells[i];
    final lines = cell.source.split('\n');
    for (int j = 0; j < lines.length; j++) {
      final line = lines[j];
      final lowerLine = line.toLowerCase();
      int start = 0;
      while (true) {
        final index = lowerLine.indexOf(lowerQuery, start);
        if (index == -1) break;
        results.add(SearchResultItem(
          cellId: cell.id,
          cellIndex: i,
          cellType: cell.type,
          lineIndex: j,
          lineContent: line,
          matchIndexInLine: index,
          query: query,
        ));
        start = index + query.length;
      }
    }
  }
  return results;
}


