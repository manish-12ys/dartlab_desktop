import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import 'package:dartlab_desktop/core/theme/app_theme.dart';
import 'package:dartlab_desktop/main.dart';
import 'package:dartlab_desktop/app/shell_layout.dart';
import 'package:dartlab_desktop/features/editor/widgets/notebook_editor.dart';
import 'package:dartlab_desktop/features/notebook/models/notebook_model.dart';
import 'package:dartlab_desktop/features/notebook/providers/notebook_provider.dart';
import 'package:dartlab_desktop/features/variables/widgets/variable_explorer.dart';
import 'package:dartlab_desktop/features/outline/widgets/notebook_outline.dart';
import 'package:dartlab_desktop/features/search/widgets/notebook_search_panel.dart';
import 'package:dartlab_kernel/kernel/kernel.dart';

void main() {
  testWidgets('DartLab Shell Layout smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.runAsync(() async {
      await tester.pumpWidget(const ProviderScope(child: MyApp()));
      // Wait for async file load to complete on startup
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pump();

    // Verify workspace layout has loaded
    final expectedWorkspaceName = Directory.current.path
        .split(Platform.pathSeparator)
        .last
        .toUpperCase();
    expect(find.text('EXPLORER'), findsOneWidget);
    expect(find.text(expectedWorkspaceName), findsOneWidget);
    expect(find.text('Kernel: Dart JIT'), findsOneWidget);
    expect(find.textContaining('Welcome to DartLab!'), findsOneWidget);

    // Find settings tab and click it
    final settingsIcon = find.byTooltip('Settings');
    expect(settingsIcon, findsOneWidget);
    await tester.tap(settingsIcon);
    await tester.pumpAndSettle();

    // Verify settings panel is now showing
    expect(find.text('SETTINGS'), findsOneWidget);
    expect(find.text('Dark Theme'), findsOneWidget);
    expect(find.text('Kernel Executable Path'), findsOneWidget);
  });

  testWidgets('Notebook Editor Phase 3 - Markdown and Collapse tests', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const ProviderScope(child: MyApp()));
      // Wait for async file load to complete on startup
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pump();

    // 1. Verify that markdown cells are in preview mode by default (rendered via MarkdownBody)
    final firstCellKey = const ValueKey('cell_welcome_1');
    final firstCellFinder = find.byKey(firstCellKey);
    expect(firstCellFinder, findsOneWidget);

    // We should find MarkdownBody inside the first cell, but NO TextField
    expect(
      find.descendant(of: firstCellFinder, matching: find.byType(MarkdownBody)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: firstCellFinder, matching: find.byType(TextField)),
      findsNothing,
    );

    // 2. Toggle to edit mode using the header button "Edit Cell"
    final editButtonFinder = find.descendant(
      of: firstCellFinder,
      matching: find.byTooltip('Edit Cell'),
    );
    expect(editButtonFinder, findsOneWidget);
    await tester.tap(editButtonFinder);
    await tester.pumpAndSettle();

    // Now it should show TextField, but NO MarkdownBody
    expect(
      find.descendant(of: firstCellFinder, matching: find.byType(TextField)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: firstCellFinder, matching: find.byType(MarkdownBody)),
      findsNothing,
    );

    // 3. Toggle back to preview mode using the header button "Show Preview"
    final previewButtonFinder = find.descendant(
      of: firstCellFinder,
      matching: find.byTooltip('Show Preview'),
    );
    expect(previewButtonFinder, findsOneWidget);
    await tester.tap(previewButtonFinder);
    await tester.pumpAndSettle();

    // It should render MarkdownBody again
    expect(
      find.descendant(of: firstCellFinder, matching: find.byType(MarkdownBody)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: firstCellFinder, matching: find.byType(TextField)),
      findsNothing,
    );

    // 4. Double tap on the MarkdownBody to trigger edit mode
    final markdownFinder = find.descendant(
      of: firstCellFinder,
      matching: find.byType(MarkdownBody),
    );
    await tester.tap(markdownFinder);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(markdownFinder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: firstCellFinder, matching: find.byType(TextField)),
      findsOneWidget,
    );

    // Render it back using the check/render button in the left column
    final renderButtonFinder = find.descendant(
      of: firstCellFinder,
      matching: find.byTooltip('Render Markdown'),
    );
    expect(renderButtonFinder, findsOneWidget);
    await tester.tap(renderButtonFinder);
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: firstCellFinder, matching: find.byType(MarkdownBody)),
      findsOneWidget,
    );

    // 5. Expand / Collapse test
    // Find the Collapse Cell button
    final collapseButtonFinder = find.descendant(
      of: firstCellFinder,
      matching: find.byTooltip('Collapse Cell'),
    );
    expect(collapseButtonFinder, findsOneWidget);

    // Collapse the cell
    await tester.tap(collapseButtonFinder);
    await tester.pumpAndSettle();

    // The body (MarkdownBody) should now be hidden/collapsed
    expect(
      find.descendant(of: firstCellFinder, matching: find.byType(MarkdownBody)),
      findsNothing,
    );

    // The header tooltip should change to "Expand Cell"
    final expandButtonFinder = find.descendant(
      of: firstCellFinder,
      matching: find.byTooltip('Expand Cell'),
    );
    expect(expandButtonFinder, findsOneWidget);

    // Expand the cell back
    await tester.tap(expandButtonFinder);
    await tester.pumpAndSettle();

    // MarkdownBody should be visible again
    expect(
      find.descendant(of: firstCellFinder, matching: find.byType(MarkdownBody)),
      findsOneWidget,
    );
  });

  testWidgets(
    'Notebook Editor Phase 4 - Real Kernel execution and JIT statefulness test',
    (WidgetTester tester) async {
      // Build our app and trigger a frame.
      await tester.runAsync(() async {
        await tester.pumpWidget(const ProviderScope(child: MyApp()));
        // Wait for async file load to complete on startup
        await Future.delayed(const Duration(milliseconds: 300));
      });

      await tester.pump();

      // Verify first cell exists
      final firstCodeCellKey = const ValueKey('cell_welcome_2');
      expect(find.byKey(firstCodeCellKey), findsOneWidget);

      // 1. Run cell 1: var hello = 'Hello, DartLab!'; print(hello);
      await tester.runAsync(() async {
        final runButton1 = find.descendant(
          of: find.byKey(firstCodeCellKey),
          matching: find.byTooltip('Run Cell'),
        );
        expect(runButton1, findsOneWidget);
        await tester.tap(runButton1);

        // Wait for the async JIT execution of cell 1 to complete by polling
        bool finished1 = false;
        for (int i = 0; i < 40; i++) {
          // Poll up to 8 seconds (40 * 200ms)
          await Future.delayed(const Duration(milliseconds: 200));
          await tester.pump();

          final executingFinder = find.text('Running on JIT Kernel...');
          if (executingFinder.evaluate().isEmpty) {
            finished1 = true;
            break;
          }
        }
        expect(finished1, isTrue, reason: "Cell 1 execution timed out");
      });

      // Confirm execution succeeded and output is displayed
      expect(find.textContaining('Hello, DartLab!'), findsWidgets);

      // Scroll down to bring cell_welcome_4 into view
      final editorListFinder = find.descendant(
        of: find.byType(NotebookEditor),
        matching: find.byType(ListView),
      );
      await tester.drag(editorListFinder, const Offset(0, -600));
      await tester.pump(const Duration(seconds: 1));

      final secondCodeCellKey = const ValueKey('cell_welcome_4');
      expect(find.byKey(secondCodeCellKey), findsOneWidget);

      // 2. Run cell 2 statefully: print(hello.toUpperCase());
      await tester.runAsync(() async {
        final runButton2 = find.descendant(
          of: find.byKey(secondCodeCellKey),
          matching: find.byTooltip('Run Cell'),
        );
        expect(runButton2, findsOneWidget);
        await tester.tap(runButton2);

        // Wait for the async JIT execution of cell 2 to complete by polling
        bool finished2 = false;
        for (int i = 0; i < 30; i++) {
          // Poll up to 6 seconds (30 * 200ms)
          await Future.delayed(const Duration(milliseconds: 200));
          await tester.pump();

          final executingFinder = find.text('Running on JIT Kernel...');
          if (executingFinder.evaluate().isEmpty) {
            finished2 = true;
            break;
          }
        }
        expect(finished2, isTrue, reason: "Cell 2 execution timed out");
      });

      // Confirm that the 'hello' variable state persisted and it prints the upper case version
      expect(find.textContaining('HELLO, DARTLAB!'), findsWidgets);
    },
  );

  testWidgets(
    'Notebook Editor Phase 5 - Output rendering, execution times, and JSON formatting test',
    (WidgetTester tester) async {
      // Build our app and trigger a frame.
      await tester.runAsync(() async {
        await tester.pumpWidget(const ProviderScope(child: MyApp()));
        // Wait for async file load to complete on startup
        await Future.delayed(const Duration(milliseconds: 300));
      });

      await tester.pump();

      // Find the welcome notebook's first code cell (cell_welcome_2)
      final codeCellKey = const ValueKey('cell_welcome_2');
      expect(find.byKey(codeCellKey), findsOneWidget);

      // Update cell source directly via notifier to avoid CodeController simulation issues in tests
      final element = tester.element(find.byType(NotebookEditor));
      final container = ProviderScope.containerOf(element);
      final notifier = container.read(notebookProvider.notifier);
      notifier.updateCellSource(
        'cell_welcome_2',
        'print(\'{"status": "ok", "count": 42}\');',
      );
      await tester.pumpAndSettle();

      // Run the cell
      await tester.runAsync(() async {
        final runButton = find.descendant(
          of: find.byKey(codeCellKey),
          matching: find.byTooltip('Run Cell'),
        );
        expect(runButton, findsOneWidget);
        await tester.tap(runButton);

        // Wait for JIT execution to complete
        bool finished = false;
        for (int i = 0; i < 40; i++) {
          // Poll up to 8 seconds
          await Future.delayed(const Duration(milliseconds: 200));
          await tester.pump();

          final executingFinder = find.text('Running on JIT Kernel...');
          if (executingFinder.evaluate().isEmpty) {
            finished = true;
            break;
          }
        }
        expect(finished, isTrue, reason: "Cell execution timed out");
      });

      // Let the UI rebuild and update
      await tester.pumpAndSettle();

      // 1. Verify execution time text is displayed (e.g. "Took Xms")
      expect(find.textContaining('Took '), findsOneWidget);
      expect(find.textContaining('ms'), findsWidgets);

      // 2. Verify JSON auto-detection output rendering card
      expect(find.text('JSON Output'), findsOneWidget);

      // 3. Verify pretty-printed output contents
      // The pretty printed JSON should contain indented parts like `"status": "ok"`
      expect(
        find.descendant(
          of: find.byKey(codeCellKey),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is SelectableText &&
                widget.data != null &&
                widget.data!.contains('"status": "ok"'),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(codeCellKey),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is SelectableText &&
                widget.data != null &&
                widget.data!.contains('"count": 42'),
          ),
        ),
        findsOneWidget,
      );

      // 4. Verify that SelectableText is used for displaying the outputs instead of plain Text
      // Note: The "OUTPUT" header is standard Text, but the output content is SelectableText.
      final selectableTextFinder = find.descendant(
        of: find.byKey(codeCellKey),
        matching: find.byType(SelectableText),
      );
      expect(selectableTextFinder, findsAtLeastNWidgets(1));
    },
  );

  testWidgets('Notebook Editor - Custom main method execution test', (
    WidgetTester tester,
  ) async {
    // Build our app and trigger a frame.
    await tester.runAsync(() async {
      await tester.pumpWidget(const ProviderScope(child: MyApp()));
      // Wait for async file load to complete on startup
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pump();

    // Find the welcome notebook's first code cell (cell_welcome_2)
    final codeCellKey = const ValueKey('cell_welcome_2');
    expect(find.byKey(codeCellKey), findsOneWidget);

    // Enter a main method declaration into the cell text field
    final textFieldFinder = find.descendant(
      of: find.byKey(codeCellKey),
      matching: find.byType(TextField),
    );
    expect(textFieldFinder, findsOneWidget);

    // Tap to focus and enter text
    await tester.tap(textFieldFinder);
    await tester.pump();

    // We enter a main() function definition
    await tester.enterText(
      textFieldFinder,
      'void main() {\n  print("Executed from custom main method!");\n}',
    );
    await tester.pump();

    // Run the cell
    await tester.runAsync(() async {
      final runButton = find.descendant(
        of: find.byKey(codeCellKey),
        matching: find.byTooltip('Run Cell'),
      );
      expect(runButton, findsOneWidget);
      await tester.tap(runButton, warnIfMissed: false);

      // Wait for JIT execution to complete
      bool finished = false;
      for (int i = 0; i < 40; i++) {
        // Poll up to 8 seconds
        await Future.delayed(const Duration(milliseconds: 200));
        await tester.pump();

        final executingFinder = find.text('Running on JIT Kernel...');
        if (executingFinder.evaluate().isEmpty) {
          finished = true;
          break;
        }
      }
      expect(finished, isTrue, reason: "Cell execution timed out");
    });

    // Let the UI rebuild and update
    await tester.pumpAndSettle();

    // Verify that the custom main execution succeeded and output is displayed
    expect(
      find.textContaining('Executed from custom main method!'),
      findsWidgets,
    );
  });

  testWidgets('Notebook Editor - Connection disposed self-healing recovery test', (
    WidgetTester tester,
  ) async {
    // Build our app and trigger a frame.
    await tester.runAsync(() async {
      await tester.pumpWidget(const ProviderScope(child: MyApp()));
      // Wait for async file load to complete on startup
      await Future.delayed(const Duration(milliseconds: 300));
    });

    await tester.pump();

    // Verify first cell exists
    final firstCodeCellKey = const ValueKey('cell_welcome_2');
    expect(find.byKey(firstCodeCellKey), findsOneWidget);

    // 1. Run cell to ensure session is active
    await tester.runAsync(() async {
      final runButton = find.descendant(
        of: find.byKey(firstCodeCellKey),
        matching: find.byTooltip('Run Cell'),
      );
      expect(runButton, findsOneWidget);
      await tester.tap(runButton, warnIfMissed: false);

      // Wait for completion
      bool finished = false;
      for (int i = 0; i < 40; i++) {
        await Future.delayed(const Duration(milliseconds: 200));
        await tester.pump();

        final executingFinder = find.text('Running on JIT Kernel...');
        if (executingFinder.evaluate().isEmpty) {
          finished = true;
          break;
        }
      }
      expect(finished, isTrue);
    });

    // Let the UI rebuild and update
    await tester.pumpAndSettle();

    // 2. Kill the VM session manually to simulate a disposed connection
    final container = tester.element(find.byType(NotebookEditor));
    final containerRef = ProviderScope.containerOf(container);
    final notifier = containerRef.read(notebookProvider.notifier);

    // We shutdown the active session which disposes the WebSocket connection
    await tester.runAsync(() async {
      await notifier.restartKernel(); // Clears outputs and shuts down session
    });
    await tester.pumpAndSettle();

    // Now we enter a print statement and run it. Because the session was shutdown/disposed,
    // the self-healing mechanism should automatically re-establish the connection and execute correctly!
    // Now we enter a print statement and run it. Because the session was shutdown/disposed,
    // the self-healing mechanism should automatically re-establish the connection and execute correctly!
    notifier.updateCellSource(
      'cell_welcome_2',
      'print("Self-healing worked!");',
    );
    await tester.pumpAndSettle();

    // Run again
    await tester.runAsync(() async {
      final runButton = find.descendant(
        of: find.byKey(firstCodeCellKey),
        matching: find.byTooltip('Run Cell'),
      );
      expect(runButton, findsOneWidget);
      await tester.tap(runButton, warnIfMissed: false);

      // Wait for JIT execution to complete
      bool finished = false;
      for (int i = 0; i < 40; i++) {
        await Future.delayed(const Duration(milliseconds: 200));
        await tester.pump();

        final executingFinder = find.text('Running on JIT Kernel...');
        if (executingFinder.evaluate().isEmpty) {
          finished = true;
          break;
        }
      }
      expect(finished, isTrue);
    });

    await tester.pumpAndSettle();

    // Verify that the output is rendered successfully after self-healing reconnect
    expect(find.textContaining('Self-healing worked!'), findsWidgets);
  });

  testWidgets(
    'Notebook Editor Phase 6 - File Explorer live workspace, dialog, creation, deletion test',
    (WidgetTester tester) async {
      // 1. Setup temporary workspace directory with some files
      final projectDir = Directory.current.path;
      final tempWorkspace = Directory('$projectDir/test_workspace');
      if (tempWorkspace.existsSync()) {
        tempWorkspace.deleteSync(recursive: true);
      }
      tempWorkspace.createSync(recursive: true);

      final welcomeFile = File('${tempWorkspace.path}/welcome.dnb');
      final emptyNotebookJson = {
        "specVersion": "1.0.0",
        "metadata": {"title": "Welcome"},
        "kernel": {"name": "dart", "displayName": "Dart JIT"},
        "cells": [
          {"id": "cell_1", "type": "code", "source": "print('Welcome');"},
        ],
      };
      welcomeFile.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(emptyNotebookJson),
      );

      // 2. Build the app and let it load
      await tester.runAsync(() async {
        await tester.pumpWidget(const ProviderScope(child: MyApp()));
        await Future.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();

      // 3. Click the "Open Workspace Folder" button in FileExplorer
      final openFolderBtn = find.byTooltip('Open Workspace Folder');
      expect(openFolderBtn, findsOneWidget);
      await tester.tap(openFolderBtn);
      await tester.pumpAndSettle();

      // 4. Verify Open Folder dialog appears
      expect(find.text('Open Workspace Folder'), findsOneWidget);
      final pathField = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      expect(pathField, findsOneWidget);

      // 5. Enter the test workspace path
      await tester.enterText(pathField, tempWorkspace.path);
      await tester.pump();

      // 6. Tap "Open"
      final openSubmitBtn = find.widgetWithText(ElevatedButton, 'Open');
      expect(openSubmitBtn, findsOneWidget);
      await tester.tap(openSubmitBtn);
      await tester.pumpAndSettle();

      // 7. Verify File Explorer has updated to the new workspace name
      expect(find.text('TEST_WORKSPACE'), findsOneWidget);

      // 8. Verify welcome.dnb is listed in the dynamic tree
      final welcomeKey = ValueKey('${tempWorkspace.path}/welcome.dnb');
      expect(find.byKey(welcomeKey), findsOneWidget);

      // 9. Tap "New Notebook (.dnb)"
      final newNotebookBtn = find.byTooltip('New Notebook (.dnb)');
      expect(newNotebookBtn, findsOneWidget);
      await tester.tap(newNotebookBtn);
      await tester.pumpAndSettle();

      // 10. Verify Create New Notebook dialog appears
      expect(find.text('Create New Notebook'), findsOneWidget);
      final nameField = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      expect(nameField, findsOneWidget);

      // 11. Enter name and create
      await tester.enterText(nameField, 'test_notes.dnb');
      await tester.pump();
      final createSubmitBtn = find.widgetWithText(ElevatedButton, 'Create');
      expect(createSubmitBtn, findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(createSubmitBtn);
        await Future.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();

      // 12. Verify test_notes.dnb is listed
      final notesKey = ValueKey('${tempWorkspace.path}/test_notes.dnb');
      expect(find.byKey(notesKey), findsOneWidget);

      // 13. Delete test_notes.dnb by tapping the delete icon next to it
      final deleteIconBtn = find.descendant(
        of: find.byKey(notesKey),
        matching: find.byType(IconButton),
      );
      expect(deleteIconBtn, findsOneWidget);
      await tester.tap(deleteIconBtn);
      await tester.pumpAndSettle();

      // 14. Verify delete confirmation dialog appears
      expect(find.text('Delete Notebook'), findsOneWidget);
      final confirmDeleteBtn = find.widgetWithText(ElevatedButton, 'Delete');
      expect(confirmDeleteBtn, findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(confirmDeleteBtn);
        await Future.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();

      // 15. Verify test_notes.dnb is deleted and removed from the explorer tree
      expect(find.text('test_notes.dnb'), findsNothing);

      // 16. Clean up temporary directory
      if (tempWorkspace.existsSync()) {
        try {
          tempWorkspace.deleteSync(recursive: true);
        } catch (_) {}
      }
    },
  );

  testWidgets(
    'Variable Explorer shows Phase 7 empty states, filtering, and value expansion',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: VariableExplorer()),
          ),
        ),
      );

      expect(find.text('No notebook open'), findsOneWidget);
      expect(
        find.text('Open a notebook to inspect runtime values.'),
        findsOneWidget,
      );

      final element = tester.element(find.byType(VariableExplorer));
      final container = ProviderScope.containerOf(element);
      final notifier = container.read(notebookProvider.notifier);

      notifier.state = NotebookState(
        notebook: DnbNotebook(
          cells: [
            DnbCell(
              id: 'cell_1',
              type: 'code',
              source: 'final alpha = "beta value";',
              executionCount: 1,
            ),
          ],
        ),
        variables: [
          VariableInfo(
            name: 'zeta',
            type: 'String',
            value:
                'A very long preview value that should be expandable because it comfortably exceeds eighty characters in length.',
          ),
          VariableInfo(name: 'alpha', type: 'String', value: 'beta value'),
        ],
      );
      await tester.pumpAndSettle();

      expect(find.text('alpha'), findsOneWidget);
      expect(find.text('zeta'), findsOneWidget);
      expect(find.text('Show more'), findsOneWidget);

      final searchField = find.byType(TextField);
      await tester.enterText(searchField, 'beta value');
      await tester.pumpAndSettle();

      expect(find.text('alpha'), findsOneWidget);
      expect(find.text('zeta'), findsNothing);
      expect(find.byTooltip('Clear Variable Search'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear Variable Search'));
      await tester.pumpAndSettle();

      expect(find.text('alpha'), findsOneWidget);
      expect(find.text('zeta'), findsOneWidget);

      await tester.tap(find.textContaining('A very long preview value'));
      await tester.pumpAndSettle();

      expect(find.text('Show less'), findsOneWidget);

      await tester.enterText(searchField, 'missing variable');
      await tester.pumpAndSettle();

      expect(find.text('No matching variables'), findsOneWidget);
      expect(
        find.text('Try a different name, type, or value filter.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Notebook Editor Phase 7 - Variable Explorer live tracking, search, and refresh test',
    (WidgetTester tester) async {
      // 1. Create a fresh temp notebook with NO pre-saved outputs.
      //    Using welcome.dnb directly would pollute the test with pre-existing outputs
      //    making the JIT execution polling loop exit prematurely (cell shows old output,
      //    'Running on JIT Kernel...' never appears, loop exits on first poll).
      final projectDir = Directory.current.path;
      final tempNbDir = Directory('$projectDir/.test_temp_nb7');
      if (!tempNbDir.existsSync()) tempNbDir.createSync(recursive: true);
      final tempNbPath = '${tempNbDir.path}/phase7_test.dnb';
      final freshNb = {
        "specVersion": "1.0.0",
        "metadata": {"title": "Phase7 Test"},
        "kernel": {"name": "dart", "displayName": "Dart JIT"},
        "cells": [
          {"id": "p7_cell_1", "type": "code", "source": "print('ready');"},
        ],
      };
      File(
        tempNbPath,
      ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(freshNb));

      // 2. Build the app and trigger a frame.
      await tester.runAsync(() async {
        await tester.pumpWidget(const ProviderScope(child: MyApp()));
        await Future.delayed(const Duration(milliseconds: 300));
      });

      await tester.pump();
      await tester.pumpAndSettle();

      // 3. Open the clean temp notebook via the provider so there are no pre-saved outputs.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      );
      final notebookNotifier = container.read(notebookProvider.notifier);

      await tester.runAsync(() async {
        await notebookNotifier.openNotebook(tempNbPath);
        await Future.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();
      await tester.pumpAndSettle();

      // 4. Verify the clean notebook loaded (cell with 'ready' source)
      final cleanCellKey = const ValueKey('p7_cell_1');
      expect(find.byKey(cleanCellKey), findsOneWidget);

      // 5. Update the code cell source through the provider to avoid editor-widget coupling
      notebookNotifier.updateCellSource(
        'p7_cell_1',
        'int myAge = 25;\nString myName = "DartLab";\nprint(myAge);',
      );
      await tester.pump();

      // 6. Run the cell and wait for JIT execution to complete.
      await tester.runAsync(() async {
        await notebookNotifier.executeCell('p7_cell_1');
      });

      await tester.pump();
      await tester.pumpAndSettle();

      // 7. Switch to Variables panel and verify live variables appear
      await tester.tap(find.byTooltip('Variables'));
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.byType(VariableExplorer), findsOneWidget);

      // Verify variables are rendered with correct names and values.
      // Note: Dart VM returns internal type class names (e.g. _Smi for int,
      // _OneByteString for String), so we only assert on name/value not exact type.
      expect(find.text('myAge'), findsOneWidget);
      expect(find.text('25'), findsAtLeastNWidgets(1));

      expect(find.text('myName'), findsOneWidget);
      // Note: Dart VM valueAsString for String returns raw content without quotes
      expect(find.text('DartLab'), findsOneWidget);

      // The type column should show SOMETHING (any non-empty text near the variable name)
      final variableExplorerFinder = find.byType(VariableExplorer);
      expect(
        find.descendant(
          of: variableExplorerFinder,
          matching: find.byWidgetPredicate(
            (w) =>
                w is Text &&
                (w.data?.isNotEmpty ?? false) &&
                w.data != 'VARIABLES' &&
                w.data != 'Filter variables...' &&
                w.data != 'No matching variables' &&
                w.data != 'Run a code cell' &&
                w.data != 'myAge' &&
                w.data != 'myName' &&
                w.data != '25' &&
                w.data != '"DartLab"',
          ),
        ),
        findsWidgets, // At least one type text widget exists
      );

      // 8. Test search filtering: type "myName" in the filter input
      final searchField = find.descendant(
        of: find.byType(VariableExplorer),
        matching: find.byType(TextField),
      );
      expect(searchField, findsOneWidget);
      await tester.enterText(searchField, 'myName');
      await tester.pumpAndSettle();

      // myName should still be visible, myAge should be hidden
      expect(
        find.descendant(
          of: variableExplorerFinder,
          matching: find.byWidgetPredicate(
            (w) => w is Text && w.data == 'myName',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: variableExplorerFinder,
          matching: find.byWidgetPredicate(
            (w) => w is Text && w.data == 'myAge',
          ),
        ),
        findsNothing,
      );
      expect(find.byTooltip('Clear Variable Search'), findsOneWidget);

      // 9. Clear the filter search query
      await tester.tap(find.byTooltip('Clear Variable Search'));
      await tester.pumpAndSettle();
      expect(find.text('myAge'), findsOneWidget);
      expect(find.text('myName'), findsOneWidget);

      // 10. Test refresh button
      final refreshButton = find.descendant(
        of: find.byType(VariableExplorer),
        matching: find.byTooltip('Refresh Variables'),
      );
      expect(refreshButton, findsOneWidget);
      await tester.tap(refreshButton);
      await tester.pump();
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();

      // 11. Restart JIT kernel and verify variables list resets
      await tester.runAsync(() async {
        await notebookNotifier.restartKernel();
        await Future.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();

      // Variables list should be empty now
      expect(find.text('myAge'), findsNothing);
      expect(find.text('myName'), findsNothing);
      expect(find.text('Run a code cell'), findsOneWidget);
      expect(
        find.text('Execute a code cell to populate the variable explorer.'),
        findsOneWidget,
      );

      // 12. Cleanup temp notebook directory
      try {
        if (tempNbDir.existsSync()) tempNbDir.deleteSync(recursive: true);
      } catch (_) {}
    },
  );

  test('parseNotebookOutline utility test', () {
    final notebook = DnbNotebook(
      cells: [
        DnbCell(
          id: 'cell_1',
          type: 'markdown',
          source: '# Welcome\n## Getting Started\n### Nested Item\nNot a header',
        ),
        DnbCell(
          id: 'cell_2',
          type: 'code',
          source: 'print("hello");',
        ),
        DnbCell(
          id: 'cell_3',
          type: 'markdown',
          source: '# Summary\n###### Sub-Summary',
        ),
      ],
    );

    final headers = parseNotebookOutline(notebook);

    expect(headers.length, equals(5));
    expect(headers[0].title, equals('Welcome'));
    expect(headers[0].level, equals(1));
    expect(headers[0].cellId, equals('cell_1'));
    expect(headers[0].cellIndex, equals(0));

    expect(headers[1].title, equals('Getting Started'));
    expect(headers[1].level, equals(2));

    expect(headers[2].title, equals('Nested Item'));
    expect(headers[2].level, equals(3));

    expect(headers[3].title, equals('Summary'));
    expect(headers[3].level, equals(1));
    expect(headers[3].cellId, equals('cell_3'));
    expect(headers[3].cellIndex, equals(2));

    expect(headers[4].title, equals('Sub-Summary'));
    expect(headers[4].level, equals(6));
  });

  testWidgets('NotebookOutline renders headers and triggers jumpToCellProvider', (
    WidgetTester tester,
  ) async {
    final notebook = DnbNotebook(
      cells: [
        DnbCell(
          id: 'cell_1',
          type: 'markdown',
          source: '# Header 1\n## Header 2',
        ),
      ],
    );

    final container = ProviderContainer();
    container.read(notebookProvider.notifier).state = NotebookState(
      notebook: notebook,
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: NotebookOutline(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify headers are rendered
    expect(find.text('Header 1'), findsOneWidget);
    expect(find.text('Header 2'), findsOneWidget);

    // Verify tag icons are rendered
    expect(find.byIcon(Icons.tag), findsNWidgets(2));

    // Tap on Header 2 and verify jumpToCellProvider updates
    await tester.tap(find.text('Header 2'));
    await tester.pump();

    final jumpTarget = container.read(jumpToCellProvider);
    expect(jumpTarget, isNotNull);
    expect(jumpTarget!.cellId, equals('cell_1'));
    expect(jumpTarget.index, equals(0));
  });

  testWidgets('NotebookOutline renders empty state when no headers found', (
    WidgetTester tester,
  ) async {
    final notebook = DnbNotebook(
      cells: [
        DnbCell(
          id: 'cell_1',
          type: 'code',
          source: 'print(1);',
        ),
      ],
    );

    final container = ProviderContainer();
    container.read(notebookProvider.notifier).state = NotebookState(
      notebook: notebook,
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: NotebookOutline(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('No Headers Found'), findsOneWidget);
    expect(
      find.text('Add Markdown cells with # headings to generate an outline.'),
      findsOneWidget,
    );
  });

  test('searchNotebook utility scanner test', () {
    final notebook = DnbNotebook(
      cells: [
        DnbCell(
          id: 'cell_1',
          type: 'markdown',
          source: 'This is some text in markdown\nwith another line.',
        ),
        DnbCell(
          id: 'cell_2',
          type: 'code',
          source: 'void main() {\n  print("hello world");\n}',
        ),
      ],
    );

    // Case-insensitive search
    final results = searchNotebook(notebook, 'LINE');
    expect(results.length, equals(1));
    expect(results[0].cellId, equals('cell_1'));
    expect(results[0].cellIndex, equals(0));
    expect(results[0].lineIndex, equals(1));
    expect(results[0].lineContent, equals('with another line.'));
    expect(results[0].matchIndexInLine, equals(13));

    // Multiple occurrences search
    final helloResults = searchNotebook(notebook, 'o');
    // 'some', 'markdown', 'another', 'void', 'hello', 'world' -> 6 matches
    expect(helloResults.length, equals(6));
  });

  testWidgets('NotebookSearchPanel renders query matches and updates jumpToCellProvider', (
    WidgetTester tester,
  ) async {
    final notebook = DnbNotebook(
      cells: [
        DnbCell(
          id: 'cell_1',
          type: 'markdown',
          source: 'Header Match\nLine Match',
        ),
        DnbCell(
          id: 'cell_2',
          type: 'code',
          source: 'print("Code Match");',
        ),
      ],
    );

    final container = ProviderContainer();
    container.read(notebookProvider.notifier).state = NotebookState(
      notebook: notebook,
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: NotebookSearchPanel(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify initial empty state
    expect(find.text('Search Notebook'), findsOneWidget);
    expect(find.text('Type a query above to search for text across markdown and code cells.'), findsOneWidget);

    // Type query "Match" in the search field
    final searchField = find.byType(TextField);
    expect(searchField, findsOneWidget);
    await tester.enterText(searchField, 'Match');
    await tester.pump();
    await tester.pumpAndSettle();

    // Check query state updated
    expect(container.read(searchQueryProvider), equals('Match'));

    // Check results are rendered
    expect(find.text('3 results found'), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().contains('Header Match')),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().contains('Line Match')),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().contains('print("Code Match");')),
      findsOneWidget,
    );

    // Tap on the first result (Header Match) and verify jumpToCellProvider updates
    final matchFinder = find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().contains('Header Match'));
    await tester.tap(matchFinder);
    await tester.pump();

    final jumpTarget = container.read(jumpToCellProvider);
    expect(jumpTarget, isNotNull);
    expect(jumpTarget!.cellId, equals('cell_1'));
    expect(jumpTarget.index, equals(0));

    // Clear search query
    final clearBtn = find.byIcon(Icons.clear);
    expect(clearBtn, findsOneWidget);
    await tester.tap(clearBtn);
    await tester.pumpAndSettle();

    expect(container.read(searchQueryProvider), equals(''));
    expect(find.text('Search Notebook'), findsOneWidget);
  });

  testWidgets('Notebook Editor Phase 10 - Tabs, Shortcuts, and Rich Outputs tests', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    final welcomeNotebook = DnbNotebook(
      cells: [
        DnbCell(
          id: 'cell_1',
          type: 'markdown',
          source: '# Welcome\n\nTest content.',
        ),
      ],
    );

    final notesNotebook = DnbNotebook(
      cells: [
        DnbCell(
          id: 'cell_notes_1',
          type: 'code',
          source: 'print("Notes content");',
        ),
      ],
    );

    final initialState = NotebookState(
      tabs: [
        NotebookTab(filePath: 'welcome.dnb', notebook: welcomeNotebook),
        NotebookTab(filePath: 'notes.dnb', notebook: notesNotebook),
      ],
      activeTabPath: 'welcome.dnb',
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ShellLayout(),
        ),
      ),
    );

    final element = tester.element(find.byType(ShellLayout));
    final container = ProviderScope.containerOf(element);
    final notifier = container.read(notebookProvider.notifier);

    notifier.state = initialState;
    await tester.pumpAndSettle();

    // Verify Tab Bar renders both tabs and active tab welcome.dnb is highlighted
    final tabListBar = find.byKey(const ValueKey('notebook_tab_bar'));
    expect(tabListBar, findsOneWidget);
    
    final welcomeTabContainer = find.byKey(const ValueKey('tab_welcome.dnb'));
    final notesTabContainer = find.byKey(const ValueKey('tab_notes.dnb'));
    expect(welcomeTabContainer, findsOneWidget);
    expect(notesTabContainer, findsOneWidget);

    // Switch to notes.dnb tab by tapping it
    await tester.tap(notesTabContainer);
    await tester.pumpAndSettle();

    expect(container.read(notebookProvider).activeTabPath, equals('notes.dnb'));

    // Verify close tab works
    final closeWelcomeBtn = find.descendant(
      of: welcomeTabContainer,
      matching: find.byIcon(Icons.close),
    );
    expect(closeWelcomeBtn, findsOneWidget);
    await tester.tap(closeWelcomeBtn);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('tab_welcome.dnb')), findsNothing);
    expect(find.byKey(const ValueKey('tab_notes.dnb')), findsOneWidget);

    // Test Rich Outputs rendering: Base64 image, HTML Table, JSON list
    final cellWithImage = DnbCell(
      id: 'cell_image',
      type: 'code',
      source: 'print("image");',
      outputs: [
        DnbOutput(
          type: 'stdout',
          content: 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
        ),
      ],
    );

    final cellWithHtmlTable = DnbCell(
      id: 'cell_html_table',
      type: 'code',
      source: 'print("table");',
      outputs: [
        DnbOutput(
          type: 'stdout',
          content: '<table><tr><th>Name</th></tr><tr><td>Alice</td></tr></table>',
        ),
      ],
    );

    final cellWithJsonList = DnbCell(
      id: 'cell_json_list',
      type: 'code',
      source: 'print("json");',
      outputs: [
        DnbOutput(
          type: 'stdout',
          content: '[{"User": "Alice", "Role": "Admin"}]',
        ),
      ],
    );

    final richState = NotebookState(
      tabs: [
        NotebookTab(
          filePath: 'rich.dnb',
          notebook: DnbNotebook(
            cells: [cellWithImage, cellWithHtmlTable, cellWithJsonList],
          ),
        ),
      ],
      activeTabPath: 'rich.dnb',
    );

    notifier.state = richState;
    await tester.pumpAndSettle();

    // Verify Image.memory is rendered for base64
    expect(find.byType(Image), findsOneWidget);

    // Verify MarkdownBody is rendered for HTML table and JSON list
    expect(find.byType(MarkdownBody), findsAtLeastNWidgets(2));

    // Verifying content within parsed table
    expect(find.textContaining('Alice'), findsAtLeastNWidgets(2));
    expect(find.textContaining('Role'), findsOneWidget);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('Notebook Editor Keyboard shortcuts test', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MyApp(),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();

      // Press Ctrl + N to trigger NewNotebookIntent
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });

    // Verify a new tab "untitled_" is created/opened
    expect(find.textContaining('untitled_'), findsAtLeastNWidgets(1));
  });
}
