import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/settings/providers/settings_provider.dart';

class SidebarWidget extends ConsumerWidget {
  const SidebarWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final stripeBgColor = isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFFFF);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    return Container(
      width: 56,
      decoration: BoxDecoration(
        color: stripeBgColor,
        border: Border(
          right: BorderSide(color: borderColor, width: 1),
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          // Top Navigation Icons
          _SidebarIcon(
            icon: Icons.folder_open_outlined,
            activeIcon: Icons.folder,
            label: 'Explorer',
            isSelected: settings.showSidebar && settings.activeSidebarTab == 'explorer',
            onTap: () => notifier.toggleSidebarTab('explorer'),
          ),
          _SidebarIcon(
            icon: Icons.search_outlined,
            activeIcon: Icons.search,
            label: 'Search',
            isSelected: settings.showSidebar && settings.activeSidebarTab == 'search',
            onTap: () => notifier.toggleSidebarTab('search'),
          ),
          _SidebarIcon(
            icon: Icons.bar_chart_outlined,
            activeIcon: Icons.bar_chart,
            label: 'Variables',
            isSelected: settings.showSidebar && settings.activeSidebarTab == 'variables',
            onTap: () => notifier.toggleSidebarTab('variables'),
          ),
          _SidebarIcon(
            icon: Icons.toc_outlined,
            activeIcon: Icons.toc,
            label: 'Outline',
            isSelected: settings.showSidebar && settings.activeSidebarTab == 'outline',
            onTap: () => notifier.toggleSidebarTab('outline'),
          ),
          const Spacer(),
          // Settings Icon at Bottom
          _SidebarIcon(
            icon: Icons.settings_outlined,
            activeIcon: Icons.settings,
            label: 'Settings',
            isSelected: settings.showSidebar && settings.activeSidebarTab == 'settings',
            onTap: () => notifier.toggleSidebarTab('settings'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _SidebarIcon extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _SidebarIcon({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isSelected ? theme.colorScheme.primary : theme.iconTheme.color;

    return Tooltip(
      message: label,
      preferBelow: false,
      child: AspectRatio(
        aspectRatio: 1,
        child: InkWell(
          onTap: onTap,
          hoverColor: theme.colorScheme.primary.withValues(alpha: 0.08),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Indicator line on the left
              if (isSelected)
                Positioned(
                  left: 0,
                  top: 12,
                  bottom: 12,
                  width: 3,
                  child: Container(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      borderRadius: const BorderRadius.only(
                        topRight: Radius.circular(2),
                        bottomRight: Radius.circular(2),
                      ),
                    ),
                  ),
                ),
              Icon(
                isSelected ? activeIcon : icon,
                color: color,
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
