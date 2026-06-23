import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class WorkspaceState {
  final String workspacePath;
  final List<FileSystemEntity> rootEntities;
  final List<String> recentFiles;

  WorkspaceState({
    required this.workspacePath,
    this.rootEntities = const [],
    this.recentFiles = const [],
  });

  WorkspaceState copyWith({
    String? workspacePath,
    List<FileSystemEntity>? rootEntities,
    List<String>? recentFiles,
  }) {
    return WorkspaceState(
      workspacePath: workspacePath ?? this.workspacePath,
      rootEntities: rootEntities ?? this.rootEntities,
      recentFiles: recentFiles ?? this.recentFiles,
    );
  }
}

class WorkspaceNotifier extends StateNotifier<WorkspaceState> {
  WorkspaceNotifier() : super(WorkspaceState(workspacePath: Directory.current.path)) {
    refreshWorkspace();
  }

  StreamSubscription<FileSystemEvent>? _watcherSubscription;

  void setWorkspace(String path) {
    if (path.isEmpty) return;
    _watcherSubscription?.cancel();

    state = state.copyWith(workspacePath: path);
    refreshWorkspace();

    try {
      final dir = Directory(path);
      _watcherSubscription = dir.watch().listen((event) {
        refreshWorkspace();
      });
    } catch (_) {
      // Watching not supported on some platforms/directories
    }
  }

  void refreshWorkspace() {
    try {
      final dir = Directory(state.workspacePath);
      if (dir.existsSync()) {
        final list = dir.listSync();
        list.sort((a, b) {
          final aIsDir = a is Directory;
          final bIsDir = b is Directory;
          if (aIsDir && !bIsDir) return -1;
          if (!aIsDir && bIsDir) return 1;
          return a.path.compareTo(b.path);
        });
        state = state.copyWith(rootEntities: list);
      }
    } catch (_) {
      state = state.copyWith(rootEntities: []);
    }
  }

  void addRecentFile(String path) {
    final currentRecent = List<String>.from(state.recentFiles);
    currentRecent.remove(path);
    currentRecent.insert(0, path);
    if (currentRecent.length > 5) {
      currentRecent.removeLast();
    }
    state = state.copyWith(recentFiles: currentRecent);
  }

  void removeRecentFile(String path) {
    final currentRecent = List<String>.from(state.recentFiles);
    if (currentRecent.remove(path)) {
      state = state.copyWith(recentFiles: currentRecent);
    }
  }

  Future<void> createNotebook(String name) async {
    final filename = name.endsWith('.dnb') ? name : '$name.dnb';
    final fullPath = '${state.workspacePath}${Platform.pathSeparator}$filename';
    
    final emptyNotebookJson = {
      "specVersion": "1.0.0",
      "metadata": {
        "title": name.replaceAll('.dnb', ''),
        "description": "Created in DartLab Explorer",
        "language": "dart"
      },
      "kernel": {
        "name": "dart",
        "displayName": "Dart JIT"
      },
      "cells": [
        {
          "id": "cell_1",
          "type": "code",
          "source": "print('Hello World');"
        }
      ]
    };

    final content = const JsonEncoder.withIndent('  ').convert(emptyNotebookJson);
    final file = File(fullPath);
    await file.writeAsString(content);
    
    refreshWorkspace();
  }

  Future<void> deleteFile(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    } else {
      final dir = Directory(path);
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    }
    removeRecentFile(path);
    refreshWorkspace();
  }

  @override
  void dispose() {
    _watcherSubscription?.cancel();
    super.dispose();
  }
}

final workspaceProvider = StateNotifierProvider<WorkspaceNotifier, WorkspaceState>((ref) {
  return WorkspaceNotifier();
});
