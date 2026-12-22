import 'dart:ui' show CheckedState, SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/checkbox.dart'; // Adjust import path based on your project structure
import 'package:shadcn_ui/src/components/disabled.dart';
import 'package:shadcn_ui/src/theme/components/decorator.dart';

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(
      home: Scaffold(
        body: child,
      ),
    );
  }

  group('ShadCheckbox', () {
    testWidgets('identified checkboxes expose checked state on the receiver', (
      tester,
    ) async {
      var value = false;
      final changes = <bool>[];
      final disabledChanges = <bool>[];
      await tester.pumpWidget(
        createTestWidget(
          StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                ShadCheckbox(
                  identifier: 'checkbox-active',
                  semanticLabel: 'Allow reminders',
                  value: value,
                  size: 16,
                  // Match the box width so the row centre is in the gap.
                  label: const SizedBox(width: 16, child: Text('On')),
                  icon: const Icon(Icons.check, semanticLabel: 'Visual check'),
                  onChanged: (next) => setState(() {
                    value = next;
                    changes.add(next);
                  }),
                ),
                ShadCheckbox(
                  identifier: 'checkbox-disabled',
                  semanticLabel: 'Locked setting',
                  value: true,
                  enabled: false,
                  onChanged: disabledChanges.add,
                ),
                const ShadCheckbox(
                  identifier: 'checkbox-no-callback',
                  value: false,
                ),
              ],
            ),
          ),
        ),
      );

      void checkCheckbox(
        String identifier,
        String label, {
        required CheckedState checked,
        required bool enabled,
        required bool tappable,
      }) {
        final node = find.semantics
            .byPredicate(
              (node) => node.identifier == identifier,
              describeMatch: (_) => 'checkbox $identifier',
            )
            .evaluate()
            .single;
        expect(node.label, label);
        expect(node.value, isEmpty);
        expect(node.flagsCollection.isChecked, checked);
        expect(node.flagsCollection.isEnabled.toBoolOrNull(), enabled);
        expect(
          node.getSemanticsData().hasAction(SemanticsAction.tap),
          tappable,
        );
      }

      void checkActive(CheckedState checked) => checkCheckbox(
        'checkbox-active',
        'Allow reminders',
        checked: checked,
        enabled: true,
        tappable: true,
      );

      checkActive(CheckedState.isFalse);
      final active = find.bySemanticsIdentifier('checkbox-active');
      final bounds = tester.getRect(active);
      expect(bounds.center.dx, greaterThan(bounds.left + 16));
      expect(bounds.center.dx, lessThan(tester.getRect(find.text('On')).left));
      final receiver = find.descendant(
        of: active,
        matching: find.byType(GestureDetector),
      );
      final hit = tester.hitTestOnBinding(bounds.center);
      expect(
        hit.path.map((entry) => entry.target),
        containsAll([
          tester.renderObject(active),
          tester.renderObject(receiver),
        ]),
      );
      await tester.tap(active);
      await tester.pumpAndSettle();
      expect(changes, [true]);
      checkActive(CheckedState.isTrue);
      expect(find.semantics.byLabel('Visual check').evaluate(), isEmpty);

      await tester.tap(active);
      await tester.pumpAndSettle();
      expect(changes, [true, false]);
      checkActive(CheckedState.isFalse);

      await tester.tap(find.bySemanticsIdentifier('checkbox-disabled'));
      await tester.tap(find.bySemanticsIdentifier('checkbox-no-callback'));
      await tester.pumpAndSettle();
      expect(disabledChanges, isEmpty);
      expect(changes, [true, false]);
      checkCheckbox(
        'checkbox-disabled',
        'Locked setting',
        checked: CheckedState.isTrue,
        enabled: false,
        tappable: false,
      );
      checkCheckbox(
        'checkbox-no-callback',
        '',
        checked: CheckedState.isFalse,
        enabled: true,
        tappable: false,
      );
    });

    testWidgets('renders unchecked state correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadCheckbox(
            value: false,
          ),
        ),
      );

      // Check no icon (unchecked state) inside AnimatedSwitcher
      final animatedSwitcherFinder = find.byType(AnimatedSwitcher);
      expect(animatedSwitcherFinder, findsOneWidget);
      expect(
        find.descendant(
          of: animatedSwitcherFinder,
          matching: find.byType(Icon),
        ),
        findsNothing,
      );

      // Check basic layout (Row with checkbox)
      final rowFinder = find.byType(Row);
      expect(rowFinder, findsOneWidget);
    });

    testWidgets('renders checked state correctly', (WidgetTester tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadCheckbox(
            value: true,
          ),
        ),
      );

      // Check icon is present (checked state) inside AnimatedSwitcher
      final animatedSwitcherFinder = find.byType(AnimatedSwitcher);
      expect(animatedSwitcherFinder, findsOneWidget);
      expect(
        find.descendant(
          of: animatedSwitcherFinder,
          matching: find.byType(Icon),
        ),
        findsOneWidget,
      );
    });

    testWidgets('renders with label and sublabel', (WidgetTester tester) async {
      final changes = <bool>[];
      await tester.pumpWidget(
        createTestWidget(
          ShadCheckbox(
            value: false,
            label: const Text('Checkbox Label'),
            sublabel: const Text('Checkbox Sublabel'),
            onChanged: changes.add,
          ),
        ),
      );

      // Check label and sublabel are rendered
      expect(find.text('Checkbox Label'), findsOneWidget);
      expect(find.text('Checkbox Sublabel'), findsOneWidget);
      final checkbox = find.semantics
          .byPredicate(
            (node) => node.flagsCollection.isChecked == CheckedState.isFalse,
          )
          .evaluate()
          .single;
      expect(checkbox.identifier, isEmpty);
      expect(
        find.semantics.byLabel(RegExp('Checkbox Label')).evaluate(),
        hasLength(1),
      );
      await tester.tap(find.text('Checkbox Label'));
      expect(changes, [true]);

      // Check layout includes checkbox, label, and sublabel in a Row and Column
      final rowFinder = find.byType(Row);
      expect(rowFinder, findsOneWidget);
      final columnFinder = find.descendant(
        of: rowFinder,
        matching: find.byType(Column),
      );
      expect(columnFinder, findsOneWidget);
      expect(
        find.descendant(of: columnFinder, matching: find.byType(Text)),
        findsNWidgets(2),
      );
    });

    testWidgets('toggles state on tap', (WidgetTester tester) async {
      var value = false;
      await tester.pumpWidget(
        createTestWidget(
          ShadCheckbox(
            value: value,
            onChanged: (newValue) => value = newValue,
            key: ValueKey(value), // Force rebuild on value change
          ),
        ),
      );

      // Initially unchecked
      expect(
        find.descendant(
          of: find.byType(AnimatedSwitcher),
          matching: find.byType(Icon),
        ),
        findsNothing,
        reason: 'Initially unchecked, no icon should be present',
      );

      // Tap to toggle
      await tester.tap(find.byType(ShadCheckbox));
      await tester.pumpWidget(
        // Rebuild with new state
        createTestWidget(
          ShadCheckbox(
            value: true,
            onChanged: (newValue) => value = newValue,
            key: const ValueKey(true),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      // Verify state changed to checked
      expect(value, true, reason: 'Value should toggle to true after tap');
      expect(
        find.descendant(
          of: find.byType(AnimatedSwitcher),
          matching: find.byType(Icon),
        ),
        findsOneWidget,
        reason:
            '''Checked state should show the checkmark icon within AnimatedSwitcher''',
      );

      // Tap again to toggle back
      await tester.tap(find.byType(ShadCheckbox));
      await tester.pumpWidget(
        // Rebuild with new state
        createTestWidget(
          ShadCheckbox(
            value: false,
            onChanged: (newValue) => value = newValue,
            key: const ValueKey(false),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      // Verify state changed to unchecked
      expect(
        value,
        false,
        reason: 'Value should toggle back to false after second tap',
      );
      expect(
        find.descendant(
          of: find.byType(AnimatedSwitcher),
          matching: find.byType(Icon),
        ),
        findsNothing,
        reason: 'Unchecked state should hide the icon',
      );
    });

    testWidgets('handles disabled state correctly', (
      WidgetTester tester,
    ) async {
      var value = false;
      await tester.pumpWidget(
        createTestWidget(
          ShadCheckbox(
            value: value,
            enabled: false,
            onChanged: (newValue) => value = newValue,
          ),
        ),
      );

      // Attempt to tap the checkbox
      await tester.tap(find.byType(ShadCheckbox));
      await tester.pumpAndSettle();

      // Verify onChanged was not called (still false)
      expect(value, false);

      // Check ShadDisabled is applied with absorbing pointer events
      final disabledFinder = find.byType(ShadDisabled);
      expect(
        disabledFinder,
        findsNWidgets(2),
      ); // One for checkbox, one for outer wrapper
      final innerDisabled = tester.widget<ShadDisabled>(disabledFinder.first);
      expect(innerDisabled.disabled, true);
    });

    testWidgets('applies custom size correctly', (WidgetTester tester) async {
      const customSize = 24.0;
      await tester.pumpWidget(
        createTestWidget(
          const ShadCheckbox(
            value: true,
            size: customSize,
          ),
        ),
      );

      // Check SizedBox applies custom size (target the one wrapping
      // AnimatedSwitcher)
      final sizedBoxFinder = find.descendant(
        of: find.byType(ShadCheckbox),
        matching: find.ancestor(
          of: find.byType(AnimatedSwitcher),
          matching: find.byType(SizedBox),
        ),
      );
      expect(sizedBoxFinder, findsOneWidget);
      final sizedBox = tester.widget<SizedBox>(sizedBoxFinder);
      expect(sizedBox.width, customSize);
      expect(sizedBox.height, customSize);

      // Check icon uses custom size
      final iconFinder = find.byType(Icon);
      expect(iconFinder, findsOneWidget);
      final icon = tester.widget<Icon>(iconFinder);
      expect(icon.size, customSize);
    });

    testWidgets('applies custom color correctly', (WidgetTester tester) async {
      const customColor = Colors.red;
      await tester.pumpWidget(
        createTestWidget(
          const ShadCheckbox(
            value: true,
            color: customColor,
          ),
        ),
      );

      // Check ShadDecorator applies custom color when checked
      final decoratorFinder = find.byType(ShadDecorator);
      expect(decoratorFinder, findsOneWidget);
      final decorator = tester.widget<ShadDecorator>(decoratorFinder);
      expect(decorator.decoration?.color, customColor);
    });

    testWidgets('applies custom padding correctly', (
      WidgetTester tester,
    ) async {
      const customPadding = EdgeInsets.all(16);
      await tester.pumpWidget(
        createTestWidget(
          const ShadCheckbox(
            value: false,
            label: Text('Label'),
            padding: customPadding,
          ),
        ),
      );

      // Check Padding between checkbox and label applies custom padding
      final paddingFinder = find.descendant(
        of: find.byType(Row),
        matching: find.ancestor(
          of: find.byType(Column), // Target the Column with label/sublabel
          matching: find.byType(Padding),
        ),
      );
      expect(paddingFinder, findsOneWidget);
      final padding = tester.widget<Padding>(paddingFinder);
      expect(padding.padding, customPadding);
    });

    testWidgets('handles focus correctly', (WidgetTester tester) async {
      final focusNode = FocusNode();
      await tester.pumpWidget(
        createTestWidget(
          ShadCheckbox(
            value: false,
            focusNode: focusNode,
          ),
        ),
      );

      // Focus the checkbox
      focusNode.requestFocus();
      await tester.pumpAndSettle();

      // Verify focus is applied
      expect(focusNode.hasFocus, true);

      // Check ShadDecorator reflects focused state
      final decoratorFinder = find.byType(ShadDecorator);
      expect(decoratorFinder, findsOneWidget);
      final decorator = tester.widget<ShadDecorator>(decoratorFinder);
      expect(decorator.focused, true);
    });

    testWidgets('renders without label and sublabel', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadCheckbox(
            value: false,
          ),
        ),
      );

      // Check only checkbox is rendered (no label/sublabel)
      expect(find.byType(Row), findsOneWidget);
      expect(find.byType(Column), findsNothing); // No Column for label/sublabel
      expect(find.text('Label'), findsNothing);
    });

    testWidgets('ShadCheckbox on matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadCheckbox(
            value: true,
            icon: Icon(Icons.air_rounded),
            label: Text('Label'),
            sublabel: Text('Sublabel'),
          ),
        ),
      );

      expect(
        find.byType(ShadCheckbox),
        matchesGoldenFile('goldens/checkbox_on.png'),
      );
    });

    testWidgets('ShadCheckbox off matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadCheckbox(
            value: false,
            icon: Icon(Icons.air_rounded),
            label: Text('Label'),
            sublabel: Text('Sublabel'),
          ),
        ),
      );

      expect(
        find.byType(ShadCheckbox),
        matchesGoldenFile('goldens/checkbox_off.png'),
      );
    });
  });
}
