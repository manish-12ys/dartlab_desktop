import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../features/settings/providers/settings_provider.dart';
import '../features/notebook/providers/notebook_provider.dart';
import '../features/explorer/widgets/file_explorer.dart';
import '../features/variables/widgets/variable_explorer.dart';
import '../features/outline/widgets/notebook_outline.dart';
import '../features/settings/widgets/settings_view.dart';
import '../features/editor/widgets/notebook_editor.dart';
import '../features/search/widgets/notebook_search_panel.dart';
import '../shared/widgets/sidebar_widget.dart';
import '../features/explorer/providers/workspace_provider.dart';

class NewNotebookIntent extends Intent {
  const NewNotebookIntent();
}

class SaveNotebookIntent extends Intent {
  const SaveNotebookIntent();
}

class CloseTabIntent extends Intent {
  const CloseTabIntent();
}

class OpenFolderIntent extends Intent {
  const OpenFolderIntent();
}

class RunAllCellsIntent extends Intent {
  const RunAllCellsIntent();
}

class ShellLayout extends ConsumerStatefulWidget {
  const ShellLayout({super.key});

  @override
  ConsumerState<ShellLayout> createState() => _ShellLayoutState();
}

class _ShellLayoutState extends ConsumerState<ShellLayout> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    super.dispose();
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (!mounted) return false;

    // Check if dialog is open (e.g. if the current route is not active)
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) {
      return false;
    }

    if (event is! KeyDownEvent) return false;

    final isCtrl = HardwareKeyboard.instance.isControlPressed ||
                   HardwareKeyboard.instance.isMetaPressed;
    final isShift = HardwareKeyboard.instance.isShiftPressed;

    if (isCtrl && event.logicalKey == LogicalKeyboardKey.keyN) {
      final workspacePath = ref.read(workspaceProvider).workspacePath;
      final timestamp = DateTime.now().millisecondsSinceEpoch % 10000;
      final path = '$workspacePath${Platform.pathSeparator}untitled_$timestamp.dnb';
      final messenger = ScaffoldMessenger.of(context);
      ref.read(notebookProvider.notifier).createNewNotebook(path).then((_) {
        ref.read(workspaceProvider.notifier).refreshWorkspace();
        messenger.showSnackBar(
          SnackBar(content: Text('Created and opened: untitled_$timestamp.dnb')),
        );
      });
      return true;
    }

    if (isCtrl && event.logicalKey == LogicalKeyboardKey.keyS) {
      final messenger = ScaffoldMessenger.of(context);
      ref.read(notebookProvider.notifier).saveNotebook().then((_) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Notebook saved successfully.')),
        );
      });
      return true;
    }

    if (isCtrl && event.logicalKey == LogicalKeyboardKey.keyW) {
      final activePath = ref.read(notebookProvider).activeTabPath;
      if (activePath != null) {
        ref.read(notebookProvider.notifier).closeNotebook(activePath);
      }
      return true;
    }

    if (isCtrl && event.logicalKey == LogicalKeyboardKey.keyO) {
      _showOpenFolderDialog(context, ref);
      return true;
    }

    if (isShift && event.logicalKey == LogicalKeyboardKey.enter) {
      ref.read(notebookProvider.notifier).executeAllCells();
      return true;
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final settingsNotifier = ref.read(settingsProvider.notifier);
    final notebookState = ref.watch(notebookProvider);
    final notebookNotifier = ref.read(notebookProvider.notifier);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    return Scaffold(
      body: Column(
        children: [
          // Top Menu Bar
          Container(
            height: 36,
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: MenuBar(
              style: const MenuStyle(
                padding: WidgetStatePropertyAll(EdgeInsets.zero),
              ),
              children: [
                SubmenuButton(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: () {
                        final workspacePath = ref.read(workspaceProvider).workspacePath;
                        final timestamp = DateTime.now().millisecondsSinceEpoch % 10000;
                        final path = '$workspacePath${Platform.pathSeparator}untitled_$timestamp.dnb';
                        final messenger = ScaffoldMessenger.of(context);
                        notebookNotifier.createNewNotebook(path).then((_) {
                          ref.read(workspaceProvider.notifier).refreshWorkspace();
                          messenger.showSnackBar(
                            SnackBar(content: Text('Created and opened: untitled_$timestamp.dnb')),
                          );
                        });
                      },
                      child: const Text('New Notebook'),
                    ),
                    MenuItemButton(
                      onPressed: () {
                        _showOpenFolderDialog(context, ref);
                      },
                      child: const Text('Open Folder...'),
                    ),
                    MenuItemButton(
                      onPressed: () {
                        // Open default welcome notebook as demonstration
                        final path = '${Directory.current.path}/notebooks/welcome.dnb';
                        final messenger = ScaffoldMessenger.of(context);
                        notebookNotifier.openNotebook(path).then((_) {
                          messenger.showSnackBar(
                            const SnackBar(content: Text('Opened Welcome Notebook')),
                          );
                        });
                      },
                      child: const Text('Open Welcome...'),
                    ),
                    const PopupMenuDivider(),
                    MenuItemButton(
                      onPressed: () {
                        final messenger = ScaffoldMessenger.of(context);
                        notebookNotifier.saveNotebook().then((_) {
                          messenger.showSnackBar(
                            const SnackBar(content: Text('Notebook saved successfully.')),
                          );
                        });
                      },
                      child: const Text('Save'),
                    ),
                    const PopupMenuDivider(),
                    MenuItemButton(
                      onPressed: () => exit(0),
                      child: const Text('Exit'),
                    ),
                  ],
                  child: const Text('File'),
                ),
                SubmenuButton(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: settingsNotifier.toggleSidebar,
                      child: Text(settings.showSidebar ? 'Hide Sidebar' : 'Show Sidebar'),
                    ),
                    MenuItemButton(
                      onPressed: settingsNotifier.toggleTheme,
                      child: Text(settings.themeMode == ThemeMode.dark
                          ? 'Switch to Light Theme'
                          : 'Switch to Dark Theme'),
                    ),
                  ],
                  child: const Text('View'),
                ),
                SubmenuButton(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: () {
                        notebookNotifier.restartKernel();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Kernel restarted.')),
                        );
                      },
                      child: const Text('Restart Kernel'),
                    ),
                  ],
                  child: const Text('Kernel'),
                ),
                SubmenuButton(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: () => _showDocumentationDialog(context),
                      child: const Text('Documentation'),
                    ),
                    MenuItemButton(
                      onPressed: () {
                        showAboutDialog(
                          context: context,
                          applicationName: 'DartLab Desktop',
                          applicationVersion: 'v1.0.0',
                          applicationIcon: const Icon(Icons.rocket_launch, size: 40),
                          children: [
                            const Text('An interactive code notebook playground for the Dart programming language.'),
                          ],
                        );
                      },
                      child: const Text('About'),
                    ),
                  ],
                  child: const Text('Help'),
                ),
              ],
            ),
          ),
          Divider(color: borderColor),
          // Main Content Row
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Icon stripe sidebar
                const SidebarWidget(),
                // Collapsible active sidebar panel
                if (settings.showSidebar) ...[
                  _getActiveSidebarPanel(settings.activeSidebarTab),
                  VerticalDivider(color: borderColor),
                ],
                // Notebook editor area
                const Expanded(
                  child: NotebookEditor(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _getActiveSidebarPanel(String activeTab) {
    switch (activeTab) {
      case 'explorer':
        return const FileExplorer();
      case 'search':
        return const NotebookSearchPanel();
      case 'variables':
        return const VariableExplorer();
      case 'outline':
        return const NotebookOutline();
      case 'settings':
        return const SettingsView();
      default:
        return const FileExplorer();
    }
  }

  void _showOpenFolderDialog(BuildContext context, WidgetRef ref) {
    final workspaceState = ref.read(workspaceProvider);
    final controller = TextEditingController(text: workspaceState.workspacePath);
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Open Workspace Folder'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter the absolute path of the directory you want to open:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: '/path/to/folder',
                  labelText: 'Folder Path',
                ),
                style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final path = controller.text.trim();
                if (path.isNotEmpty) {
                  final dir = Directory(path);
                  if (dir.existsSync()) {
                    ref.read(workspaceProvider.notifier).setWorkspace(path);
                    Navigator.of(context).pop();
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Directory does not exist: $path')),
                    );
                  }
                }
              },
              child: const Text('Open'),
            ),
          ],
        );
      },
    );
  }

  void _showDocumentationDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.help_outline, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              const Text('DartLab Documentation'),
            ],
          ),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Welcome to DartLab Desktop, the local-first interactive notebook environment for Dart!',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  _buildDocSection(
                    title: '1. Cell Types & Operations',
                    items: [
                      '**Code Cell**: Write executable Dart code. Run using the green Play button or `Ctrl + Enter`. Outputs are rendered directly below the cell.',
                      '**Markdown Cell**: Write rich text documentation using Markdown syntax. Double-click a cell to edit, and click the Checkmark button to render.',
                      'Use cell header action buttons to move, duplicate, collapse, or delete cells.',
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildDocSection(
                    title: '2. Keyboard Shortcuts',
                    items: [
                      '`Ctrl + N` : Create and open a new notebook',
                      '`Ctrl + S` : Save the active notebook',
                      '`Ctrl + W` : Close the active notebook tab',
                      '`Ctrl + O` : Open a new workspace folder',
                      '`Ctrl + Enter` : Execute active cell',
                      '`Shift + Enter` : Run all cells in current notebook',
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildDocSection(
                    title: '3. Workspace & Tool Panels',
                    items: [
                      '**Explorer**: View files in your workspace, open notebooks, and delete/create files.',
                      '**Search**: Perform full-text search queries across all notebook cells in real-time.',
                      '**Variables**: Inspect live runtime variables in memory, refreshed dynamically after cell runs.',
                      '**Outline**: Navigate quickly between markdown `#` headers in your notebook.',
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  static Widget _buildDocSection({required String title, required List<String> items}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        const SizedBox(height: 8),
        ...items.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 6.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
                  Expanded(
                    child: RichText(
                      text: _parseDocText(item),
                    ),
                  ),
                ],
              ),
            )),
      ],
    );
  }

  static TextSpan _parseDocText(String text) {
    final parts = text.split('**');
    final children = <TextSpan>[];
    for (int i = 0; i < parts.length; i++) {
      final isBold = i % 2 == 1;
      final part = parts[i];
      if (part.contains('`')) {
        final subparts = part.split('`');
        for (int j = 0; j < subparts.length; j++) {
          final isCode = j % 2 == 1;
          children.add(TextSpan(
            text: subparts[j],
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              fontFamily: isCode ? 'monospace' : null,
              fontSize: isCode ? 12 : null,
              backgroundColor: isCode ? const Color(0x1F808080) : null,
            ),
          ));
        }
      } else {
        children.add(TextSpan(
          text: part,
          style: TextStyle(
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          ),
        ));
      }
    }
    return TextSpan(children: children, style: const TextStyle(fontSize: 13, height: 1.4));
  }
}
