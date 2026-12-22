import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/button.dart';
import 'package:shadcn_ui/src/components/context_menu.dart';
import 'package:shadcn_ui/src/utils/gesture_detector.dart';

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  group('identified context menu', () {
    const regionId = 'menu-region';
    const devices = {PointerDeviceKind.touch, PointerDeviceKind.mouse};

    SemanticsFinder semantics(String identifier) =>
        find.semantics.byPredicate((node) => node.identifier == identifier);

    Widget menu({
      required List<Widget> items,
      required bool longPressEnabled,
      Set<PointerDeviceKind> supportedDevices = devices,
    }) => createTestWidget(
      Center(
        child: ShadContextMenuRegion(
          identifier: regionId,
          semanticLabel: 'Document actions',
          longPressEnabled: longPressEnabled,
          tapEnabled: false,
          supportedDevices: supportedDevices,
          items: items,
          child: const SizedBox(
            width: 160,
            height: 72,
            child: Center(child: Text('Right click here')),
          ),
        ),
      ),
    );

    Offset regionCenter(
      WidgetTester tester, {
      required bool longPressEnabled,
      Set<PointerDeviceKind> supportedDevices = devices,
    }) {
      final node = semantics(regionId).evaluate().single;
      expect(node.label, 'Document actions');
      expect(node.flagsCollection.isEnabled.toBoolOrNull(), isNull);
      expect(node.flagsCollection.isExpanded.toBoolOrNull(), isNull);
      expect(node.flagsCollection.isButton, isFalse);
      expect(
        find.semantics
            .descendant(
              of: semantics(regionId),
              matching: find.semantics.byLabel('Right click here'),
            )
            .evaluate(),
        hasLength(1),
      );
      final target = find.bySemanticsIdentifier(regionId);
      final wrapper = tester.widget<Semantics>(target);
      expect(
        tester.widget<ShadContextMenu>(find.byType(ShadContextMenu)).child,
        same(wrapper),
      );
      final detector = wrapper.child! as ShadGestureDetector;
      expect(detector.onTapDown, isNotNull);
      expect(detector.onTap, isNull);
      expect(detector.onSecondaryTapDown, isNotNull);
      expect(detector.onSecondaryTapUp, isNotNull);
      expect(detector.onLongPressStart != null, longPressEnabled);
      expect(detector.onLongPress != null, longPressEnabled);
      expect(detector.supportedDevices, supportedDevices);
      expect(node.rect.size, tester.getSize(target));
      final center = tester.getCenter(target);
      final receiver = find.descendant(
        of: find.byWidget(detector),
        matching: find.byType(RawGestureDetector),
      );
      expect(
        tester.widget<RawGestureDetector>(receiver).gestures.keys,
        longPressEnabled
            ? contains(LongPressGestureRecognizer)
            : isNot(contains(LongPressGestureRecognizer)),
      );
      expect(
        tester.hitTestOnBinding(center).path.map((entry) => entry.target),
        contains(tester.renderObject(receiver)),
      );
      return center;
    }

    Offset itemCenter(
      WidgetTester tester,
      String identifier,
      String label, {
      bool enabled = true,
    }) {
      final node = semantics(identifier).evaluate().single;
      expect(node.label, label);
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.flagsCollection.isEnabled.toBoolOrNull(), enabled);
      final target = find.bySemanticsIdentifier(identifier);
      final caption = tester.widget<Text>(
        find.descendant(
          of: target,
          matching: find.byType(Text),
        ),
      );
      expect(caption.data, isNot(label));
      final button = tester.widget<ShadButton>(
        find.ancestor(
          of: target,
          matching: find.byType(ShadButton),
        ),
      );
      expect(button.identifier, identifier);
      expect(button.semanticLabel, label);
      expect(node.rect.size, tester.getSize(target));
      final receiver = find.descendant(
        of: target,
        matching: find.byType(RawGestureDetector),
      );
      final center = tester.getCenter(target);
      final hit = tester
          .hitTestOnBinding(center)
          .path
          .map((entry) => entry.target);
      expect(hit, contains(tester.renderObject(target)));
      expect(
        hit,
        enabled
            ? contains(tester.renderObject(receiver))
            : isNot(contains(tester.renderObject(receiver))),
      );
      return center;
    }

    testWidgets(
      'stationary touch hold opens before release and enables real choices',
      (
        tester,
      ) async {
        final standardKey = GlobalKey();
        final rawKey = GlobalKey();
        final insetKey = GlobalKey();
        final disabledKey = GlobalKey();
        final choices = <String>[];
        var disabledCalls = 0;
        await tester.pumpWidget(
          menu(
            longPressEnabled: true,
            items: [
              ShadContextMenuItem(
                key: standardKey,
                identifier: 'menu-standard',
                semanticLabel: 'Duplicate document',
                onPressed: () => choices.add('standard'),
                child: const Text('Duplicate'),
              ),
              ShadContextMenuItem.raw(
                key: rawKey,
                variant: ShadContextMenuItemVariant.primary,
                identifier: 'menu-raw',
                semanticLabel: 'Rename document',
                onPressed: () => choices.add('raw'),
                child: const Text('Rename'),
              ),
              ShadContextMenuItem.inset(
                key: insetKey,
                identifier: 'menu-inset',
                semanticLabel: 'Archive document',
                onPressed: () => choices.add('inset'),
                child: const Text('Archive'),
              ),
              ShadContextMenuItem(
                key: disabledKey,
                identifier: 'menu-disabled',
                semanticLabel: 'Delete document',
                enabled: false,
                onTapDown: (_) => disabledCalls++,
                onPressed: () => disabledCalls++,
                child: const Text('Delete'),
              ),
              const ShadContextMenuItem(
                identifier: 'menu-no-callback',
                semanticLabel: 'View document',
                child: Text('View'),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        final center = regionCenter(tester, longPressEnabled: true);

        final primary = await tester.startGesture(center);
        await tester.pump(kPressTimeout);
        expect(standardKey.currentContext, isNull);
        await primary.up();
        await tester.pumpAndSettle();
        expect(standardKey.currentContext, isNull);

        final expectedChoices = <String>[];
        for (final (variant, label, key) in [
          ('standard', 'Duplicate document', standardKey),
          ('raw', 'Rename document', rawKey),
          ('inset', 'Archive document', insetKey),
        ]) {
          final hold = await tester.startGesture(center);
          await tester.pump(kLongPressTimeout);
          await tester.pumpAndSettle();
          expect(key.currentContext, isNotNull);
          expect(choices, expectedChoices);
          await hold.up();
          await tester.pumpAndSettle();
          expect(key.currentContext, isNotNull);
          if (variant == 'standard') {
            itemCenter(tester, 'menu-no-callback', 'View document');
            await tester.tapAt(
              itemCenter(
                tester,
                'menu-disabled',
                'Delete document',
                enabled: false,
              ),
            );
            await tester.pumpAndSettle();
            expect(disabledCalls, 0);
            expect(choices, isEmpty);
            expect(disabledKey.currentContext, isNotNull);
            expect(key.currentContext, isNotNull);
          }
          await tester.tapAt(itemCenter(tester, 'menu-$variant', label));
          await tester.pumpAndSettle();
          expectedChoices.add(variant);
          expect(choices, expectedChoices);
          expect(key.currentContext, isNull);
          expect(disabledKey.currentContext, isNull);
          expect(semantics('menu-$variant').evaluate(), isEmpty);
        }
        expect(disabledCalls, 0);
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );

    testWidgets(
      'secondary mouse opens on its platform edge; disabled hold does not',
      (
        tester,
      ) async {
        final key = GlobalKey();
        var choices = 0;
        await tester.pumpWidget(
          menu(
            longPressEnabled: false,
            items: [
              ShadContextMenuItem(
                key: key,
                identifier: 'menu-copy',
                semanticLabel: 'Copy document',
                onPressed: () => choices++,
                child: const Text('Copy'),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        final center = regionCenter(tester, longPressEnabled: false);
        final touch = await tester.startGesture(center);
        await tester.pump(kLongPressTimeout);
        await tester.pumpAndSettle();
        expect(key.currentContext, isNull);
        await touch.up();
        await tester.pumpAndSettle();
        expect(key.currentContext, isNull);

        final mouse = await tester.startGesture(
          center,
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await tester.pump(kPressTimeout);
        await tester.pumpAndSettle();
        expect(
          key.currentContext,
          defaultTargetPlatform == TargetPlatform.windows ? isNull : isNotNull,
        );
        await mouse.up();
        await tester.pumpAndSettle();
        expect(key.currentContext, isNotNull);
        expect(choices, 0);
        await tester.tapAt(
          itemCenter(tester, 'menu-copy', 'Copy document'),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        expect(choices, 1);
        expect(key.currentContext, isNull);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.linux,
        TargetPlatform.windows,
      }),
    );

    testWidgets('enabled gesture callbacks still obey the device filter', (
      tester,
    ) async {
      final key = GlobalKey();
      const stylusOnly = {PointerDeviceKind.stylus};
      await tester.pumpWidget(
        menu(
          longPressEnabled: true,
          supportedDevices: stylusOnly,
          items: [ShadContextMenuItem(key: key, child: const Text('Copy'))],
        ),
      );
      await tester.pumpAndSettle();
      final center = regionCenter(
        tester,
        longPressEnabled: true,
        supportedDevices: stylusOnly,
      );
      for (final (kind, buttons) in [
        (PointerDeviceKind.touch, kPrimaryButton),
        (PointerDeviceKind.mouse, kSecondaryMouseButton),
      ]) {
        final gesture = await tester.startGesture(
          center,
          kind: kind,
          buttons: buttons,
        );
        await tester.pump(kLongPressTimeout);
        await tester.pumpAndSettle();
        expect(key.currentContext, isNull);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(key.currentContext, isNull);
      }
    });
  });

  group('ShadContextMenuRegion tapEnabled', () {
    Widget buildRegion({
      ShadContextMenuController? controller,
      bool? tapEnabled,
    }) {
      return ShadApp(
        home: Scaffold(
          body: ShadContextMenuRegion(
            controller: controller,
            tapEnabled: tapEnabled,
            items: const [ShadContextMenuItem(child: Text('Item'))],
            child: const SizedBox(width: 200, height: 200, key: Key('target')),
          ),
        ),
      );
    }

    testWidgets(
      'tap opens menu by default on mobile platforms',
      (tester) async {
        final controller = ShadContextMenuController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(buildRegion(controller: controller));
        await tester.pumpAndSettle();

        expect(controller.isOpen, false);
        await tester.tap(
          find.byKey(const Key('target')),
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();
        expect(controller.isOpen, true);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );

    testWidgets(
      'tap does not open menu by default on desktop platforms',
      (tester) async {
        final controller = ShadContextMenuController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(buildRegion(controller: controller));
        await tester.pumpAndSettle();

        expect(controller.isOpen, false);
        await tester.tap(
          find.byKey(const Key('target')),
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();
        expect(controller.isOpen, false);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.linux,
        TargetPlatform.windows,
      }),
    );

    testWidgets(
      'tapEnabled: true opens menu on desktop',
      (tester) async {
        final controller = ShadContextMenuController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          buildRegion(controller: controller, tapEnabled: true),
        );
        await tester.pumpAndSettle();

        expect(controller.isOpen, false);
        await tester.tap(
          find.byKey(const Key('target')),
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();
        expect(controller.isOpen, true);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.linux,
        TargetPlatform.windows,
      }),
    );

    testWidgets(
      'tapEnabled: false prevents tap from opening menu on mobile',
      (tester) async {
        final controller = ShadContextMenuController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          buildRegion(controller: controller, tapEnabled: false),
        );
        await tester.pumpAndSettle();

        expect(controller.isOpen, false);
        await tester.tap(
          find.byKey(const Key('target')),
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();
        expect(controller.isOpen, false);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );

    group('ShadContextMenu', () {
      testWidgets('ShadContextMenu matches goldens', (tester) async {
        await tester.pumpWidget(
          createTestWidget(
            ShadContextMenuRegion(
              constraints: const BoxConstraints(minWidth: 300),
              items: [
                const ShadContextMenuItem.inset(
                  child: Text('Back'),
                ),
                const ShadContextMenuItem.inset(
                  enabled: false,
                  child: Text('Forward'),
                ),
                const ShadContextMenuItem.inset(
                  child: Text('Reload'),
                ),
                const ShadContextMenuItem.inset(
                  trailing: Icon(LucideIcons.chevronRight),
                  items: [
                    ShadContextMenuItem(
                      child: Text('Save Page As...'),
                    ),
                    ShadContextMenuItem(
                      child: Text('Create Shortcut...'),
                    ),
                    ShadContextMenuItem(
                      child: Text('Name Window...'),
                    ),
                    ShadContextMenuItem(
                      child: Text('Developer Tools'),
                    ),
                  ],
                  child: Text('More Tools'),
                ),
                const ShadContextMenuItem(
                  leading: Icon(LucideIcons.check),
                  child: Text('Show Bookmarks Bar'),
                ),
                const ShadContextMenuItem.inset(child: Text('Show Full URLs')),
                const Padding(
                  padding: EdgeInsets.fromLTRB(36, 8, 8, 8),
                  child: Text('People'),
                ),
                ShadContextMenuItem(
                  leading: SizedBox.square(
                    dimension: 16,
                    child: Center(
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                  child: const Text('Pedro Duarte'),
                ),
                const ShadContextMenuItem.inset(child: Text('Colm Tuite')),
              ],
              child: Container(
                width: 300,
                height: 200,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.red),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('Right click here'),
              ),
            ),
          ),
        );

        expect(
          find.byType(ShadContextMenuRegion),
          matchesGoldenFile('goldens/context_menu_region.png'),
        );
      });

      // Regression test for #728.
      testWidgets('opening another menu closes the open one', (tester) async {
        final controllerA = ShadContextMenuController();
        final controllerB = ShadContextMenuController();
        addTearDown(controllerA.dispose);
        addTearDown(controllerB.dispose);

        Widget menu(String label, ShadContextMenuController controller) {
          return ShadContextMenu(
            controller: controller,
            items: [ShadContextMenuItem(child: Text('$label item'))],
            child: GestureDetector(
              onTap: controller.toggle,
              child: Text(label),
            ),
          );
        }

        await tester.pumpWidget(
          createTestWidget(
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 200,
                children: [menu('A', controllerA), menu('B', controllerB)],
              ),
            ),
          ),
        );

        await tester.tap(find.text('A'));
        await tester.pumpAndSettle();
        expect(find.text('A item'), findsOneWidget);

        await tester.tap(find.text('B'));
        await tester.pumpAndSettle();
        expect(find.text('B item'), findsOneWidget);
        expect(find.text('A item'), findsNothing);
      });

      testWidgets('tapping a submenu item keeps the parent menu open', (
        tester,
      ) async {
        final controller = ShadContextMenuController(isOpen: true);
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          createTestWidget(
            Center(
              child: ShadContextMenu(
                controller: controller,
                items: const [
                  ShadContextMenuItem(
                    items: [
                      ShadContextMenuItem(
                        closeOnTap: false,
                        child: Text('Sub item'),
                      ),
                    ],
                    child: Text('More'),
                  ),
                ],
                child: const Text('Trigger'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final gesture = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        addTearDown(gesture.removePointer);
        await gesture.addPointer(location: Offset.zero);
        await gesture.moveTo(tester.getCenter(find.text('More')));
        await tester.pumpAndSettle();
        expect(find.text('Sub item'), findsOneWidget);

        await gesture.moveTo(tester.getCenter(find.text('Sub item')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sub item'));
        await tester.pumpAndSettle();
        expect(controller.isOpen, true);
        expect(find.text('More'), findsOneWidget);
      });
    });
  });
}
