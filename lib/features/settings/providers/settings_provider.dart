import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppSettings {
  final ThemeMode themeMode;
  final bool autoSave;
  final bool showSidebar;
  final String activeSidebarTab; // 'explorer', 'search', 'variables', 'outline', 'settings'
  final String kernelPath;

  const AppSettings({
    required this.themeMode,
    required this.autoSave,
    required this.showSidebar,
    required this.activeSidebarTab,
    required this.kernelPath,
  });

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? autoSave,
    bool? showSidebar,
    String? activeSidebarTab,
    String? kernelPath,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      autoSave: autoSave ?? this.autoSave,
      showSidebar: showSidebar ?? this.showSidebar,
      activeSidebarTab: activeSidebarTab ?? this.activeSidebarTab,
      kernelPath: kernelPath ?? this.kernelPath,
    );
  }
}

class AppSettingsNotifier extends StateNotifier<AppSettings> {
  AppSettingsNotifier()
      : super(const AppSettings(
          themeMode: ThemeMode.dark, // Start in dark mode by default for premium aesthetics
          autoSave: true,
          showSidebar: true,
          activeSidebarTab: 'explorer',
          kernelPath: '',
        ));

  void setThemeMode(ThemeMode mode) {
    state = state.copyWith(themeMode: mode);
  }

  void toggleTheme() {
    state = state.copyWith(
      themeMode: state.themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  void toggleSidebar() {
    state = state.copyWith(showSidebar: !state.showSidebar);
  }

  void setSidebar(bool show) {
    state = state.copyWith(showSidebar: show);
  }

  void setSidebarTab(String tab) {
    state = state.copyWith(activeSidebarTab: tab, showSidebar: true);
  }

  void toggleSidebarTab(String tab) {
    if (state.showSidebar && state.activeSidebarTab == tab) {
      state = state.copyWith(showSidebar: false);
    } else {
      state = state.copyWith(activeSidebarTab: tab, showSidebar: true);
    }
  }

  void setAutoSave(bool value) {
    state = state.copyWith(autoSave: value);
  }

  void setKernelPath(String path) {
    state = state.copyWith(kernelPath: path);
  }
}

final settingsProvider = StateNotifierProvider<AppSettingsNotifier, AppSettings>((ref) {
  return AppSettingsNotifier();
});
