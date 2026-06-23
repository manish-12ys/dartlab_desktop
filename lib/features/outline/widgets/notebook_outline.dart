import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../notebook/providers/notebook_provider.dart';

class NotebookOutline extends ConsumerWidget {
  const NotebookOutline({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final notebookState = ref.watch(notebookProvider);
    final headers = parseNotebookOutline(notebookState.notebook);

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
            child: Text(
              'OUTLINE',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ),
          const Divider(height: 1),
          // Outline List
          Expanded(
            child: headers.isEmpty
                ? _buildEmptyState(theme)
                : ListView.builder(
                    itemCount: headers.length,
                    itemBuilder: (context, index) {
                      final item = headers[index];
                      final level = item.level;
                      final title = item.title;

                      // Adjust indentation and styling based on header level
                      final leftPadding = (level - 1) * 12.0 + 16.0;
                      final textStyle = level == 1
                          ? theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold)
                          : level == 2
                              ? theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)
                              : theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                                );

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
                          padding: EdgeInsets.only(
                            left: leftPadding,
                            right: 16.0,
                            top: 8.0,
                            bottom: 8.0,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.tag,
                                size: 14 - (level - 1).clamp(0, 4) * 2.0,
                                color: theme.colorScheme.primary.withValues(alpha: 0.6),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  title,
                                  style: textStyle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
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
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.toc_outlined,
              size: 48,
              color: theme.disabledColor.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'No Headers Found',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.disabledColor,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Add Markdown cells with # headings to generate an outline.',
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
