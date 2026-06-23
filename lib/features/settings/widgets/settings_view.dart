import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/settings_provider.dart';

class SettingsView extends ConsumerWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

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
              'SETTINGS',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ),
          const Divider(),
          // Settings Options
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                // Theme Toggle
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Dark Theme', style: theme.textTheme.bodyMedium),
                    Switch(
                      value: settings.themeMode == ThemeMode.dark,
                      onChanged: (val) => notifier.toggleTheme(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Auto-save Toggle
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Auto-Save', style: theme.textTheme.bodyMedium),
                    Switch(
                      value: settings.autoSave,
                      onChanged: (val) => notifier.setAutoSave(val),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // Kernel Path Title
                Text(
                  'Kernel Executable Path',
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                // Kernel Path input
                TextField(
                  controller: TextEditingController(text: settings.kernelPath)
                    ..selection = TextSelection.fromPosition(
                        TextPosition(offset: settings.kernelPath.length)),
                  onChanged: (val) => notifier.setKernelPath(val),
                  decoration: InputDecoration(
                    hintText: 'e.g. /usr/bin/dart',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 16),
                // About Section
                Text(
                  'About DartLab',
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  'Version: 1.0.0\n'
                  'A local-first, interactive notebook environment for Dart.',
                  style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
