import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/button.dart';
import 'package:shadcn_ui/src/components/card.dart';
import 'package:shadcn_ui/src/components/form/fields/input.dart';
import 'package:shadcn_ui/src/components/tabs.dart';
import 'package:shadcn_ui/src/theme/color_scheme/green.dart';
import 'package:shadcn_ui/src/theme/components/decorator.dart';
import 'package:shadcn_ui/src/theme/components/tabs.dart';
import 'package:shadcn_ui/src/theme/data.dart';

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  Widget createColorTestWidget({
    ({Color selected, Color unselected})? themeForegroundColor,
    ({Color selected, Color unselected})? tabForegroundColor,
  }) {
    return ShadApp(
      theme: ShadThemeData(
        colorScheme: const ShadGreenColorScheme.light(),
        brightness: Brightness.light,
        tabsTheme: themeForegroundColor == null
            ? null
            : ShadTabsTheme(
                tabSelectedForegroundColor: themeForegroundColor.selected,
                tabForegroundColor: themeForegroundColor.unselected,
              ),
      ),
      home: Scaffold(
        body: ShadTabs<String>(
          value: 'account',
          tabBarConstraints: const BoxConstraints(maxWidth: 400),
          contentConstraints: const BoxConstraints(maxWidth: 400),
          tabs: [
            ShadTab(
              value: 'account',
              foregroundColor: tabForegroundColor?.unselected,
              selectedForegroundColor: tabForegroundColor?.selected,
              content: ShadCard(
                title: const Text('Account'),
                description: const Text(
                  """Make changes to your account here. Click save when you're done.""",
                ),
                footer: const ShadButton(child: Text('Save changes')),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 16),
                    ShadInputFormField(
                      label: const Text('Name'),
                      initialValue: 'Ale',
                    ),
                    const SizedBox(height: 8),
                    ShadInputFormField(
                      label: const Text('Username'),
                      initialValue: 'nank1ro',
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
              child: const Text('AccountTab'),
            ),
            ShadTab(
              value: 'password',
              foregroundColor: tabForegroundColor?.unselected,
              selectedForegroundColor: tabForegroundColor?.selected,
              content: ShadCard(
                title: const Text('Password'),
                description: const Text(
                  """Change your password here. After saving, you'll be logged out.""",
                ),
                footer: const ShadButton(child: Text('Save password')),
                child: Column(
                  children: [
                    const SizedBox(height: 16),
                    ShadInputFormField(
                      label: const Text('Current password'),
                      obscureText: true,
                    ),
                    const SizedBox(height: 8),
                    ShadInputFormField(
                      label: const Text('New password'),
                      obscureText: true,
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
              child: const Text('PasswordTab'),
            ),
          ],
        ),
      ),
    );
  }

  group('ShadTabs', () {
    testWidgets('identified tab buttons expose selection and switch panels', (
      tester,
    ) async {
      final changes = <String>[];
      final presses = <String>[];
      await tester.pumpWidget(
        createTestWidget(
          ShadTabs<String>(
            value: 'first',
            onChanged: changes.add,
            tabs: [
              const ShadTab(
                value: 'first',
                identifier: 'page-tab-first',
                semanticLabel: 'First tab',
                content: Text('First panel'),
                child: Text('First'),
              ),
              ShadTab(
                value: 'second',
                identifier: 'page-tab-second',
                semanticLabel: 'Second tab',
                onPressed: () => presses.add('second'),
                content: const Text('Second panel'),
                child: const Text('Second'),
              ),
              ShadTab(
                value: 'disabled',
                identifier: 'page-tab-disabled',
                semanticLabel: 'Disabled tab',
                enabled: false,
                onPressed: () => presses.add('disabled'),
                content: const Text('Disabled panel'),
                child: const Text('Disabled'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      void checkTab(
        String key,
        String label, {
        required bool selected,
        bool enabled = true,
      }) {
        final button = find.semantics.byPredicate(
          (node) => node.identifier == 'page-tab-$key',
        );
        final node = button.evaluate().single;
        expect(node.isPartOfNodeMerging, isFalse);
        expect(node.label, label);
        expect(find.semantics.byLabel(label).evaluate(), hasLength(1));
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.flagsCollection.isSelected.toBoolOrNull(), selected);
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
      }

      final firstPanel = find.text('First panel');
      final secondPanel = find.text('Second panel');
      checkTab('first', 'First tab', selected: true);
      checkTab('second', 'Second tab', selected: false);
      expect(firstPanel, findsOneWidget);
      expect(secondPanel, findsNothing);
      final firstPanelElement = tester.element(firstPanel);

      await tester.tap(find.bySemanticsIdentifier('page-tab-second'));
      await tester.pumpAndSettle();
      checkTab('first', 'First tab', selected: false);
      checkTab('second', 'Second tab', selected: true);
      checkTab('disabled', 'Disabled tab', selected: false, enabled: false);
      expect(changes, ['second']);
      expect(presses, ['second']);
      expect(secondPanel, findsOneWidget);
      expect(firstPanel, findsNothing);
      expect(
        tester.element(find.text('First panel', skipOffstage: false)),
        same(firstPanelElement),
      );

      final disabled = find.bySemanticsIdentifier('page-tab-disabled');
      final center = tester.getCenter(disabled);
      expect(
        tester.hitTestOnBinding(center).path.map((entry) => entry.target),
        contains(tester.renderObject(disabled)),
      );
      await tester.tapAt(center);
      await tester.pumpAndSettle();
      checkTab('first', 'First tab', selected: false);
      checkTab('second', 'Second tab', selected: true);
      checkTab('disabled', 'Disabled tab', selected: false, enabled: false);
      expect(changes, ['second']);
      expect(presses, ['second']);
      expect(secondPanel, findsOneWidget);
      expect(firstPanel, findsNothing);
      expect(find.text('Disabled panel'), findsNothing);
    });

    testWidgets('tabs without metadata retain their original semantics', (
      tester,
    ) async {
      var presses = 0;
      await tester.pumpWidget(
        createTestWidget(
          ShadTabs<String>(
            value: 'first',
            tabs: [
              ShadTab(
                value: 'first',
                onPressed: () => presses++,
                child: const Text('Plain tab'),
              ),
            ],
          ),
        ),
      );

      final node = find.semantics
          .byPredicate((node) => node.flagsCollection.isButton)
          .evaluate()
          .single;
      expect(node.identifier, isEmpty);
      expect(node.flagsCollection.isSelected.toBoolOrNull(), isNull);
      expect(node.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
      expect(find.semantics.byLabel('Plain tab').evaluate(), hasLength(1));
      await tester.tap(find.text('Plain tab'));
      expect(presses, 1);
    });

    testWidgets('ShadTabs matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          ShadTabs<String>(
            value: 'account',
            tabBarConstraints: const BoxConstraints(maxWidth: 400),
            contentConstraints: const BoxConstraints(maxWidth: 400),
            tabs: [
              ShadTab(
                value: 'account',
                content: ShadCard(
                  title: const Text('Account'),
                  description: const Text(
                    """Make changes to your account here. Click save when you're done.""",
                  ),
                  footer: const ShadButton(child: Text('Save changes')),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 16),
                      ShadInputFormField(
                        label: const Text('Name'),
                        initialValue: 'Ale',
                      ),
                      const SizedBox(height: 8),
                      ShadInputFormField(
                        label: const Text('Username'),
                        initialValue: 'nank1ro',
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
                child: const Text('Account'),
              ),
              ShadTab(
                value: 'password',
                content: ShadCard(
                  title: const Text('Password'),
                  description: const Text(
                    """Change your password here. After saving, you'll be logged out.""",
                  ),
                  footer: const ShadButton(child: Text('Save password')),
                  child: Column(
                    children: [
                      const SizedBox(height: 16),
                      ShadInputFormField(
                        label: const Text('Current password'),
                        obscureText: true,
                      ),
                      const SizedBox(height: 8),
                      ShadInputFormField(
                        label: const Text('New password'),
                        obscureText: true,
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
                child: const Text('Password'),
              ),
            ],
          ),
        ),
      );

      expect(
        find.byType(ShadTabs<String>),
        matchesGoldenFile('goldens/tabs.png'),
      );
      await tester.pumpAndSettle();
    });

    testWidgets(
      'ShadTabs tab bar decoration respects tabBarConstraints when aligned '
      '(#695)',
      (tester) async {
        await tester.pumpWidget(
          createTestWidget(
            const ShadTabs<String>(
              value: 'first',
              tabBarAlignment: Alignment.center,
              tabBarConstraints: BoxConstraints.tightFor(width: 300),
              tabs: [
                ShadTab<String>(
                  value: 'first',
                  expandContent: true,
                  content: SizedBox(
                    width: double.infinity,
                    child: Placeholder(key: Key('first-content')),
                  ),
                  child: Text('First'),
                ),
                ShadTab<String>(
                  value: 'second',
                  expandContent: true,
                  content: SizedBox(
                    width: double.infinity,
                    child: Placeholder(),
                  ),
                  child: Text('Second'),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final tabsRect = tester.getRect(find.byType(ShadTabs<String>));
        // The tab bar decoration is the ShadDecorator wrapping the tab row
        // (the tabs themselves are decorated too).
        final decorationRect = tester.getRect(
          find.ancestor(
            of: find.widgetWithText(ShadTab<String>, 'First'),
            matching: find.byType(ShadDecorator),
          ),
        );

        // The decoration must be as wide as the tab bar constraints and
        // centered, not stretched to the full width of ShadTabs.
        expect(decorationRect.width, 300);
        expect(decorationRect.center.dx, tabsRect.center.dx);

        // The selected tab content must keep the full width.
        final contentRect = tester.getRect(
          find.byKey(const Key('first-content')),
        );
        expect(contentRect.width, tabsRect.width);
      },
    );

    testWidgets(
      'ShadTabs scrollable tab bar decoration hugs the tabs when aligned '
      '(#695)',
      (tester) async {
        await tester.pumpWidget(
          createTestWidget(
            const ShadTabs<String>(
              value: 'first',
              scrollable: true,
              tabBarAlignment: Alignment.center,
              tabs: [
                ShadTab<String>(value: 'first', child: Text('First')),
                ShadTab<String>(value: 'second', child: Text('Second')),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final tabsRect = tester.getRect(find.byType(ShadTabs<String>));
        final decorationRect = tester.getRect(
          find.ancestor(
            of: find.widgetWithText(ShadTab<String>, 'First'),
            matching: find.byType(ShadDecorator),
          ),
        );

        // Like the non-aligned scrollable tab bar, the decoration wraps the
        // tabs instead of stretching to the full width of ShadTabs.
        expect(decorationRect.width, lessThan(tabsRect.width));
        expect(decorationRect.center.dx, tabsRect.center.dx);
      },
    );

    testWidgets('ShadTab applies the correct color to the button when provided '
        'from ShadTab', (tester) async {
      const redColor = Color(0xFFFF0000);
      const blueColor = Color(0xFF0000FF);
      await tester.pumpWidget(
        createColorTestWidget(
          tabForegroundColor: (selected: blueColor, unselected: redColor),
        ),
      );

      // Test the color of the tab buttons
      final accountTextStyle = tester.widget<DefaultTextStyle>(
        find.widgetWithText(DefaultTextStyle, 'AccountTab').first,
      );
      final passwordTextStyle = tester.widget<DefaultTextStyle>(
        find.widgetWithText(DefaultTextStyle, 'PasswordTab').first,
      );
      expect(accountTextStyle.style.color, blueColor);
      expect(passwordTextStyle.style.color, redColor);

      await tester.pumpAndSettle();
    });

    testWidgets('ShadTab applies the correct color to the button when provided '
        'from ShadTheme', (tester) async {
      const redColor = Color(0xFFFF0000);
      const blueColor = Color(0xFF0000FF);
      await tester.pumpWidget(
        createColorTestWidget(
          themeForegroundColor: (selected: blueColor, unselected: redColor),
        ),
      );

      // Test the color of the tab buttons
      final accountTextStyle = tester.widget<DefaultTextStyle>(
        find.widgetWithText(DefaultTextStyle, 'AccountTab').first,
      );
      final passwordTextStyle = tester.widget<DefaultTextStyle>(
        find.widgetWithText(DefaultTextStyle, 'PasswordTab').first,
      );
      expect(accountTextStyle.style.color, blueColor);
      expect(passwordTextStyle.style.color, redColor);

      await tester.pumpAndSettle();
    });

    testWidgets('ShadTab provided color overrides ShadTheme color', (
      tester,
    ) async {
      const redColor = Color(0xFFFF0000);
      const blueColor = Color(0xFF0000FF);
      const greenColor = Color(0xFF00FF00);
      await tester.pumpWidget(
        createColorTestWidget(
          themeForegroundColor: (selected: redColor, unselected: redColor),
          tabForegroundColor: (selected: blueColor, unselected: greenColor),
        ),
      );

      // Test the color of the tab buttons
      final accountTextStyle = tester.widget<DefaultTextStyle>(
        find.widgetWithText(DefaultTextStyle, 'AccountTab').first,
      );
      final passwordTextStyle = tester.widget<DefaultTextStyle>(
        find.widgetWithText(DefaultTextStyle, 'PasswordTab').first,
      );
      expect(accountTextStyle.style.color, blueColor);
      expect(passwordTextStyle.style.color, greenColor);

      await tester.pumpAndSettle();
    });
  });
}
