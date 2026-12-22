import 'dart:ui' show CheckedState, SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/button.dart'; // Adjust import path based on your project structure
import 'package:shadcn_ui/src/theme/components/decorator.dart';
import 'package:shadcn_ui/src/theme/theme.dart';

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(
      home: Scaffold(
        body: child,
      ),
    );
  }

  SemanticsFinder findButtonSemantics(String identifier) =>
      find.semantics.byPredicate(
        (node) => node.identifier == identifier,
        describeMatch: (_) => 'button $identifier',
      );

  group('ShadButton', () {
    testWidgets('all constructors forward metadata to the live button node', (
      tester,
    ) async {
      var presses = 0;
      void press() => presses++;
      const child = Text('Visible caption');
      const constructors =
          <
            String,
            ShadButton Function({
              required String identifier,
              required String semanticLabel,
              required String semanticValue,
              required bool semanticSelected,
              required VoidCallback onPressed,
              required Widget child,
            })
          >{
            'primary': ShadButton.new,
            'destructive': ShadButton.destructive,
            'outline': ShadButton.outline,
            'secondary': ShadButton.secondary,
            'ghost': ShadButton.ghost,
            'link': ShadButton.link,
          };
      await tester.pumpWidget(
        createTestWidget(
          Column(
            children: [
              for (final entry in constructors.entries)
                entry.value(
                  identifier: entry.key,
                  semanticLabel: 'Save',
                  semanticValue: 'Ready',
                  semanticSelected: true,
                  onPressed: press,
                  child: child,
                ),
              ShadButton.raw(
                variant: ShadButtonVariant.primary,
                identifier: 'raw',
                semanticLabel: 'Save',
                semanticValue: 'Ready',
                semanticSelected: false,
                semanticExpanded: true,
                onPressed: press,
                child: child,
              ),
            ],
          ),
        ),
      );

      for (final (index, identifier) in [...constructors.keys, 'raw'].indexed) {
        final button = findButtonSemantics(identifier);
        final node = button.evaluate().single;
        expect(node.label, 'Save');
        expect(node.value, 'Ready');
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
        expect(node.flagsCollection.isToggled.toBoolOrNull(), isNull);
        expect(
          node.flagsCollection.isExpanded.toBoolOrNull(),
          identifier == 'raw' ? true : null,
        );
        expect(
          node.flagsCollection.isSelected.toBoolOrNull(),
          identifier != 'raw',
        );
        expect(
          find.semantics
              .descendant(
                of: button,
                matching: find.semantics.byAction(SemanticsAction.tap),
                matchRoot: true,
              )
              .evaluate(),
          hasLength(1),
        );
        final receiver = find.bySemanticsIdentifier(identifier);
        expect(node.rect.size, tester.getSize(receiver));
        await tester.tap(receiver);
        expect(presses, index + 1);
      }
    });

    testWidgets('raw pressed flags identify the real button receiver', (
      tester,
    ) async {
      final presses = <String>[];
      await tester.pumpWidget(
        createTestWidget(
          Column(
            children: [
              for (final id in ['toggle', 'choice', 'plain'])
                ShadButton.raw(
                  variant: ShadButtonVariant.ghost,
                  identifier: id,
                  semanticLabel: 'Action $id',
                  semanticToggled: id == 'toggle' ? false : null,
                  semanticChecked: id == 'choice' ? true : null,
                  semanticInMutuallyExclusiveGroup: id == 'choice'
                      ? true
                      : null,
                  onPressed: () => presses.add(id),
                  child: const Text('Visible caption'),
                ),
            ],
          ),
        ),
      );

      for (final id in ['toggle', 'choice', 'plain']) {
        final button = findButtonSemantics(id);
        final node = button.evaluate().single;
        final flags = node.flagsCollection;
        expect(node.isMergedIntoParent, isFalse);
        expect(node.label, 'Action $id');
        expect(flags.isToggled.toBoolOrNull(), id == 'toggle' ? false : null);
        expect(
          flags.isChecked,
          id == 'choice' ? CheckedState.isTrue : CheckedState.none,
        );
        expect(flags.isInMutuallyExclusiveGroup, id == 'choice');
        expect(flags.isEnabled.toBoolOrNull(), isTrue);
        expect(
          find.semantics
              .descendant(
                of: button,
                matching: find.semantics.byAction(SemanticsAction.tap),
                matchRoot: true,
              )
              .evaluate(),
          hasLength(1),
        );
        await tester.tap(find.bySemanticsIdentifier(id));
        expect(presses, [id]);
        presses.clear();
      }
    });

    testWidgets('button semantics update without enabling disabled callbacks', (
      tester,
    ) async {
      var activePresses = 0;
      var disabledPresses = 0;
      var tapsWithoutPressCallback = 0;
      var enabled = true;

      Future<void> pumpButtons() async {
        await tester.pumpWidget(
          createTestWidget(
            Column(
              children: [
                ShadButton(
                  identifier: 'active',
                  semanticLabel: activePresses == 0 ? 'Save' : 'Save again',
                  semanticValue: '$activePresses',
                  enabled: enabled,
                  onPressed: () => activePresses++,
                  child: const Text('Save draft'),
                ),
                ShadButton(
                  identifier: 'disabled',
                  semanticLabel: 'Submit',
                  semanticValue: '$disabledPresses',
                  enabled: false,
                  onPressed: () => disabledPresses++,
                  child: const Text('Submit draft'),
                ),
                ShadButton(
                  identifier: 'no-callback',
                  onTapUp: (_) => tapsWithoutPressCallback++,
                  child: const Text('View'),
                ),
              ],
            ),
          ),
        );
      }

      void checkButton(
        String identifier,
        String label,
        String value, {
        required bool enabled,
      }) {
        final button = findButtonSemantics(identifier);
        final node = button.evaluate().single;
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.flagsCollection.isEnabled.toBoolOrNull(), enabled);
        expect(
          find.semantics
              .descendant(
                of: button,
                matching: find.semantics.byAction(SemanticsAction.tap),
                matchRoot: true,
              )
              .evaluate(),
          hasLength(enabled ? 1 : 0),
        );
        expect(node.label, label);
        expect(node.value, value);
      }

      await pumpButtons();
      checkButton('active', 'Save', '0', enabled: true);
      checkButton('disabled', 'Submit', '0', enabled: false);
      // A low-level tap action can exist without an onPressed callback.
      expect(find.semantics.byLabel('View').evaluate(), hasLength(1));

      final active = find.bySemanticsIdentifier('active');
      await tester.tap(active);
      await tester.tap(find.bySemanticsIdentifier('disabled'));
      await tester.tap(find.bySemanticsIdentifier('no-callback'));
      await pumpButtons();
      expect(activePresses, 1);
      expect(disabledPresses, 0);
      expect(tapsWithoutPressCallback, 1);
      checkButton('active', 'Save again', '1', enabled: true);
      checkButton('disabled', 'Submit', '0', enabled: false);

      enabled = false;
      await pumpButtons();
      await tester.tap(active);
      expect(activePresses, 1);
      checkButton('active', 'Save again', '1', enabled: false);
    });

    testWidgets('renders primary variant correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadButton(
            child: Text('Primary Button'),
          ),
        ),
      );

      // Check if the child content renders
      expect(find.text('Primary Button'), findsOneWidget);

      // Check basic layout (Row should contain the child)
      final rowFinder = find.byType(Row);
      expect(rowFinder, findsOneWidget);

      // Verify the button is enabled by default
      expect(find.byType(ShadButton), findsOneWidget);
      final button = tester.widget<ShadButton>(find.byType(ShadButton));
      expect(button.enabled, true);
    });

    testWidgets('renders destructive variant correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadButton.destructive(
            child: Text('Destructive Button'),
          ),
        ),
      );

      // Check if the child content renders
      expect(find.text('Destructive Button'), findsOneWidget);

      // Check basic layout
      final rowFinder = find.byType(Row);
      expect(rowFinder, findsOneWidget);
    });

    testWidgets('renders outline variant correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadButton.outline(
            child: Text('Outline Button'),
          ),
        ),
      );

      // Check if the child content renders
      expect(find.text('Outline Button'), findsOneWidget);

      // Check basic layout
      final rowFinder = find.byType(Row);
      expect(rowFinder, findsOneWidget);
    });

    testWidgets('renders secondary variant correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadButton.secondary(
            child: Text('Secondary Button'),
          ),
        ),
      );

      // Check if the child content renders
      expect(find.text('Secondary Button'), findsOneWidget);

      // Check basic layout
      final rowFinder = find.byType(Row);
      expect(rowFinder, findsOneWidget);
    });

    testWidgets('renders ghost variant correctly', (WidgetTester tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadButton.ghost(
            child: Text('Ghost Button'),
          ),
        ),
      );

      // Check if the child content renders
      expect(find.text('Ghost Button'), findsOneWidget);

      // Check basic layout
      final rowFinder = find.byType(Row);
      expect(rowFinder, findsOneWidget);
    });

    testWidgets('renders link variant correctly', (WidgetTester tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadButton.link(
            child: Text('Link Button'),
          ),
        ),
      );

      // Check if the child content renders
      expect(find.text('Link Button'), findsOneWidget);

      // Check basic layout (no leading/trailing, so just the child)
      final rowFinder = find.byType(Row);
      expect(rowFinder, findsOneWidget);
    });

    testWidgets('renders with leading and trailing widgets', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadButton(
            leading: Icon(Icons.star),
            trailing: Icon(Icons.arrow_forward),
            child: Text('Button with Icons'),
          ),
        ),
      );

      // Check if all components render
      expect(find.byIcon(Icons.star), findsOneWidget);
      expect(find.text('Button with Icons'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_forward), findsOneWidget);

      // Check layout includes all three widgets in a Row
      final rowFinder = find.byType(Row);
      expect(rowFinder, findsOneWidget);
      expect(
        find.descendant(of: rowFinder, matching: find.byType(Icon)),
        findsNWidgets(2),
      );
      expect(
        find.descendant(
          of: rowFinder,
          matching: find.text('Button with Icons'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('applies custom styles correctly', (WidgetTester tester) async {
      const customBackgroundColor = Colors.blue;
      const customPadding = EdgeInsets.all(20);
      const customWidth = 200.0;

      await tester.pumpWidget(
        createTestWidget(
          const ShadButton(
            backgroundColor: customBackgroundColor,
            padding: customPadding,
            width: customWidth,
            child: Text('Styled Button'),
          ),
        ),
      );

      // Find the ShadButton widget
      final buttonFinder = find.byType(ShadButton);
      expect(buttonFinder, findsOneWidget);

      // Find the ConstrainedBox that applies width constraints
      final constrainedBoxFinder = find.descendant(
        of: buttonFinder,
        matching: find.byType(ConstrainedBox),
      );
      expect(constrainedBoxFinder, findsOneWidget);
      final constrainedBox = tester.widget<ConstrainedBox>(
        constrainedBoxFinder,
      );
      expect(constrainedBox.constraints.minWidth, customWidth);

      // Find the Padding widget
      final paddingFinder = find.descendant(
        of: constrainedBoxFinder,
        matching: find.byType(Padding),
      );
      expect(paddingFinder, findsOneWidget);
      final padding = tester.widget<Padding>(paddingFinder);
      expect(padding.padding, customPadding);

      // Find the ShadDecorator and check background color
      final decoratorFinder = find.descendant(
        of: buttonFinder,
        matching: find.byType(ShadDecorator),
      );
      expect(decoratorFinder, findsOneWidget);
      final decorator = tester.widget<ShadDecorator>(decoratorFinder);
      expect(decorator.decoration?.color, customBackgroundColor);
    });

    testWidgets('handles disabled state correctly', (
      WidgetTester tester,
    ) async {
      var pressed = false;
      await tester.pumpWidget(
        createTestWidget(
          ShadButton(
            enabled: false,
            onPressed: () => pressed = true,
            child: const Text('Disabled Button'),
          ),
        ),
      );

      // Verify the button renders
      expect(find.text('Disabled Button'), findsOneWidget);

      // Verify onPressed isn’t callable without tapping (since it’s disabled)
      expect(pressed, false);

      // Check opacity is reduced for disabled state
      final opacityFinder = find.descendant(
        of: find.byType(ShadButton),
        matching: find.byType(Opacity),
      );
      expect(opacityFinder, findsOneWidget);
      final opacity = tester.widget<Opacity>(opacityFinder);
      expect(opacity.opacity, 0.5);

      // Verify AbsorbPointer is present and absorbing events
      final absorbPointerFinder = find.descendant(
        of: find.byType(ShadButton),
        matching: find.byType(AbsorbPointer),
      );
      expect(absorbPointerFinder, findsOneWidget);
      final absorbPointer = tester.widget<AbsorbPointer>(absorbPointerFinder);
      expect(absorbPointer.absorbing, true);
    });

    testWidgets('handles focus correctly', (WidgetTester tester) async {
      final focusNode = FocusNode();
      await tester.pumpWidget(
        createTestWidget(
          ShadButton(
            focusNode: focusNode,
            child: const Text('Focusable Button'),
          ),
        ),
      );

      // Focus the button
      focusNode.requestFocus();
      await tester.pumpAndSettle();

      // Verify the button is focused
      expect(focusNode.hasFocus, true);

      // Check that ShadDecorator reflects the focused state
      final decoratorFinder = find.descendant(
        of: find.byType(ShadButton),
        matching: find.byType(ShadDecorator),
      );
      expect(decoratorFinder, findsOneWidget);
      final decorator = tester.widget<ShadDecorator>(decoratorFinder);
      expect(decorator.focused, true);
    });

    testWidgets('handles text direction correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadButton(
            textDirection: TextDirection.rtl,
            leading: Icon(Icons.arrow_back),
            trailing: Icon(Icons.arrow_forward),
            child: Text('RTL Button'),
          ),
        ),
      );

      // Check Row reflects RTL text direction
      final rowFinder = find.byType(Row);
      expect(rowFinder, findsOneWidget);
      final row = tester.widget<Row>(rowFinder);
      expect(row.textDirection, TextDirection.rtl);

      expect(row.children.elementAt(0), isA<Icon>()); // trailing
      expect(row.children.elementAt(1), isA<SizedBox>()); // space
      expect(row.children.elementAt(2), isA<Text>()); // child
      expect(row.children.elementAt(3), isA<SizedBox>()); // space
      expect(row.children.elementAt(4), isA<Icon>()); // leading
    });

    testWidgets('handles size variations correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadButton(
            size: ShadButtonSize.lg,
            child: Text('Large Button'),
          ),
        ),
      );

      // Verify the button renders with large size
      final constrainedBoxFinder = find.descendant(
        of: find.byType(ShadButton),
        matching: find.byType(ConstrainedBox),
      );
      expect(constrainedBoxFinder, findsOneWidget);
      final constrainedBox = tester.widget<ConstrainedBox>(
        constrainedBoxFinder,
      );
      final theme = ShadTheme.of(tester.element(find.byType(ShadButton)));
      expect(
        constrainedBox.constraints.minHeight,
        theme.buttonSizesTheme.lg?.height,
      );
    });

    testWidgets('executes onPressed callback on tap', (
      WidgetTester tester,
    ) async {
      var pressed = false;
      await tester.pumpWidget(
        createTestWidget(
          ShadButton(
            child: const Text('Press Me'),
            onPressed: () => pressed = true,
          ),
        ),
      );

      final buttonNode = find.semantics
          .byPredicate((node) => node.flagsCollection.isButton)
          .evaluate()
          .single;
      expect(buttonNode.identifier, isEmpty);
      expect(buttonNode.value, isEmpty);
      expect(buttonNode.flagsCollection.isExpanded.toBoolOrNull(), isNull);
      expect(buttonNode.flagsCollection.isSelected.toBoolOrNull(), isNull);
      expect(
        find.semantics.byAction(SemanticsAction.tap).evaluate(),
        hasLength(1),
      );
      expect(find.semantics.byLabel('Press Me').evaluate(), hasLength(1));

      // Tap the button
      await tester.tap(find.text('Press Me'));
      await tester.pumpAndSettle();

      // Verify onPressed was called
      expect(pressed, true);
    });

    testWidgets('ShadButton matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadButton(
            leading: Icon(Icons.star),
            trailing: Icon(Icons.arrow_forward),
            child: Text('Button'),
          ),
        ),
      );

      expect(
        find.byType(ShadButton),
        matchesGoldenFile('goldens/button.png'),
      );
    });

    testWidgets('ShadButton.destructive matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadButton.destructive(
            leading: Icon(Icons.star),
            trailing: Icon(Icons.arrow_forward),
            child: Text('Button'),
          ),
        ),
      );

      expect(
        find.byType(ShadButton),
        matchesGoldenFile('goldens/button_destructive.png'),
      );
    });

    testWidgets('ShadButton.outline matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadButton.outline(
            leading: Icon(Icons.star),
            trailing: Icon(Icons.arrow_forward),
            child: Text('Button'),
          ),
        ),
      );

      expect(
        find.byType(ShadButton),
        matchesGoldenFile('goldens/button_outline.png'),
      );
    });

    testWidgets('ShadButton.secondary matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadButton.secondary(
            leading: Icon(Icons.star),
            trailing: Icon(Icons.arrow_forward),
            child: Text('Button'),
          ),
        ),
      );

      expect(
        find.byType(ShadButton),
        matchesGoldenFile('goldens/button_secondary.png'),
      );
    });

    testWidgets('ShadButton.ghost matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadButton.ghost(
            leading: Icon(Icons.star),
            trailing: Icon(Icons.arrow_forward),
            child: Text('Button'),
          ),
        ),
      );

      expect(
        find.byType(ShadButton),
        matchesGoldenFile('goldens/button_ghost.png'),
      );
    });

    testWidgets('ShadButton.link matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadButton.link(
            leading: Icon(Icons.star),
            trailing: Icon(Icons.arrow_forward),
            child: Text('Button'),
          ),
        ),
      );

      expect(
        find.byType(ShadButton),
        matchesGoldenFile('goldens/button_link.png'),
      );
    });
  });
}
