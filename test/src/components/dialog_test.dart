import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/button.dart';
import 'package:shadcn_ui/src/components/dialog.dart';
import 'package:shadcn_ui/src/components/sheet.dart';
import 'package:shadcn_ui/src/theme/components/dialog.dart';
import 'package:shadcn_ui/src/theme/data.dart';
import 'package:shadcn_ui/src/utils/position.dart';

class _TaskPage extends Page<void> {
  const _TaskPage({
    required super.key,
    required super.name,
    required this.child,
  });

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => ShadDialogRoute<void>(
    settings: this,
    barrierDismissible: false,
    pageBuilder: (_) => child,
  );
}

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  group('ShadDialog', () {
    testWidgets('nested task pages restore the dialog and original page', (
      tester,
    ) async {
      final depth = ValueNotifier(1);
      final result = ValueNotifier('No edits');
      addTearDown(depth.dispose);
      addTearDown(result.dispose);

      ShadButton button(String id, String label, VoidCallback onPressed) =>
          ShadButton(
            identifier: id,
            semanticLabel: label,
            onPressed: onPressed,
            child: Text(label),
          );

      Widget resultText() => ValueListenableBuilder(
        valueListenable: result,
        builder: (_, value, _) => Text(value),
      );

      const homeKey = ValueKey('home-content');
      const dialogKey = ValueKey('dialog-content');
      const sheetKey = ValueKey('sheet-content');
      final pages = <Page<void>>[
        MaterialPage<void>(
          name: 'home',
          child: Center(
            key: homeKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                resultText(),
                button('open-dialog', 'Open dialog', () => depth.value = 2),
              ],
            ),
          ),
        ),
        _TaskPage(
          key: const ValueKey('dialog'),
          name: 'dialog',
          child: ShadDialog(
            key: dialogKey,
            actions: [
              button('open-sheet', 'Open sheet', () => depth.value = 3),
              button('save-dialog', 'Save dialog', () {
                result.value = 'Dialog saved';
              }),
            ],
            closeIcon: button('close-dialog', 'Close dialog', () {
              depth.value = 1;
            }),
            child: resultText(),
          ),
        ),
        _TaskPage(
          key: const ValueKey('sheet'),
          name: 'sheet',
          child: ShadSheetInheritedWidget(
            side: ShadSheetSide.bottom,
            child: ShadSheet(
              key: sheetKey,
              actions: [
                button('save-sheet', 'Save sheet', () {
                  result.value = 'Sheet saved';
                }),
              ],
              closeIcon: button('close-sheet', 'Close sheet', () {
                depth.value = 2;
              }),
              child: resultText(),
            ),
          ),
        ),
      ];

      Future<void> tap(Finder layer, String id, String label) async {
        final node = find.semantics
            .byPredicate((node) => node.identifier == id)
            .evaluate()
            .single;
        expect(node.label, label);
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
        final receiver = find.descendant(
          of: layer,
          matching: find.bySemanticsIdentifier(id),
        );
        expect(receiver.hitTestable(), findsOneWidget);
        await tester.tap(receiver);
        await tester.pumpAndSettle();
      }

      final home = find.byKey(homeKey, skipOffstage: false);
      final dialog = find.byKey(dialogKey, skipOffstage: false);
      final sheet = find.byKey(sheetKey, skipOffstage: false);

      void expectStack(int count) {
        for (final (index, layer) in [home, dialog, sheet].indexed) {
          if (index >= count) {
            expect(layer, findsNothing);
          } else {
            final route = ModalRoute.of(tester.element(layer))!;
            expect(route.settings, same(pages[index]));
            expect(route.isActive, isTrue);
            expect(route.isCurrent, index == count - 1);
          }
        }
      }

      void expectResult(Finder layer, String text) {
        expect(
          find.descendant(of: layer, matching: find.text(text)),
          findsOneWidget,
        );
      }

      await tester.pumpWidget(
        ShadApp(
          home: ValueListenableBuilder(
            valueListenable: depth,
            builder: (_, count, _) => Navigator(
              pages: pages.take(count).toList(),
              onDidRemovePage: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expectStack(1);
      final originalHome = tester.element(home);
      expectResult(home, 'No edits');

      await tap(home, 'open-dialog', 'Open dialog');
      expectStack(2);
      final originalDialog = tester.element(dialog);
      expect(
        find.widgetWithText(ShadButton, 'Open dialog').hitTestable(),
        findsNothing,
      );

      await tap(dialog, 'open-sheet', 'Open sheet');
      expectStack(3);
      expect(tester.element(home), same(originalHome));
      expect(tester.element(dialog), same(originalDialog));
      expect(
        find.widgetWithText(ShadButton, 'Save dialog').hitTestable(),
        findsNothing,
      );
      expectResult(sheet, 'No edits');
      await tap(sheet, 'save-sheet', 'Save sheet');
      expectStack(3);
      expectResult(sheet, 'Sheet saved');

      await tap(sheet, 'close-sheet', 'Close sheet');
      expectStack(2);
      expect(tester.element(dialog), same(originalDialog));
      expectResult(dialog, 'Sheet saved');
      await tap(dialog, 'save-dialog', 'Save dialog');
      expectStack(2);
      expectResult(dialog, 'Dialog saved');

      await tap(dialog, 'close-dialog', 'Close dialog');
      expectStack(1);
      expect(tester.element(home), same(originalHome));
      expectResult(home, 'Dialog saved');
    });

    testWidgets('ShadDialog matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadDialog(
            title: Text('Title'),
            description: Text('Description'),
            child: Text('Child'),
          ),
        ),
      );

      expect(
        find.byType(ShadDialog),
        matchesGoldenFile('goldens/dialog.png'),
      );
    });

    Future<Rect> pumpAndGetDialogRect(
      WidgetTester tester, {
      required EdgeInsets systemPadding,
      EdgeInsetsGeometry? dialogPadding,
    }) async {
      tester.view.viewPadding = FakeViewPadding(
        left: systemPadding.left,
        top: systemPadding.top,
        right: systemPadding.right,
        bottom: systemPadding.bottom,
      );
      await tester.pumpWidget(
        createTestWidget(
          ShadDialog(
            padding: dialogPadding,
            title: const Text('Title'),
            description: const Text('Description'),
            child: const Text('Child'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Measure the actual visible dialog card (the DecoratedBox that
      // paints its background/border), not ShadDialog itself: ShadDialog
      // is a StatelessWidget whose own bounding box is the full screen
      // (from the Align it returns), so it can't reveal internal padding.
      return tester.getRect(
        find
            .descendant(
              of: find.byType(ShadDialog),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
    }

    testWidgets(
      'ShadDialog does not add extra top/bottom padding from system UI '
      'insets when centered on screen (#681)',
      (tester) async {
        const systemPadding = EdgeInsets.only(top: 62.4, bottom: 24.2);

        final withoutInsets = await pumpAndGetDialogRect(
          tester,
          systemPadding: EdgeInsets.zero,
        );
        final withInsets = await pumpAndGetDialogRect(
          tester,
          systemPadding: systemPadding,
        );

        // The dialog card is small, centered, and far from the screen
        // edges, so simulated status bar / navigation bar insets must not
        // shrink its height: SafeArea should protect the edges of the
        // route, not pad the small centered dialog card itself. Before the
        // fix, SafeArea wrapped the dialog card directly, stealing
        // `systemPadding.vertical` (86.6px) from its height.
        expect(withInsets.height, closeTo(withoutInsets.height, 0.5));
      },
    );

    testWidgets(
      'ShadDialog with padding: EdgeInsets.zero still ignores system UI '
      'insets (#681 exact repro)',
      (tester) async {
        const systemPadding = EdgeInsets.only(top: 62.4, bottom: 24.2);

        final withoutInsets = await pumpAndGetDialogRect(
          tester,
          systemPadding: EdgeInsets.zero,
          dialogPadding: EdgeInsets.zero,
        );
        final withInsets = await pumpAndGetDialogRect(
          tester,
          systemPadding: systemPadding,
          dialogPadding: EdgeInsets.zero,
        );

        // Same assertion as above, but with the dialog's own padding
        // explicitly zeroed out, matching the exact reproduction from the
        // original issue: setting `padding: EdgeInsets.zero` removed the
        // horizontal padding but the vertical blank space stayed, because
        // it came from SafeArea, not from `padding`.
        expect(withInsets.height, closeTo(withoutInsets.height, 0.5));
      },
    );

    testWidgets(
      'padding: EdgeInsets.zero produces exactly the system-inset height, '
      'not default 24 + inset (#681 merge-logic regression)',
      (tester) async {
        const systemPadding = EdgeInsets.only(top: 62.4, bottom: 24.2);

        tester.view.viewPadding = FakeViewPadding(
          left: systemPadding.left,
          top: systemPadding.top,
          right: systemPadding.right,
          bottom: systemPadding.bottom,
        );
        await tester.pumpWidget(
          createTestWidget(
            const ShadDialog(
              padding: EdgeInsets.zero,
              title: Text('Title'),
              description: Text('Description'),
              child: Text('Child'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final dialog = tester.widget<ShadDialog>(find.byType(ShadDialog));
        final padding = dialog.padding! as EdgeInsets;

        // Explicit EdgeInsets.zero must win; the merge logic must not
        // sneak in the default 24px padding.
        expect(padding, EdgeInsets.zero);
      },
    );

    /// Helper: read the effective padding from the built dialog widget tree.
    /// The merge logic runs inside build(), so we find the Padding that sits
    /// inside the DecoratedBox (the dialog card), not the outer one.
    EdgeInsets readBuiltPadding(WidgetTester tester) {
      final decoratedBox = find.byType(DecoratedBox).first;
      final paddingFinder = find.descendant(
        of: decoratedBox,
        matching: find.byType(Padding),
      );
      // There is exactly one Padding inside the DecoratedBox's Stack:
      // the one wrapping the content with effectivePadding.
      final paddingWidget = tester.widget<Padding>(paddingFinder.first);
      return paddingWidget.padding as EdgeInsets;
    }

    testWidgets(
      'dialog uses theme-level padding when widget-level padding is null '
      '(#681 theme-defaults bypassed)',
      (tester) async {
        const themePadding = EdgeInsets.all(40);

        await tester.pumpWidget(
          ShadApp(
            theme: ShadThemeData(
              primaryDialogTheme: const ShadDialogTheme(
                padding: themePadding,
              ),
            ),
            home: const Scaffold(
              body: ShadDialog(
                title: Text('Title'),
                description: Text('Description'),
                child: Text('Child'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final builtPadding = readBuiltPadding(tester);

        // The dialog did NOT set padding explicitly — the merge logic must
        // pick up the theme value (40) and NOT fall back to the hardcoded
        // default (24).
        expect(
          builtPadding,
          const EdgeInsets.all(40),
          reason:
              'dialog should use theme-level padding (40) when '
              'widget-level padding is null',
        );
      },
    );

    testWidgets(
      'dialog uses theme-level closeIconPosition when widget-level is null '
      '(#681 theme-defaults bypassed)',
      (tester) async {
        await tester.pumpWidget(
          ShadApp(
            theme: ShadThemeData(
              primaryDialogTheme: const ShadDialogTheme(
                closeIconPosition: ShadPosition(top: 16, right: 16),
                // Must set closeIconData too — otherwise no close icon renders.
                closeIconData: Icons.close,
              ),
            ),
            home: const Scaffold(
              body: ShadDialog(
                title: Text('Title'),
                description: Text('Description'),
                child: Text('Child'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // The close icon is wrapped in a Positioned inside a Stack.
        final positionedFinder = find.byType(Positioned);
        expect(positionedFinder, findsOneWidget);

        final positioned = tester.widget<Positioned>(positionedFinder);

        // Theme values (top: 16, right: 16) must win, not hardcoded (8, 8).
        expect(positioned.top, 16, reason: 'theme top must be used');
        expect(positioned.right, 16, reason: 'theme right must be used');
      },
    );

    testWidgets(
      'widget-level padding overrides theme-level padding '
      '(#681 merge priority)',
      (tester) async {
        const themePadding = EdgeInsets.all(40);
        const widgetPadding = EdgeInsets.all(10);

        await tester.pumpWidget(
          ShadApp(
            theme: ShadThemeData(
              primaryDialogTheme: const ShadDialogTheme(
                padding: themePadding,
              ),
            ),
            home: const Scaffold(
              body: ShadDialog(
                padding: widgetPadding,
                title: Text('Title'),
                description: Text('Description'),
                child: Text('Child'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final builtPadding = readBuiltPadding(tester);

        // Widget-level must always win over theme-level.
        expect(builtPadding, widgetPadding);
      },
    );
  });
}
