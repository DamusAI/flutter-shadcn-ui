import 'dart:ui' show PointerDeviceKind, SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/breadcrumb.dart';
import 'package:shadcn_ui/src/components/button.dart';
import 'package:shadcn_ui/src/theme/components/breadcrumb.dart';
import 'package:shadcn_ui/src/theme/data.dart';

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(
      home: Scaffold(
        body: child,
      ),
    );
  }

  Finder checkAction(
    WidgetTester tester,
    String identifier,
    String label, {
    String value = '',
    bool? expanded,
  }) {
    final semantics = find.semantics.byPredicate(
      (node) => node.identifier == identifier,
      describeMatch: (_) => 'breadcrumb action $identifier',
    );
    final node = semantics.evaluate().single;
    expect(node.label, label);
    expect(node.value, value);
    expect(node.flagsCollection.isButton, isTrue);
    expect(node.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
    expect(node.flagsCollection.isExpanded.toBoolOrNull(), expanded);
    expect(
      find.semantics
          .descendant(
            of: semantics,
            matching: find.semantics.byAction(SemanticsAction.tap),
            matchRoot: true,
          )
          .evaluate(),
      hasLength(1),
    );
    final receiver = find.bySemanticsIdentifier(identifier);
    expect(node.rect.size, tester.getSize(receiver));
    return receiver;
  }

  group('ShadBreadcrumb', () {
    testWidgets('renders basic breadcrumb correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadApp(
            home: ShadBreadcrumb(
              children: [
                Text('Home'),
                Text('Library'),
                Text('Data'),
              ],
            ),
          ),
        ),
      );

      // Check if all breadcrumb items render
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Library'), findsOneWidget);
      expect(find.text('Data'), findsOneWidget);

      // Check basic layout (Wrap should contain the children and separators)
      final wrapFinder = find.byType(Wrap);
      expect(wrapFinder, findsOneWidget);

      // Should have 2 separators between 3 items (chevron icons)
      final iconFinder = find.byIcon(LucideIcons.chevronRight);
      expect(iconFinder, findsNWidgets(2));
    });

    testWidgets('renders with custom separator', (WidgetTester tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadApp(
            home: ShadBreadcrumb(
              separator: Icon(Icons.arrow_forward_ios),
              children: [
                Text('Home'),
                Text('Library'),
              ],
            ),
          ),
        ),
      );

      // Check if custom separator is used
      expect(find.byIcon(Icons.arrow_forward_ios), findsOneWidget);
      expect(find.byIcon(LucideIcons.chevronRight), findsNothing);
    });

    testWidgets('renders breadcrumb links correctly', (
      WidgetTester tester,
    ) async {
      var homeTapped = false;
      var libraryTapped = false;

      await tester.pumpWidget(
        createTestWidget(
          ShadApp(
            home: ShadBreadcrumb(
              children: [
                ShadBreadcrumbLink(
                  onPressed: () => homeTapped = true,
                  child: const Text('Home'),
                ),
                ShadBreadcrumbLink(
                  onPressed: () => libraryTapped = true,
                  child: const Text('Library'),
                ),
                const Text('Current'),
              ],
            ),
          ),
        ),
      );

      // Test tapping links
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(homeTapped, true);

      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      expect(libraryTapped, true);
    });

    testWidgets('renders ellipsis correctly', (WidgetTester tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadApp(
            home: ShadBreadcrumb(
              children: [
                Text('Home'),
                ShadBreadcrumbEllipsis(),
                Text('Library'),
                Text('Current'),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(ShadBreadcrumbEllipsis), findsOneWidget);
      expect(find.byIcon(LucideIcons.ellipsis), findsOneWidget);
    });

    testWidgets('handles text direction correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadApp(
            home: ShadBreadcrumb(
              textDirection: TextDirection.rtl,
              children: [
                Text('Home'),
                Text('Library'),
              ],
            ),
          ),
        ),
      );

      // Check Wrap reflects RTL text direction
      final wrapFinder = find.byType(Wrap);
      expect(wrapFinder, findsOneWidget);
      final wrap = tester.widget<Wrap>(wrapFinder);
      expect(wrap.textDirection, TextDirection.rtl);
    });
  });

  group('ShadBreadcrumbLink', () {
    testWidgets('calls onPressed when tapped', (WidgetTester tester) async {
      var wasTapped = false;

      await tester.pumpWidget(
        createTestWidget(
          ShadApp(
            home: ShadBreadcrumbLink(
              onPressed: () => wasTapped = true,
              child: const Text('Clickable'),
            ),
          ),
        ),
      );

      expect(find.text('Clickable'), findsOneWidget);

      await tester.tap(find.text('Clickable'));
      await tester.pump();

      expect(wasTapped, true);
    });

    testWidgets('handles hover correctly', (WidgetTester tester) async {
      await tester.pumpWidget(
        createTestWidget(
          ShadApp(
            home: ShadBreadcrumbLink(
              onPressed: () {},
              child: const Text('Hoverable'),
            ),
          ),
        ),
      );

      expect(find.text('Hoverable'), findsOneWidget);
      final button = find.widgetWithText(ShadButton, 'Hoverable');
      expect(
        find.descendant(of: button, matching: find.byType(MouseRegion)),
        findsOneWidget,
      );
    });
  });

  group('ShadBreadcrumbSeparator', () {
    testWidgets('renders default separator correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadBreadcrumbSeparator(),
        ),
      );

      expect(find.byType(ShadBreadcrumbSeparator), findsOneWidget);
      expect(find.byIcon(LucideIcons.chevronRight), findsOneWidget);
    });
  });

  group('ShadBreadcrumbEllipsis', () {
    testWidgets('renders default ellipsis correctly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadBreadcrumbEllipsis(),
        ),
      );

      expect(find.byType(ShadBreadcrumbEllipsis), findsOneWidget);
      expect(find.byIcon(LucideIcons.ellipsis), findsOneWidget);
    });
  });

  group('ShadBreadcrumbDropdown', () {
    testWidgets('renders child widget', (tester) async {
      await tester.pumpWidget(
        const ShadApp(
          home: Scaffold(
            body: ShadBreadcrumbDropdown(
              items: [
                ShadBreadcrumbDropMenuItem(child: Text('Item 1')),
              ],
              child: Text('Dropdown'),
            ),
          ),
        ),
      );

      expect(find.text('Dropdown'), findsOneWidget);
      final node = find.semantics
          .byPredicate((node) => node.flagsCollection.isButton)
          .evaluate()
          .single;
      expect(node.identifier, isEmpty);
      expect(node.value, isEmpty);
      expect(node.flagsCollection.isExpanded.toBoolOrNull(), isNull);
      expect(find.semantics.byLabel('Dropdown').evaluate(), hasLength(1));
    });

    testWidgets('displays chevron down icon', (tester) async {
      await tester.pumpWidget(
        const ShadApp(
          home: Scaffold(
            body: ShadBreadcrumbDropdown(
              items: [
                ShadBreadcrumbDropMenuItem(child: Text('Item 1')),
              ],
              child: Text('Dropdown'),
            ),
          ),
        ),
      );

      expect(find.byIcon(LucideIcons.chevronDown), findsOneWidget);
    });

    testWidgets('shows popover when clicked', (tester) async {
      await tester.pumpWidget(
        const ShadApp(
          home: Scaffold(
            body: ShadBreadcrumbDropdown(
              items: [
                ShadBreadcrumbDropMenuItem(child: Text('Item 1')),
                ShadBreadcrumbDropMenuItem(child: Text('Item 2')),
              ],
              child: Text('Dropdown'),
            ),
          ),
        ),
      );

      // Initially, dropdown items should not be visible
      expect(find.text('Item 1'), findsNothing);
      expect(find.text('Item 2'), findsNothing);

      // Tap to open dropdown
      await tester.tap(find.text('Dropdown'));
      await tester.pumpAndSettle();

      // Dropdown items should now be visible
      expect(find.text('Item 1'), findsOneWidget);
      expect(find.text('Item 2'), findsOneWidget);
    });

    testWidgets('hides popover when clicked again', (tester) async {
      await tester.pumpWidget(
        const ShadApp(
          home: Scaffold(
            body: ShadBreadcrumbDropdown(
              items: [
                ShadBreadcrumbDropMenuItem(child: Text('Item 1')),
              ],
              child: Text('Dropdown'),
            ),
          ),
        ),
      );

      // Open dropdown
      await tester.tap(find.text('Dropdown'));
      await tester.pumpAndSettle();
      expect(find.text('Item 1'), findsOneWidget);

      // Close dropdown
      await tester.tap(find.text('Dropdown'));
      await tester.pumpAndSettle();
      expect(find.text('Item 1'), findsNothing);
    });

    testWidgets('displays multiple dropdown items', (tester) async {
      await tester.pumpWidget(
        const ShadApp(
          home: Scaffold(
            body: ShadBreadcrumbDropdown(
              items: [
                ShadBreadcrumbDropMenuItem(child: Text('Components')),
                ShadBreadcrumbDropMenuItem(child: Text('Documentation')),
                ShadBreadcrumbDropMenuItem(child: Text('Themes')),
              ],
              child: Text('More'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();

      expect(find.text('Components'), findsOneWidget);
      expect(find.text('Documentation'), findsOneWidget);
      expect(find.text('Themes'), findsOneWidget);
    });

    testWidgets('respects theme spacing', (tester) async {
      const testSpacing = 10.0;

      await tester.pumpWidget(
        ShadApp(
          theme: ShadThemeData(
            brightness: Brightness.light,
            breadcrumbTheme: const ShadBreadcrumbTheme(
              spacing: testSpacing,
            ),
          ),
          home: const Scaffold(
            body: ShadBreadcrumbDropdown(
              items: [
                ShadBreadcrumbDropMenuItem(child: Text('Item 1')),
              ],
              child: Text('Dropdown'),
            ),
          ),
        ),
      );

      // Verify the widget builds without error
      expect(find.text('Dropdown'), findsOneWidget);
    });

    testWidgets('controller is disposed properly', (tester) async {
      await tester.pumpWidget(
        const ShadApp(
          home: Scaffold(
            body: ShadBreadcrumbDropdown(
              items: [
                ShadBreadcrumbDropMenuItem(child: Text('Item 1')),
              ],
              child: Text('Dropdown'),
            ),
          ),
        ),
      );

      // Remove the widget
      await tester.pumpWidget(const MaterialApp(home: Scaffold()));

      // If we get here without errors, disposal worked correctly
      expect(find.byType(ShadBreadcrumbDropdown), findsNothing);
    });
  });

  group('ShadBreadcrumbDropMenuItem', () {
    testWidgets('renders child widget', (tester) async {
      await tester.pumpWidget(
        const ShadApp(
          home: Scaffold(
            body: ShadBreadcrumbDropMenuItem(
              child: Text('Menu Item'),
            ),
          ),
        ),
      );

      expect(find.text('Menu Item'), findsOneWidget);
    });

    testWidgets('calls onPressed when tapped', (tester) async {
      var wasPressed = false;

      await tester.pumpWidget(
        ShadApp(
          home: Scaffold(
            body: ShadBreadcrumbDropMenuItem(
              onPressed: () => wasPressed = true,
              child: const Text('Clickable Item'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Clickable Item'));
      await tester.pumpAndSettle();

      expect(wasPressed, isTrue);
    });

    testWidgets('does not call onPressed when null', (tester) async {
      await tester.pumpWidget(
        const ShadApp(
          home: Scaffold(
            body: ShadBreadcrumbDropMenuItem(
              identifier: 'no-callback',
              semanticLabel: 'No action',
              child: Text('Non-clickable Item'),
            ),
          ),
        ),
      );

      final node = find.semantics
          .byPredicate((node) => node.identifier == 'no-callback')
          .evaluate()
          .single;
      expect(node.label, 'No action');
      expect(node.value, isEmpty);
      expect(node.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
      expect(
        tester.widget<ShadButton>(find.byType(ShadButton)).onPressed,
        isNull,
      );

      await tester.tap(find.bySemanticsIdentifier('no-callback'));
      await tester.pumpAndSettle();

      expect(find.text('Non-clickable Item'), findsOneWidget);
    });

    testWidgets('applies default padding', (tester) async {
      await tester.pumpWidget(
        const ShadApp(
          home: Scaffold(
            body: ShadBreadcrumbDropMenuItem(
              child: Text('Item'),
            ),
          ),
        ),
      );

      final button = tester.widget<ShadButton>(find.byType(ShadButton));
      expect(
        button.padding,
        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      );
    });

    testWidgets('applies custom padding', (tester) async {
      const customPadding = EdgeInsets.all(12);

      await tester.pumpWidget(
        const ShadApp(
          home: Scaffold(
            body: ShadBreadcrumbDropMenuItem(
              itemPadding: customPadding,
              child: Text('Item'),
            ),
          ),
        ),
      );

      final button = tester.widget<ShadButton>(find.byType(ShadButton));
      expect(button.padding, customPadding);
    });

    testWidgets('uses ghost button variant', (tester) async {
      await tester.pumpWidget(
        const ShadApp(
          home: Scaffold(
            body: ShadBreadcrumbDropMenuItem(
              child: Text('Item'),
            ),
          ),
        ),
      );

      final button = tester.widget<ShadButton>(find.byType(ShadButton));
      expect(button.variant, ShadButtonVariant.ghost);
    });

    testWidgets('renders complex child widget', (tester) async {
      await tester.pumpWidget(
        const ShadApp(
          home: Scaffold(
            body: ShadBreadcrumbDropMenuItem(
              child: Row(
                children: [
                  Icon(Icons.home),
                  SizedBox(width: 8),
                  Text('Home'),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.home), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
    });
  });

  group('ShadBreadcrumbDropdown integration', () {
    testWidgets('identified links and ellipsis menu use their real actions', (
      tester,
    ) async {
      final activations = <String>[];
      const decoration = Key('decorative-ellipsis');
      await tester.pumpWidget(
        createTestWidget(
          Center(
            child: ShadBreadcrumb(
              children: [
                ShadBreadcrumbLink(
                  identifier: 'crumb-home',
                  semanticLabel: 'Go to home',
                  semanticValue: 'Level 1',
                  onPressed: () => activations.add('home'),
                  child: const Text('Home'),
                ),
                ShadBreadcrumbLink(
                  identifier: 'crumb-library',
                  semanticLabel: 'Go to library',
                  onPressed: () => activations.add('library'),
                  child: const Text('Library'),
                ),
                const ShadBreadcrumbEllipsis(key: decoration),
                ShadBreadcrumbDropdown(
                  identifier: 'crumb-more',
                  semanticLabel: 'Show hidden levels',
                  semanticValue: '2 hidden levels',
                  showDropdownArrow: false,
                  items: [
                    ShadBreadcrumbDropMenuItem(
                      identifier: 'crumb-choice-docs',
                      semanticLabel: 'Go to documentation',
                      semanticValue: 'Level 3',
                      onPressed: () => activations.add('docs'),
                      child: const Text('Docs'),
                    ),
                    ShadBreadcrumbDropMenuItem(
                      identifier: 'crumb-choice-themes',
                      semanticLabel: 'Go to themes',
                      onPressed: () => activations.add('themes'),
                      child: const Text('Themes'),
                    ),
                  ],
                  child: const ShadBreadcrumbEllipsis(),
                ),
              ],
            ),
          ),
        ),
      );

      Finder more({required bool expanded}) => checkAction(
        tester,
        'crumb-more',
        'Show hidden levels',
        value: '2 hidden levels',
        expanded: expanded,
      );
      final items = find.byType(
        ShadBreadcrumbDropMenuItem,
        skipOffstage: false,
      );
      final opener = more(expanded: false);
      expect(
        find.descendant(
          of: opener,
          matching: find.byType(ShadBreadcrumbEllipsis),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(decoration), warnIfMissed: false);
      await tester.tap(
        find.byType(ShadBreadcrumbSeparator).first,
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(activations, isEmpty);
      more(expanded: false);
      expect(items, findsNothing);

      final home = checkAction(
        tester,
        'crumb-home',
        'Go to home',
        value: 'Level 1',
      );
      final library = checkAction(tester, 'crumb-library', 'Go to library');
      await tester.tap(home);
      expect(activations, ['home']);
      await tester.tap(library);
      expect(activations, ['home', 'library']);

      await tester.tap(opener, kind: PointerDeviceKind.touch);
      await tester.pumpAndSettle();
      more(expanded: true);
      expect(items, findsNWidgets(2));
      final docs = checkAction(
        tester,
        'crumb-choice-docs',
        'Go to documentation',
        value: 'Level 3',
      );
      final themes = checkAction(tester, 'crumb-choice-themes', 'Go to themes');
      await tester.tap(docs);
      await tester.pumpAndSettle();
      expect(activations, ['home', 'library', 'docs']);
      more(expanded: true);
      await tester.tap(themes);
      await tester.pumpAndSettle();
      expect(activations, ['home', 'library', 'docs', 'themes']);
      more(expanded: true);
      expect(items, findsNWidgets(2));

      await tester.tapAt(const Offset(20, 20), kind: PointerDeviceKind.touch);
      await tester.pumpAndSettle();
      more(expanded: false);
      expect(items, findsNothing);
      expect(find.bySemanticsIdentifier('crumb-choice-docs'), findsNothing);
      expect(find.bySemanticsIdentifier('crumb-choice-themes'), findsNothing);
      expect(activations, ['home', 'library', 'docs', 'themes']);
    });

    testWidgets('works with empty children list', (tester) async {
      await tester.pumpWidget(
        const ShadApp(
          home: Scaffold(
            body: ShadBreadcrumbDropdown(
              items: [],
              child: Text('Empty'),
            ),
          ),
        ),
      );

      expect(find.text('Empty'), findsOneWidget);

      // Should be able to toggle even with no items
      await tester.tap(find.text('Empty'));
      await tester.pumpAndSettle();
    });
  });
}
