import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../notebook/providers/notebook_provider.dart';

class VariableExplorer extends ConsumerStatefulWidget {
  const VariableExplorer({super.key});

  @override
  ConsumerState<VariableExplorer> createState() => _VariableExplorerState();
}

class _VariableExplorerState extends ConsumerState<VariableExplorer> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _expandedVariables = <String>{};
  String _searchQuery = '';
  bool _isRefreshing = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    setState(() {
      _isRefreshing = true;
    });
    try {
      await ref.read(notebookProvider.notifier).refreshVariables();
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final notebookState = ref.watch(notebookProvider);
    final variables = [...notebookState.variables]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final trimmedQuery = _searchQuery.trim().toLowerCase();
    final hasExecutedCodeCell =
        notebookState.notebook?.cells.any(
          (cell) => cell.type == 'code' && cell.executionCount != null,
        ) ??
        false;
    final canRefresh = hasExecutedCodeCell || variables.isNotEmpty;

    final filteredVariables = variables.where((v) {
      final name = v.name.toLowerCase();
      final type = v.type.toLowerCase();
      final value = v.value.toLowerCase();
      return name.contains(trimmedQuery) ||
          type.contains(trimmedQuery) ||
          value.contains(trimmedQuery);
    }).toList();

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
                Expanded(
                  child: Text(
                    'VARIABLES',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _VariableCountBadge(count: filteredVariables.length),
                    const SizedBox(width: 8),
                    _isRefreshing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : IconButton(
                            icon: const Icon(Icons.refresh, size: 16),
                            tooltip: 'Refresh Variables',
                            onPressed: canRefresh ? _handleRefresh : null,
                            constraints: const BoxConstraints(),
                            padding: EdgeInsets.zero,
                            color: theme.iconTheme.color,
                          ),
                  ],
                ),
              ],
            ),
          ),
          // Search Input
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: TextField(
              controller: _searchController,
              onChanged: (val) {
                setState(() {
                  _searchQuery = val;
                });
              },
              decoration: InputDecoration(
                hintText: 'Filter variables...',
                prefixIcon: const Icon(Icons.search, size: 16),
                suffixIcon: trimmedQuery.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close, size: 16),
                        tooltip: 'Clear Variable Search',
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _searchQuery = '';
                          });
                        },
                      ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: isDark
                        ? const Color(0xFF334155)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: isDark
                        ? const Color(0xFF334155)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
              ),
              style: theme.textTheme.bodyMedium,
            ),
          ),
          const SizedBox(height: 12),
          const Divider(),
          // Variables List
          Expanded(
            child: filteredVariables.isEmpty
                ? _VariableEmptyState(
                    icon: trimmedQuery.isNotEmpty
                        ? Icons.search_off_outlined
                        : notebookState.notebook == null
                        ? Icons.note_alt_outlined
                        : hasExecutedCodeCell
                        ? Icons.data_object_outlined
                        : Icons.play_circle_outline,
                    title: trimmedQuery.isNotEmpty
                        ? 'No matching variables'
                        : notebookState.notebook == null
                        ? 'No notebook open'
                        : hasExecutedCodeCell
                        ? 'No variables in scope'
                        : 'Run a code cell',
                    message: trimmedQuery.isNotEmpty
                        ? 'Try a different name, type, or value filter.'
                        : notebookState.notebook == null
                        ? 'Open a notebook to inspect runtime values.'
                        : hasExecutedCodeCell
                        ? 'The kernel is running, but there are no live variables to show.'
                        : 'Execute a code cell to populate the variable explorer.',
                  )
                : ListView.builder(
                    itemCount: filteredVariables.length,
                    itemBuilder: (context, index) {
                      final variable = filteredVariables[index];
                      final variableKey = '${variable.name}:${variable.type}';
                      final isExpanded = _expandedVariables.contains(
                        variableKey,
                      );
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16.0,
                          vertical: 10.0,
                        ),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFF1F5F9),
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Flexible(
                                  child: Text(
                                    variable.name,
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      fontFamily: 'monospace',
                                      fontWeight: FontWeight.w600,
                                      color: theme.colorScheme.primary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Align(
                                    alignment: Alignment.topRight,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.secondary
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        child: Text(
                                          variable.type,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                                fontFamily: 'monospace',
                                                fontSize: 12,
                                                color:
                                                    theme.colorScheme.secondary,
                                              ),
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.end,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  if (isExpanded) {
                                    _expandedVariables.remove(variableKey);
                                  } else {
                                    _expandedVariables.add(variableKey);
                                  }
                                });
                              },
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    variable.value,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontFamily: 'monospace',
                                      fontSize: 13,
                                    ),
                                    maxLines: isExpanded ? null : 2,
                                    overflow: isExpanded
                                        ? TextOverflow.visible
                                        : TextOverflow.ellipsis,
                                  ),
                                  if (variable.value.length > 80 ||
                                      variable.value.contains('\n')) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      isExpanded ? 'Show less' : 'Show more',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme.colorScheme.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _VariableCountBadge extends StatelessWidget {
  const _VariableCountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          '$count',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _VariableEmptyState extends StatelessWidget {
  const _VariableEmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 24, color: theme.disabledColor),
            const SizedBox(height: 10),
            Text(
              title,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.disabledColor,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.disabledColor,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
