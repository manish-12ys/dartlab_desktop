import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import '../../notebook/providers/notebook_provider.dart';
import '../providers/workspace_provider.dart';

class FileExplorer extends ConsumerWidget {
  const FileExplorer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    final notebookState = ref.watch(notebookProvider);
    final notebookNotifier = ref.read(notebookProvider.notifier);
    final workspaceState = ref.watch(workspaceProvider);

    final activePath = notebookState.filePath ?? '';
    final workspaceDirName = p.basename(workspaceState.workspacePath).toUpperCase();

    return Container(
      width: 250,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'EXPLORER',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.folder_open_outlined, size: 18),
                      tooltip: 'Open Workspace Folder',
                      onPressed: () {
                        _showOpenFolderDialog(context, ref, workspaceState.workspacePath);
                      },
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    IconButton(
                      icon: const Icon(Icons.note_add_outlined, size: 18),
                      tooltip: 'New Notebook (.dnb)',
                      onPressed: () {
                        _showCreateNotebookDialog(context, ref, workspaceState.workspacePath, notebookNotifier);
                      },
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(),
          // Workspace Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Row(
              children: [
                Icon(Icons.keyboard_arrow_down, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    workspaceDirName.isEmpty ? 'WORKSPACE' : workspaceDirName,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          // Dynamic workspace file tree
          Expanded(
            child: workspaceState.rootEntities.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(
                        'Empty workspace.\nCreate a notebook to start.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.disabledColor,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(left: 12.0),
                    itemCount: workspaceState.rootEntities.length,
                    itemBuilder: (context, index) {
                      final entity = workspaceState.rootEntities[index];
                      return _FileSystemItem(
                        key: ValueKey(entity.path),
                        entity: entity,
                        activeFilePath: activePath,
                        onFileSelected: (path) {
                          if (path.endsWith('.dnb')) {
                            notebookNotifier.openNotebook(path);
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Opening file: ${p.basename(path)}')),
                            );
                          }
                        },
                        onFileDeleted: (path) {
                          _showDeleteConfirmDialog(context, ref, path);
                        },
                      );
                    },
                  ),
          ),
          // Recent Files Collapsible Section
          if (workspaceState.recentFiles.isNotEmpty) ...[
            const Divider(),
            _RecentFilesSection(
              recentFiles: workspaceState.recentFiles,
              activePath: activePath,
              onFileSelected: (path) => notebookNotifier.openNotebook(path),
            ),
          ],
        ],
      ),
    );
  }

  void _showOpenFolderDialog(BuildContext context, WidgetRef ref, String currentPath) {
    final controller = TextEditingController(text: currentPath);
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

  void _showCreateNotebookDialog(
    BuildContext context,
    WidgetRef ref,
    String workspacePath,
    NotebookNotifier notebookNotifier,
  ) {
    final controller = TextEditingController(text: 'untitled.dnb');
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Create New Notebook'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter the name of the new notebook (must end in .dnb):',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'notebook_name.dnb',
                ),
                style: const TextStyle(fontSize: 13),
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
                var name = controller.text.trim();
                if (name.isNotEmpty) {
                  if (!name.endsWith('.dnb')) {
                    name = '$name.dnb';
                  }
                  final path = '$workspacePath${Platform.pathSeparator}$name';
                  notebookNotifier.createNewNotebook(path).then((_) {
                    ref.read(workspaceProvider.notifier).refreshWorkspace();
                    if (context.mounted) {
                      Navigator.of(context).pop();
                    }
                  });
                }
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );
  }

  void _showDeleteConfirmDialog(BuildContext context, WidgetRef ref, String filePath) {
    final name = p.basename(filePath);
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Notebook'),
          content: Text('Are you sure you want to permanently delete "$name"? This cannot be undone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () {
                ref.read(workspaceProvider.notifier).deleteFile(filePath).then((_) {
                  ref.read(notebookProvider.notifier).closeNotebook(filePath);
                  if (context.mounted) {
                    Navigator.of(context).pop();
                  }
                });
              },
              child: const Text('Delete', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }
}

class _FileSystemItem extends StatefulWidget {
  final FileSystemEntity entity;
  final String activeFilePath;
  final ValueChanged<String> onFileSelected;
  final ValueChanged<String> onFileDeleted;

