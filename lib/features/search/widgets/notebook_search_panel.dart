import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../notebook/providers/notebook_provider.dart';

class NotebookSearchPanel extends ConsumerStatefulWidget {
  const NotebookSearchPanel({super.key});

  @override
  ConsumerState<NotebookSearchPanel> createState() => _NotebookSearchPanelState();
}

class _NotebookSearchPanelState extends ConsumerState<NotebookSearchPanel> {
  late TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    final initialQuery = ref.read(searchQueryProvider);
    _searchController = TextEditingController(text: initialQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final notebookState = ref.watch(notebookProvider);
    final query = ref.watch(searchQueryProvider);
    final results = searchNotebook(notebookState.notebook, query);

    final panelBgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    return Container(
      width: 250,
      decoration: BoxDecoration(
        color: panelBgColor,
        border: Border(
          right: BorderSide(color: borderColor, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header title
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              'SEARCH',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ),
          // Search input field
          Padding(
            padding: const EdgeInsets.only(left: 16.0, right: 16.0, bottom: 12.0),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                ref.read(searchQueryProvider.notifier).state = value;
              },
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Search markdown or code...',
                prefixIcon: const Icon(Icons.search, size: 16),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 14),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(searchQueryProvider.notifier).state = '';
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                isDense: true,
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          const Divider(height: 1),
          // Search results
          Expanded(
            child: query.isEmpty
                ? _buildEmptyState(theme, Icons.search, 'Search Notebook', 'Type a query above to search for text across markdown and code cells.')
                : results.isEmpty
                    ? _buildEmptyState(theme, Icons.search_off, 'No Results Found', 'No matches found in any code or markdown cells for "$query".')
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Text(
                              '${results.length} results found',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.disabledColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Expanded(
                            child: ListView.builder(
                              itemCount: results.length,
                              itemBuilder: (context, index) {
                                final item = results[index];
                                final isMarkdown = item.cellType == 'markdown';

                                return InkWell(
                                  onTap: () {
                                    ref.read(jumpToCellProvider.notifier).state = JumpTarget(
                                      item.cellId,
                                      item.cellIndex,
                                      DateTime.now(),
                                    );
                                  },
                                  hoverColor: theme.colorScheme.primary.withValues(alpha: 0.05),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        // Cell Type and Line Metadata
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                              decoration: BoxDecoration(
                                                color: isMarkdown
                                                    ? theme.colorScheme.secondary.withValues(alpha: 0.1)
                                                    : theme.colorScheme.primary.withValues(alpha: 0.1),
                                                borderRadius: BorderRadius.circular(3),
                                              ),
                                              child: Text(
                                                isMarkdown ? 'MARKDOWN' : 'DART',
                                                style: TextStyle(
                                                  fontSize: 8,
                                                  fontWeight: FontWeight.bold,
                                                  color: isMarkdown
                                                      ? theme.colorScheme.secondary
                                                      : theme.colorScheme.primary,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                'Cell ${item.cellIndex + 1} • Line ${item.lineIndex + 1}',
                                                style: theme.textTheme.bodySmall?.copyWith(
                                                  fontSize: 10,
                                                  color: theme.disabledColor,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        // Content snippet with highlighted match
                                        _buildSnippet(
                                          item,
                                          theme.textTheme.bodyMedium?.copyWith(
                                            fontFamily: 'monospace',
                                            fontSize: 12,
                                          ) ?? const TextStyle(fontFamily: 'monospace', fontSize: 12),
                                          TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: theme.colorScheme.primary,
                                            backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.15),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildSnippet(SearchResultItem item, TextStyle defaultStyle, TextStyle matchStyle) {
    final line = item.lineContent;
    final index = item.matchIndexInLine;
    final len = item.query.length;

    if (index < 0 || index >= line.length || index + len > line.length) {
      return Text(line, style: defaultStyle, maxLines: 1, overflow: TextOverflow.ellipsis);
    }

    final preText = line.substring(0, index);
    final matchText = line.substring(index, index + len);
    final postText = line.substring(index + len);

    return RichText(
      text: TextSpan(
        style: defaultStyle,
        children: [
          TextSpan(text: preText),
          TextSpan(text: matchText, style: matchStyle),
          TextSpan(text: postText),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildEmptyState(ThemeData theme, IconData icon, String title, String description) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 48,
              color: theme.disabledColor.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.disabledColor,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              description,
              style: theme.textTheme.bodySmall?.copyWith(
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
