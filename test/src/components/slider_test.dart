import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/slider.dart';
import 'package:shadcn_ui/src/raw_components/focusable.dart';
import 'package:shadcn_ui/src/utils/gesture_detector.dart';

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  final sliderNodes = find.semantics.byPredicate(
    (node) => node.flagsCollection.isSlider,
    describeMatch: (_) => 'slider role',
  );

  SemanticsNode identifiedNode(String id) {
    final node = find.semantics
        .byPredicate((node) => node.identifier == id)
        .evaluate()
        .single;
    expect(node.isPartOfNodeMerging, isFalse);
    expect(node.flagsCollection.isSlider, isTrue);
    return node;
  }

  group('ShadSlider', () {
    testWidgets('identified sliders expose the full live keyboard receiver', (
      tester,
    ) async {
      final competitor = FocusNode();
      addTearDown(competitor.dispose);
      final activeChanges = <double>[];
      final disabledChanges = <double>[];
      final replacementChanges = <double>[];

      Future<void> pumpSliders({bool replace = false, String label = 'Level'}) {
        return tester.pumpWidget(
          createTestWidget(
            SizedBox(
              width: 200,
              child: Column(
                children: [
                  ShadSlider(
                    key: ValueKey(replace),
                    identifier: 'level',
                    semanticLabel: label,
                    label: 'Visual only',
                    initialValue: 1,
                    min: 0,
                    max: 2,
                    divisions: 2,
                    onChanged: replace
                        ? replacementChanges.add
                        : activeChanges.add,
                  ),
                  ShadSlider(
                    identifier: 'disabled-level',
                    semanticLabel: 'Disabled level',
                    enabled: false,
                    initialValue: 1,
                    min: 0,
                    max: 2,
                    divisions: 2,
                    onChanged: disabledChanges.add,
                  ),
                  Focus(
                    focusNode: competitor,
                    child: const SizedBox(width: 200, height: 24),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      FocusNode receiver(String id) {
        final identified = find.bySemanticsIdentifier(id);
        final element = tester.element(identified);
        final semantics = element.widget as Semantics;
        final layout = semantics.child! as LayoutBuilder;
        final gestures = find.descendant(
          of: identified,
          matching: find.byType(ShadGestureDetector),
        );
        expect(gestures, findsNWidgets(2)); // Track and thumb.
        expect(
          tester.getRect(identified),
          tester.getRect(find.byWidget(layout)),
        );
        final node = identifiedNode(id);
        expect(tester.getSemantics(identified), same(node));
        expect(node.rect.size, tester.getSize(identified));

        final dedicated = element
            .findAncestorWidgetOfExactType<ShadFocusable>()!;
        final focus = element.findAncestorWidgetOfExactType<Focus>()!;
        final nearest = Focus.maybeOf(element, createDependency: false)!;
        expect(nearest, same(dedicated.focusNode));
        expect(nearest, same(focus.focusNode));
        expect(nearest.context!.mounted, isTrue);
        expect(nearest.onKeyEvent, isNotNull);
        expect(nearest.onKeyEvent, same(dedicated.onKeyEvent));
        expect(nearest.onKeyEvent, same(focus.onKeyEvent));
        return nearest;
      }

      Future<void> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pump();
      }

      await pumpSliders();
      final owner = receiver('level');
      final disabledOwner = receiver('disabled-level');
      final active = identifiedNode('level');
      final disabled = identifiedNode('disabled-level');
      expect(sliderNodes.evaluate(), unorderedEquals([active, disabled]));
      expect(active.label, 'Level');
      expect(active.value, '1.0');
      expect(active.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
      expect(disabled.label, 'Disabled level');
      expect(disabled.value, '1.0');
      expect(disabled.flagsCollection.isEnabled.toBoolOrNull(), isFalse);
      expect(disabledOwner.canRequestFocus, isFalse);

      final manager = FocusManager.instance;
      expect(manager.primaryFocus, isNot(same(owner)));
      await press(LogicalKeyboardKey.tab);
      expect(manager.primaryFocus, same(owner));

      for (final (key, value, changes) in [
        (LogicalKeyboardKey.arrowRight, '2.0', 1),
        (LogicalKeyboardKey.arrowRight, '2.0', 1),
        (LogicalKeyboardKey.arrowLeft, '1.0', 2),
        (LogicalKeyboardKey.arrowLeft, '0.0', 3),
        (LogicalKeyboardKey.arrowLeft, '0.0', 3),
        (LogicalKeyboardKey.arrowUp, '1.0', 4),
        (LogicalKeyboardKey.arrowDown, '0.0', 5),
      ]) {
        await press(key);
        expect(manager.primaryFocus, same(owner));
        final updated = identifiedNode('level');
        expect(updated, same(active));
        expect(updated.value, value);
        expect(activeChanges, hasLength(changes));
      }
      expect(activeChanges, [2.0, 1.0, 0.0, 1.0, 0.0]);

      await pumpSliders(label: 'Updated level');
      expect(receiver('level'), same(owner));
      expect(manager.primaryFocus, same(owner));
      expect(identifiedNode('level'), same(active));
      expect(active.label, 'Updated level');
      expect(active.value, '0.0');
      // The centre is still on the control's hit path with the thumb at an end.
      final identified = find.bySemanticsIdentifier('level');
      final hit = tester.hitTestOnBinding(tester.getCenter(identified));
      expect(
        hit.path.map((entry) => entry.target),
        contains(tester.renderObject(identified)),
      );

      await press(LogicalKeyboardKey.tab);
      expect(manager.primaryFocus, same(competitor));
      await press(LogicalKeyboardKey.arrowRight);
      expect(active.value, '0.0');
      expect(activeChanges, hasLength(5));
      expect(identifiedNode('disabled-level'), same(disabled));
      expect(disabled.value, '1.0');
      expect(disabledChanges, isEmpty);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await press(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(manager.primaryFocus, same(owner));

      await pumpSliders(replace: true);
      final replacement = receiver('level');
      expect(replacement, isNot(same(owner)));
      expect(owner.context!.mounted, isFalse);
      expect(owner.parent, isNull);
      expect(manager.primaryFocus, isNot(same(owner)));
      expect(manager.primaryFocus, isNot(same(replacement)));
      final current = identifiedNode('level');
      expect(current.id, isNot(active.id));
      await press(LogicalKeyboardKey.arrowRight);
      expect(current.value, '1.0');
      expect(replacementChanges, isEmpty);
      expect(activeChanges, hasLength(5));
      expect(disabledChanges, isEmpty);
    });

    testWidgets('formats live values with and without a semantics identifier', (
      tester,
    ) async {
      final controller = ShadSliderController(initialValue: 1);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        createTestWidget(
          SizedBox(
            width: 200,
            child: Column(
              children: [
                ShadSlider(
                  identifier: 'formatted',
                  semanticLabel: 'Formatted level',
                  controller: controller,
                  min: 0,
                  max: 2,
                  divisions: 2,
                  semanticFormatterCallback: (value) => 'Level $value',
                ),
                ShadSlider(
                  controller: controller,
                  min: 0,
                  max: 2,
                  divisions: 2,
                  semanticFormatterCallback: (value) => 'Legacy $value',
                ),
              ],
            ),
          ),
        ),
      );
      final formatted = identifiedNode('formatted');
      final legacy = sliderNodes.evaluate().singleWhere((n) => n != formatted);
      expect(formatted.value, 'Level 1.0');
      expect(legacy.identifier, isEmpty);
      expect(legacy.label, isEmpty);
      expect(legacy.flagsCollection.isEnabled.toBoolOrNull(), isNull);
      expect(legacy.value, 'Legacy 1.0');
      expect(legacy.rect.width, lessThan(formatted.rect.width));

      controller.value = 2;
      await tester.pump();
      expect(identifiedNode('formatted'), same(formatted));
      expect(sliderNodes.evaluate(), unorderedEquals([formatted, legacy]));
      expect(formatted.value, 'Level 2.0');
      expect(legacy.value, 'Legacy 2.0');
    });

    testWidgets('ShadSlider matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(const ShadSlider(initialValue: 33, max: 100)),
      );

      expect(
        find.byType(ShadSlider),
        matchesGoldenFile('goldens/slider.png'),
      );
    });
  });
}