  const _FileSystemItem({
    super.key,
    required this.entity,
    required this.activeFilePath,
    required this.onFileSelected,
    required this.onFileDeleted,
  });

  @override
  State<_FileSystemItem> createState() => _FileSystemItemState();
}

class _FileSystemItemState extends State<_FileSystemItem> {
  bool _isExpanded = false;
  List<FileSystemEntity> _children = [];
  bool _isLoadingChildren = false;

  void _toggleExpand() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _loadChildren();
      }
    });
  }

  void _loadChildren() {
    if (widget.entity is! Directory) return;
    setState(() {
      _isLoadingChildren = true;
    });
    try {
      final dir = Directory(widget.entity.path);
      final list = dir.listSync();
      list.sort((a, b) {
        final aIsDir = a is Directory;
        final bIsDir = b is Directory;
        if (aIsDir && !bIsDir) return -1;
        if (!aIsDir && bIsDir) return 1;
        return a.path.compareTo(b.path);
      });
      setState(() {
        _children = list;
        _isLoadingChildren = false;
      });
    } catch (_) {
      setState(() {
        _children = [];
        _isLoadingChildren = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDir = widget.entity is Directory;
    final path = widget.entity.path;
    final name = p.basename(path);
    final isSelected = widget.activeFilePath == path;

    Widget item = InkWell(
      onTap: () {
        if (isDir) {
          _toggleExpand();
        } else {
          widget.onFileSelected(path);
        }
      },
      hoverColor: theme.colorScheme.primary.withValues(alpha: 0.05),
      child: Container(
        color: isSelected ? theme.colorScheme.primary.withValues(alpha: 0.12) : null,
        padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 8.0),
        child: Row(
          children: [
            if (isDir)
              Icon(
                _isExpanded ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_right,
                size: 16,
              )
            else
              const SizedBox(width: 16),
            Icon(
              isDir ? Icons.folder : (name.endsWith('.dnb') ? Icons.description : Icons.insert_drive_file),
              size: 16,
              color: isDir ? Colors.amber[700] : (name.endsWith('.dnb') ? theme.colorScheme.primary : theme.iconTheme.color),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                name,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  color: isSelected ? theme.colorScheme.primary : null,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (!isDir && name.endsWith('.dnb'))
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 14, color: Colors.redAccent),
                tooltip: 'Delete Notebook',
                constraints: const BoxConstraints(),
                padding: EdgeInsets.zero,
                onPressed: () {
                  widget.onFileDeleted(path);
                },
              ),
          ],
        ),
      ),
    );

    if (isDir && _isExpanded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          item,
          Padding(
            padding: const EdgeInsets.only(left: 12.0),
            child: _isLoadingChildren
                ? const Padding(
                    padding: EdgeInsets.all(8.0),
                    child: SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 1.5),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: _children.map((child) {
                      return _FileSystemItem(
                        key: ValueKey(child.path),
                        entity: child,
                        activeFilePath: widget.activeFilePath,
                        onFileSelected: widget.onFileSelected,
                        onFileDeleted: widget.onFileDeleted,
                      );
                    }).toList(),
                  ),
          ),
        ],
      );
    }

    return item;
  }
}

class _RecentFilesSection extends StatefulWidget {
  final List<String> recentFiles;
  final String activePath;
  final ValueChanged<String> onFileSelected;

  const _RecentFilesSection({
    required this.recentFiles,
    required this.activePath,
    required this.onFileSelected,
  });

  @override
  State<_RecentFilesSection> createState() => _RecentFilesSectionState();
}

class _RecentFilesSectionState extends State<_RecentFilesSection> {
  bool _isExpanded = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () {
            setState(() {
              _isExpanded = !_isExpanded;
            });
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Row(
              children: [
                Icon(
                  _isExpanded ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_right,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 4),
                Text(
                  'RECENT FILES',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_isExpanded)
          ...widget.recentFiles.map((path) {
            final name = p.basename(path);
            final isSelected = widget.activePath == path;
            return InkWell(
              onTap: () => widget.onFileSelected(path),
              child: Container(
                color: isSelected ? theme.colorScheme.primary.withValues(alpha: 0.12) : null,
                padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 24.0),
                child: Row(
                  children: [
                    Icon(
                      Icons.description,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        name,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                          color: isSelected ? theme.colorScheme.primary : null,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
