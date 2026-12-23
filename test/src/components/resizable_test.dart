import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/resizable.dart';
import 'package:shadcn_ui/src/raw_components/focusable.dart';

class _ObservedDividerFocus extends FocusNode {
  FocusOnKeyEventCallback? installed;
  final results = <KeyEventResult>[];

  // Observe the callback Focus installs, before any ancestor can handle the key.
  @override
  set onKeyEvent(FocusOnKeyEventCallback? handler) {
    installed = handler;
    super.onKeyEvent = handler == null
        ? null
        : (node, event) {
            final result = handler(node, event);
            results.add(result);
            return result;
          };
  }
}

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  group('ShadResizableController.resize', () {
    ShadResizableController buildController({
      required List<double> sizes,
      double totalWidth = 100,
      double minSize = 0,
    }) {
      final controller = ShadResizableController();
      for (var i = 0; i < sizes.length; i++) {
        controller.registerPanel(
          ShadPanelInfo(
            id: i,
            defaultSize: sizes[i],
            minSize: minSize,
            maxSize: 1,
          ),
        );
      }
      controller.totalAvailableWidth = totalWidth;
      return controller;
    }

    test(
      'forward drag: trailing panel collapses, leading pivot grows into next '
      'trailing panel',
      () {
        // 3 panels: 0.40, 0.30, 0.30 (totalWidth=200)
        // Drag divider 0|1 by 90px right → delta = 90/200 = 0.45
        // Leading pivot (0) grows, trailing panels shrink.
        final controller = buildController(
          sizes: [0.40, 0.30, 0.30],
          totalWidth: 200,
        );
        final initialLayout = [0.40, 0.30, 0.30];

        final result = controller.resize(
          delta: 0.45, // 90px / 200px
          initialLayout: initialLayout,
          pivotIndices: [0, 1],
        );

        expect(result, ShadResizeResult.success);
        expect(controller.getPanelInfo(0).size, closeTo(0.85, 1e-5));
        expect(controller.getPanelInfo(1).size, closeTo(0.00, 1e-5));
        expect(controller.getPanelInfo(2).size, closeTo(0.15, 1e-5));
      },
    );

    test('backward drag: leading panel collapses, trailing pivot grows, '
        'no further cascade when no more leading panels', () {
      // 3 panels: 0.25, 0.50, 0.25, totalWidth=100
      // Drag divider 0|1 left 30px → delta = -0.30
      // Trailing pivot (1) grows, leading panels shrink.
      final controller = buildController(sizes: [0.25, 0.50, 0.25]);
      final initialLayout = [0.25, 0.50, 0.25];

      final result = controller.resize(
        delta: -0.30,
        initialLayout: initialLayout,
        pivotIndices: [0, 1],
      );

      expect(result, ShadResizeResult.failedLeading);
      expect(controller.getPanelInfo(0).size, closeTo(0.00, 1e-5));
      expect(controller.getPanelInfo(1).size, closeTo(0.75, 1e-5));
      expect(controller.getPanelInfo(2).size, closeTo(0.25, 1e-5));
    });

    test('forward drag: trailing collapses, no further cascade when no more '
        'trailing panels', () {
      // 3 panels: 0.25, 0.50, 0.25, totalWidth=100
      // Drag divider 1|2 right 30px → delta = 0.30
      final controller = buildController(sizes: [0.25, 0.50, 0.25]);
      final initialLayout = [0.25, 0.50, 0.25];

      final result = controller.resize(
        delta: 0.30,
        initialLayout: initialLayout,
        pivotIndices: [1, 2],
      );

      expect(result, ShadResizeResult.failedTrailing);
      expect(controller.getPanelInfo(0).size, closeTo(0.25, 1e-5));
      expect(controller.getPanelInfo(1).size, closeTo(0.75, 1e-5));
      expect(controller.getPanelInfo(2).size, closeTo(0.00, 1e-5));
    });

    test('cascade stops when all panels in direction are fully collapsed', () {
      // 2 panels: 0.25, 0.75, totalWidth=100
      // Drag divider 0|1 left 50px → delta = -0.50
      final controller = buildController(sizes: [0.25, 0.75]);
      final initialLayout = [0.25, 0.75];

      final result = controller.resize(
        delta: -0.50,
        initialLayout: initialLayout,
        pivotIndices: [0, 1],
      );

      expect(result, ShadResizeResult.failedLeading);
      expect(controller.getPanelInfo(0).size, closeTo(0.0, 1e-5));
      expect(controller.getPanelInfo(1).size, closeTo(1.0, 1e-5));
    });

    test('no-op delta returns initial layout unchanged', () {
      final controller = buildController(sizes: [0.50, 0.50]);
      final initialLayout = [0.50, 0.50];

      final result = controller.resize(
        delta: 0,
        initialLayout: initialLayout,
        pivotIndices: [0, 1],
      );

      expect(result, ShadResizeResult.success);
      expect(controller.getPanelInfo(0).size, closeTo(0.50, 1e-5));
      expect(controller.getPanelInfo(1).size, closeTo(0.50, 1e-5));
    });

    test('drag reversal returns to original layout', () {
      final controller = buildController(sizes: [0.50, 0.50]);
      final initialLayout = [0.50, 0.50];

      // Drag forward
      controller.resize(
        delta: 0.20,
        initialLayout: initialLayout,
        pivotIndices: [0, 1],
      );
      expect(controller.getPanelInfo(0).size, closeTo(0.70, 1e-5));
      expect(controller.getPanelInfo(1).size, closeTo(0.30, 1e-5));

      // Drag back to origin (using same initialLayout, delta=0)
      controller.resize(
        delta: 0,
        initialLayout: initialLayout,
        pivotIndices: [0, 1],
      );
      expect(controller.getPanelInfo(0).size, closeTo(0.50, 1e-5));
      expect(controller.getPanelInfo(1).size, closeTo(0.50, 1e-5));
    });

    test('max delta capping: delta exceeding available space is capped', () {
      // 2 panels: 0.50, 0.50, totalWidth=100
      // Delta of 0.80 exceeds what trailing panel can give (0.50).
      final controller = buildController(sizes: [0.50, 0.50]);
      final initialLayout = [0.50, 0.50];

      final result = controller.resize(
        delta: 0.80,
        initialLayout: initialLayout,
        pivotIndices: [0, 1],
      );

      expect(result, ShadResizeResult.failedTrailing);
      expect(controller.getPanelInfo(0).size, closeTo(1.0, 1e-5));
      expect(controller.getPanelInfo(1).size, closeTo(0.0, 1e-5));
    });

    test('respects minSize constraints on trailing panels', () {
      final controller = ShadResizableController();
      controller.registerPanel(
        ShadPanelInfo(id: 0, defaultSize: 0.50, maxSize: 1),
      );
      controller.registerPanel(
        ShadPanelInfo(id: 1, defaultSize: 0.50, minSize: 0.20, maxSize: 1),
      );
      controller.totalAvailableWidth = 100;
      final initialLayout = [0.50, 0.50];

      final result = controller.resize(
        delta: 0.40,
        initialLayout: initialLayout,
        pivotIndices: [0, 1],
      );

      expect(result, ShadResizeResult.failedTrailing);
      expect(controller.getPanelInfo(0).size, closeTo(0.80, 1e-5));
      expect(controller.getPanelInfo(1).size, closeTo(0.20, 1e-5));
    });

    test('respects maxSize constraints on leading pivot', () {
      final controller = ShadResizableController();
      controller.registerPanel(
        ShadPanelInfo(id: 0, defaultSize: 0.50, maxSize: 0.60),
      );
      controller.registerPanel(
        ShadPanelInfo(id: 1, defaultSize: 0.50, maxSize: 1),
      );
      controller.totalAvailableWidth = 100;
      final initialLayout = [0.50, 0.50];

      final result = controller.resize(
        delta: 0.30,
        initialLayout: initialLayout,
        pivotIndices: [0, 1],
      );

      // Leading pivot can only grow to 0.60, so only 0.10 consumed.
      expect(result, ShadResizeResult.failedTrailing);
      expect(controller.getPanelInfo(0).size, closeTo(0.60, 1e-5));
      expect(controller.getPanelInfo(1).size, closeTo(0.40, 1e-5));
    });

    test('Phase 3 overflow: pivot at max cascades to adjacent panels', () {
      // 3 panels, leading pivot maxSize=0.40
      final controller = ShadResizableController();
      controller.registerPanel(
        ShadPanelInfo(id: 0, defaultSize: 0.20, maxSize: 1),
      );
      controller.registerPanel(
        ShadPanelInfo(id: 1, defaultSize: 0.40, maxSize: 0.40),
      );
      controller.registerPanel(
        ShadPanelInfo(id: 2, defaultSize: 0.40, maxSize: 1),
      );
      controller.totalAvailableWidth = 100;
      final initialLayout = [0.20, 0.40, 0.40];

      // Drag divider 1|2 right by 0.30 → pivot(1) already at max 0.40.
      // Phase 2 grows pivot by 0.0, overflow 0.30 cascades to panel 0.
      final result = controller.resize(
        delta: 0.30,
        initialLayout: initialLayout,
        pivotIndices: [1, 2],
      );

      expect(result, ShadResizeResult.success);
      expect(controller.getPanelInfo(0).size, closeTo(0.50, 1e-5));
      expect(controller.getPanelInfo(1).size, closeTo(0.40, 1e-5));
      expect(controller.getPanelInfo(2).size, closeTo(0.10, 1e-5));
    });

    test('all panels at minSize: backward drag is a no-op', () {
      final controller = ShadResizableController();
      controller.registerPanel(
        ShadPanelInfo(id: 0, defaultSize: 0.20, minSize: 0.20, maxSize: 1),
      );
      controller.registerPanel(
        ShadPanelInfo(id: 1, defaultSize: 0.80, maxSize: 1),
      );
      controller.totalAvailableWidth = 100;
      final initialLayout = [0.20, 0.80];

      final result = controller.resize(
        delta: -0.10,
        initialLayout: initialLayout,
        pivotIndices: [0, 1],
      );

      // Panel 0 can't shrink below 0.20, so nothing happens.
      expect(result, ShadResizeResult.failedLeading);
      expect(controller.getPanelInfo(0).size, closeTo(0.20, 1e-5));
      expect(controller.getPanelInfo(1).size, closeTo(0.80, 1e-5));
    });
  });

  group('keyboard divider', () {
    Finder divider(String id) => find.bySemanticsIdentifier(id);
    Finder pane(int id) => find.byKey(ValueKey('pane-$id'));

    FocusNode receiver(WidgetTester tester, String id) {
      final element = tester.element(divider(id));
      final dedicated = element.findAncestorWidgetOfExactType<ShadFocusable>()!;
      final focus = element.findAncestorWidgetOfExactType<Focus>()!;
      final node = Focus.maybeOf(element, createDependency: false)!;
      expect(node, same(dedicated.focusNode));
      expect(node, same(focus.focusNode));
      expect(node.context!.mounted, isTrue);
      expect(node.onKeyEvent, isNotNull);
      final installed = node is _ObservedDividerFocus
          ? node.installed
          : node.onKeyEvent;
      expect(installed, same(dedicated.onKeyEvent));
      expect(installed, same(focus.onKeyEvent));
      final gesture = find.descendant(
        of: divider(id),
        matching: find.byType(GestureDetector),
      );
      expect(tester.getRect(divider(id)), tester.getRect(gesture));
      expect(tester.getSemantics(divider(id)).isPartOfNodeMerging, isFalse);
      return node;
    }

    for (final axis in Axis.values) {
      for (final reversed in [false, true]) {
        final horizontal = axis == Axis.horizontal;
        testWidgets('$axis reversed=$reversed respects pane limits', (
          tester,
        ) async {
          final focusNode = _ObservedDividerFocus();
          addTearDown(focusNode.dispose);
          await tester.pumpWidget(
            createTestWidget(
              Center(
                child: SizedBox.square(
                  dimension: 400,
                  child: ShadResizablePanelGroup(
                    axis: axis,
                    textDirection: horizontal && reversed
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    verticalDirection: !horizontal && reversed
                        ? VerticalDirection.up
                        : VerticalDirection.down,
                    showHandle: false,
                    keyboardDivider: (_) => (
                      label: 'Resize first pane',
                      identifier: 'divider',
                      focusNode: focusNode,
                    ),
                    children: const [
                      ShadResizablePanel(
                        id: 0,
                        defaultSize: 0.5,
                        minSize: 0.45,
                        maxSize: 0.58,
                        child: SizedBox.expand(key: ValueKey('pane-0')),
                      ),
                      ShadResizablePanel(
                        id: 1,
                        defaultSize: 0.5,
                        minSize: 0.40,
                        child: SizedBox.expand(key: ValueKey('pane-1')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );

          final owner = receiver(tester, 'divider');
          expect(owner, same(focusNode));
          final node = tester.getSemantics(divider('divider'));
          expect(node.label, 'Resize first pane');
          final manager = FocusManager.instance;
          expect(manager.primaryFocus, isNot(same(owner)));

          void expectLayout(int firstPercent, int secondPercent) {
            final first = tester.getRect(pane(0));
            final second = tester.getRect(pane(1));
            final center = tester.getCenter(divider('divider'));
            // Flex truncates fractional weights before allocating pixels.
            expect(
              horizontal ? first.width : first.height,
              closeTo(firstPercent * 4, 0.5),
            );
            expect(
              horizontal ? second.width : second.height,
              closeTo(secondPercent * 4, 0.5),
            );
            final boundary = horizontal
                ? (reversed ? first.left : first.right)
                : (reversed ? first.top : first.bottom);
            final otherEdge = horizontal
                ? (reversed ? second.right : second.left)
                : (reversed ? second.bottom : second.top);
            expect(boundary, closeTo(otherEdge, 0.01));
            expect(horizontal ? center.dx : center.dy, closeTo(boundary, 2));
            expect(tester.getSemantics(divider('divider')), same(node));
            expect(node.value, '$firstPercent.0%');
          }

          expectLayout(50, 50);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          expect(manager.primaryFocus, same(owner));
          expect(node.flagsCollection.isFocused.toBoolOrNull(), isTrue);

          // A wrong-axis arrow may reach framework traversal, not resize.
          for (final key
              in horizontal
                  ? [LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.arrowDown]
                  : [
                      LogicalKeyboardKey.arrowLeft,
                      LogicalKeyboardKey.arrowRight,
                    ]) {
            expect(manager.primaryFocus, same(owner));
            focusNode.results.clear();
            await tester.sendKeyDownEvent(key);
            await tester.pump();
            expect(focusNode.results, [KeyEventResult.ignored]);
            expectLayout(50, 50);
            await tester.sendKeyUpEvent(key);
          }

          final forward = horizontal
              ? LogicalKeyboardKey.arrowRight
              : LogicalKeyboardKey.arrowDown;
          final backward = horizontal
              ? LogicalKeyboardKey.arrowLeft
              : LogicalKeyboardKey.arrowUp;
          final grow = reversed ? backward : forward;
          final shrink = reversed ? forward : backward;
          for (final (key, first, second) in [
            (grow, 55, 45),
            (grow, 58, 42), // Only three points remain before the limit.
            (grow, 58, 42),
            (shrink, 53, 47),
            (shrink, 48, 52),
            (
              shrink,
              45,
              55,
            ), // Only three points remain in this direction, too.
            (shrink, 45, 55),
          ]) {
            focusNode.results.clear();
            await tester.sendKeyDownEvent(key);
            await tester.pump();
            expect(focusNode.results, [KeyEventResult.handled]);
            expectLayout(first, second);
            await tester.sendKeyUpEvent(key);
            await tester.pump();
            expect(focusNode.results, [
              KeyEventResult.handled,
              KeyEventResult.ignored,
            ]);
            expectLayout(first, second);
            expect(manager.primaryFocus, same(owner));
          }
        });
      }
    }

    testWidgets('Tab targets distinct adjacent pairs and leaves the dividers', (
      tester,
    ) async {
      final nodes = List.generate(3, (_) => FocusNode());
      for (final node in nodes) {
        addTearDown(node.dispose);
      }

      Future<void> pumpGroup({
        String label = 'Resize',
        bool includeKeys = true,
      }) {
        return tester.pumpWidget(
          createTestWidget(
            FocusTraversalGroup(
              policy: ReadingOrderTraversalPolicy(),
              child: Column(
                children: [
                  SizedBox(
                    width: 400,
                    height: 160,
                    child: ShadResizablePanelGroup(
                      keyboardDivider: includeKeys
                          ? (i) => (
                              label: '$label $i',
                              identifier: 'divider-$i',
                              focusNode: nodes[i],
                            )
                          : null,
                      children: const [
                        ShadResizablePanel(
                          id: 0,
                          defaultSize: 0.30,
                          child: SizedBox.expand(key: ValueKey('pane-0')),
                        ),
                        ShadResizablePanel(
                          id: 1,
                          defaultSize: 0.40,
                          child: SizedBox.expand(key: ValueKey('pane-1')),
                        ),
                        ShadResizablePanel(
                          id: 2,
                          defaultSize: 0.30,
                          child: SizedBox.expand(key: ValueKey('pane-2')),
                        ),
                      ],
                    ),
                  ),
                  Focus(
                    focusNode: nodes[2],
                    child: const SizedBox(width: 400, height: 32),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      Future<void> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pump();
      }

      void expectWidths(List<int> widths) {
        for (var i = 0; i < widths.length; i++) {
          expect(tester.getSize(pane(i)).width, closeTo(widths[i], 0.5));
        }
      }

      await pumpGroup();
      final first = receiver(tester, 'divider-0');
      final second = receiver(tester, 'divider-1');
      expect(first, same(nodes[0]));
      expect(second, same(nodes[1]));
      expect(first, isNot(same(second)));
      expectWidths([120, 160, 120]);

      await press(LogicalKeyboardKey.tab);
      expect(FocusManager.instance.primaryFocus, same(first));
      await press(LogicalKeyboardKey.arrowRight);
      expectWidths([140, 140, 120]);
      expect(tester.getSemantics(divider('divider-0')).value, '35.0%');

      await pumpGroup(label: 'Adjust pane');
      expect(receiver(tester, 'divider-0'), same(first));
      expect(receiver(tester, 'divider-1'), same(second));
      expect(FocusManager.instance.primaryFocus, same(first));
      expect(tester.getSemantics(divider('divider-0')).label, 'Adjust pane 0');
      await press(LogicalKeyboardKey.tab);
      expect(FocusManager.instance.primaryFocus, same(second));
      await press(LogicalKeyboardKey.arrowRight);
      expectWidths([140, 160, 100]);
      expect(tester.getSemantics(divider('divider-1')).value, '40.0%');

      await press(LogicalKeyboardKey.tab);
      expect(FocusManager.instance.primaryFocus, same(nodes[2]));
      await press(LogicalKeyboardKey.arrowLeft);
      expectWidths([140, 160, 100]);

      await pumpGroup(includeKeys: false);
      expect(divider('divider-0'), findsNothing);
      expect(divider('divider-1'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(ShadResizablePanelGroup),
          matching: find.byType(ShadFocusable),
        ),
        findsNothing,
      );
      await press(LogicalKeyboardKey.tab);
      expect(FocusManager.instance.primaryFocus, same(nodes[2]));
      await press(LogicalKeyboardKey.arrowRight);
      expectWidths([140, 160, 100]);
    });
  });

  group('ShadResizable', () {
    testWidgets('ShadResizable matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          ShadResizablePanelGroup(
            children: [
              ShadResizablePanel(
                id: 1,
                defaultSize: 0.5,
                child: Container(
                  color: Colors.red,
                  alignment: Alignment.center,
                  child: const Text('One'),
                ),
              ),
              ShadResizablePanel(
                id: 2,
                defaultSize: 0.5,
                child: Container(
                  color: Colors.blue,
                  alignment: Alignment.center,
                  child: const Text('Two'),
                ),
              ),
            ],
          ),
        ),
      );

      expect(
        find.byType(ShadResizablePanelGroup),
        matchesGoldenFile('goldens/resizable.png'),
      );
    });

    testWidgets('drag start → update → verify layout changes', (tester) async {
      final controller = ShadResizableController();

      await tester.pumpWidget(
        createTestWidget(
          ShadResizablePanelGroup(
            controller: controller,
            children: const [
              ShadResizablePanel(
                id: 1,
                defaultSize: 0.5,
                child: Text('One'),
              ),
              ShadResizablePanel(
                id: 2,
                defaultSize: 0.5,
                child: Text('Two'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Find the GestureDetector for the divider
      final gesture = find.byType(GestureDetector);
      expect(gesture, findsWidgets);

      // Simulate a horizontal drag on the divider
      final dividerFinder = gesture.last;
      final dividerCenter = tester.getCenter(dividerFinder);

      await tester.timedDragFrom(
        dividerCenter,
        const Offset(50, 0),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();

      // After dragging right, panel 0 should be larger and panel 1 smaller
      expect(
        controller.getPanelInfo(0).size,
        greaterThan(controller.getPanelInfo(1).size),
      );
    });
  });
}
