import 'dart:ui' show PointerDeviceKind, SemanticsAction;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

void main() {
  Widget host(ShadMenubar menubar) => ShadApp(
    home: Scaffold(body: Center(child: menubar)),
  );

  SemanticsFinder semantics(String identifier) =>
      find.semantics.byPredicate((node) => node.identifier == identifier);

  void expectButton(
    String identifier,
    String label, {
    required bool? expanded,
    bool enabled = true,
  }) {
    final button = semantics(identifier);
    final node = button.evaluate().single;
    expect(node.label, label);
    expect(node.flagsCollection.isButton, isTrue);
    expect(node.flagsCollection.isEnabled.toBoolOrNull(), enabled);
    expect(node.flagsCollection.isExpanded.toBoolOrNull(), expanded);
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

  testWidgets('identified triggers track the open menu and nested dismissal', (
    tester,
  ) async {
    const file = 'fixture-menu-file';
    const edit = 'fixture-menu-edit';
    const disabled = 'fixture-menu-disabled';
    const exportId = 'fixture-menu-file-export';
    const pdf = 'fixture-menu-file-pdf';
    const paste = 'fixture-menu-edit-paste';
    const unavailable = Key('unavailable-action');
    final selection = ShadMenubarController();
    addTearDown(selection.dispose);
    var exports = 0;
    var disabledTaps = 0;

    await tester.pumpWidget(
      host(
        ShadMenubar(
          controller: selection,
          selectOnHover: false,
          items: [
            ShadMenubarItem(
              identifier: file,
              semanticLabel: 'File actions',
              items: [
                ShadContextMenuItem(
                  key: const Key(exportId),
                  identifier: exportId,
                  semanticLabel: 'Export options',
                  items: [
                    ShadContextMenuItem(
                      key: const Key(pdf),
                      identifier: pdf,
                      semanticLabel: 'Export PDF',
                      onPressed: () => exports++,
                      child: const Text('PDF'),
                    ),
                  ],
                  child: const Text('Export'),
                ),
              ],
              child: const Text('File'),
            ),
            const ShadMenubarItem(
              identifier: edit,
              semanticLabel: 'Edit actions',
              items: [
                ShadContextMenuItem(key: Key(paste), child: Text('Paste')),
              ],
              child: Text('Edit'),
            ),
            ShadMenubarItem(
              identifier: disabled,
              semanticLabel: 'Unavailable actions',
              enabled: false,
              onTapDown: (_) => disabledTaps++,
              items: const [
                ShadContextMenuItem(
                  key: unavailable,
                  child: Text('Unavailable'),
                ),
              ],
              child: const Text('Disabled'),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fileLayer = find.byKey(const Key(exportId), skipOffstage: false);
    final nestedLayer = find.byKey(const Key(pdf), skipOffstage: false);
    final editLayer = find.byKey(const Key(paste), skipOffstage: false);
    final disabledTarget = find.bySemanticsIdentifier(disabled);
    expectButton(file, 'File actions', expanded: false);
    expectButton(edit, 'Edit actions', expanded: false);
    expectButton(
      disabled,
      'Unavailable actions',
      expanded: false,
      enabled: false,
    );
    expect(fileLayer, findsNothing);
    expect(editLayer, findsNothing);
    expect(
      tester
          .hitTestOnBinding(tester.getCenter(disabledTarget))
          .path
          .map(
            (entry) => entry.target,
          ),
      contains(tester.renderObject(disabledTarget)),
    );
    await tester.tap(disabledTarget);
    await tester.pumpAndSettle();
    expect(disabledTaps, 0);
    expect(selection.selectedIndex, isNull);
    expect(find.byKey(unavailable, skipOffstage: false), findsNothing);

    await tester.tap(find.bySemanticsIdentifier(edit));
    await tester.pumpAndSettle();
    expectButton(edit, 'Edit actions', expanded: true);
    expectButton(file, 'File actions', expanded: false);
    expect(editLayer, findsOneWidget);
    expect(fileLayer, findsNothing);

    await tester.tap(find.bySemanticsIdentifier(file));
    await tester.pumpAndSettle();
    expectButton(file, 'File actions', expanded: true);
    expectButton(edit, 'Edit actions', expanded: false);
    expect(editLayer, findsNothing);
    expect(fileLayer, findsOneWidget);
    expect(nestedLayer, findsNothing);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.bySemanticsIdentifier(exportId)));
    await tester.pumpAndSettle();
    expect(fileLayer, findsOneWidget);
    expect(nestedLayer, findsOneWidget);
    expectButton(pdf, 'Export PDF', expanded: null);
    expect(exports, 0);

    final choice = find.bySemanticsIdentifier(pdf);
    await mouse.moveTo(tester.getCenter(choice));
    await tester.pumpAndSettle();
    await tester.tap(choice);
    await tester.pumpAndSettle();
    expect(exports, 1);
    expect(fileLayer, findsNothing);
    expect(nestedLayer, findsNothing);
    expect(semantics(pdf).evaluate(), isEmpty);
    expect(selection.selectedIndex, 0);
    expectButton(file, 'File actions', expanded: false);
    expectButton(edit, 'Edit actions', expanded: false);
  });

  testWidgets('omitted metadata preserves the legacy trigger and Escape', (
    tester,
  ) async {
    const empty = 'fixture-menu-empty';
    const choice = Key('legacy-choice');
    await tester.pumpWidget(
      host(
        const ShadMenubar(
          items: [
            ShadMenubarItem(
              items: [ShadContextMenuItem(key: choice, child: Text('Choice'))],
              child: Text('Legacy menu'),
            ),
            ShadMenubarItem(
              identifier: empty,
              semanticLabel: 'No actions',
              items: [],
              child: Text('Empty'),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final legacy = find.semantics
        .byPredicate(
          (node) => node.flagsCollection.isButton && node.identifier.isEmpty,
        )
        .evaluate()
        .single;
    expect(legacy.flagsCollection.isExpanded.toBoolOrNull(), isNull);
    expect(legacy.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
    expect(find.semantics.byLabel('Legacy menu').evaluate(), hasLength(1));
    expectButton(empty, 'No actions', expanded: null);

    final layer = find.byKey(choice, skipOffstage: false);
    await tester.tap(find.text('Legacy menu'));
    await tester.pumpAndSettle();
    expect(layer, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(layer, findsNothing);
  });
}
