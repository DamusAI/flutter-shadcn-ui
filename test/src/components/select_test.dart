import 'dart:async';
import 'dart:collection';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class _TrackedSelection extends ShadSelectController<int> {
  _TrackedSelection({super.initialValue});

  bool get isObserved => hasListeners;
}

class _TrackedPopup extends ShadPopoverController {
  bool get isObserved => hasListeners;
}

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  group('ShadSelect', () {
    testWidgets('ShadSelect matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          ShadSelect<String>(
            placeholder: const Text('Select a fruit'),
            options: [
              const Padding(
                padding: EdgeInsets.fromLTRB(32, 6, 6, 6),
                child: Text(
                  'Fruits',
                ),
              ),
              ...['apple', 'banana', 'watermelon'].map(
                (fruit) => ShadOption(
                  value: fruit,
                  child: Text(fruit),
                ),
              ),
            ],
            selectedOptionBuilder: (context, value) => Text(value),
          ),
        ),
      );

      expect(
        find.byType(ShadSelect<String>),
        matchesGoldenFile('goldens/select.png'),
      );
    });

    // Regression: the scroll-to-top/bottom buttons start animateToTop/
    // animateToBottom on hover, but each opens with a 200ms delay and then
    // awaits a scroll step per loop iteration. If the overlay (and its scroll
    // view) is torn down in between — the popover closing mid-animation — the
    // ScrollController has no attached position, so reading `.offset` /
    // `.position` threw `StateError('Bad state: No element')` out of the async
    // loop, unguarded (unlike the scroll listener, which checks `hasClients`).
    // https://github.com/nank1ro/flutter-shadcn-ui/issues/686
    Future<void> pumpSelect(WidgetTester tester) async {
      await tester.pumpWidget(
        createTestWidget(
          ShadSelect<String>(
            placeholder: const Text('Select a fruit'),
            options: [
              'apple',
              'banana',
              'watermelon',
            ].map((f) => ShadOption(value: f, child: Text(f))).toList(),
            selectedOptionBuilder: (context, value) => Text(value),
          ),
        ),
      );
    }

    testWidgets(
      'animateToTop is safe when the scroll view is detached (#686)',
      (tester) async {
        await pumpSelect(tester);
        final state = tester.state<ShadSelectState<String>>(
          find.byType(ShadSelect<String>),
        );
        // Popover never opened -> controller has no attached position, exactly
        // like the state left behind when the popover closes mid-animation.
        expect(state.scrollController.hasClients, isFalse);

        state.shouldAnimateToTop = true;
        unawaited(state.animateToTop());
        await tester.pump(const Duration(milliseconds: 250));

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'animateToBottom is safe when the scroll view is detached (#686)',
      (tester) async {
        await pumpSelect(tester);
        final state = tester.state<ShadSelectState<String>>(
          find.byType(ShadSelect<String>),
        );
        expect(state.scrollController.hasClients, isFalse);

        state.shouldAnimateToBottom = true;
        unawaited(state.animateToBottom());
        await tester.pump(const Duration(milliseconds: 250));

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('ShadSelect completed trigger', () {
    const id = 'completion-select';
    const hold = Duration(milliseconds: 150);
    const firstOption = ShadOption<int>(value: 1, child: Text('First'));
    const disabledOption = ShadOption<int>(
      identifier: 'disabled-choice',
      semanticLabel: 'Disabled choice',
      enabled: false,
      value: 2,
      child: Text('Disabled'),
    );
    final trigger = find.byType(ShadSelect<int>);

    Widget control({
      bool? complete,
      bool enabled = true,
      String identifier = id,
      Key? key,
      bool search = false,
      FocusNode? focus,
      FocusNode? searchFocus,
      ShadPopoverController? popup,
      ShadSelectController<int>? controller,
      VoidCallback? action,
      ValueChanged<int?>? changed,
    }) {
      Widget text(BuildContext context, int value) => Text('Selected $value');
      const placeholder = Text('Choose');
      const options = [firstOption, disabledOption];
      return Align(
        alignment: Alignment.topLeft,
        child: search
            ? ShadSelect<int>.withSearch(
                key: key,
                activateOnTap: complete ?? false,
                enabled: enabled,
                identifier: identifier,
                semanticLabel: 'Choose a value',
                focusNode: focus,
                searchFocusNode: searchFocus,
                popoverController: popup,
                controller: controller,
                selectedOptionBuilder: text,
                placeholder: placeholder,
                options: options,
                ensureSelectedVisible: false,
                onSearchChanged: (_) {},
                onPressed: action,
              )
            : complete == null
            ? ShadSelect<int>(
                identifier: identifier,
                semanticLabel: 'Choose a value',
                selectedOptionBuilder: text,
                placeholder: placeholder,
                options: options,
                onPressed: action,
              )
            : ShadSelect<int>(
                key: key,
                activateOnTap: complete,
                enabled: enabled,
                identifier: identifier,
                semanticLabel: 'Choose a value',
                focusNode: focus,
                popoverController: popup,
                controller: controller,
                selectedOptionBuilder: text,
                placeholder: placeholder,
                options: options,
                ensureSelectedVisible: false,
                onPressed: action,
                onChanged: changed,
              ),
      );
    }

    void semanticTap(WidgetTester t) {
      final node = t.getSemantics(find.bySemanticsIdentifier(id));
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), true);
      t.binding.renderViews.single.owner!.semanticsOwner!.performAction(
        node.id,
        SemanticsAction.tap,
      );
    }

    for (final complete in [false, true]) {
      testWidgets('identified trigger hold, cancel and outside-up: $complete', (
        t,
      ) async {
        var calls = 0;
        await t.pumpWidget(
          createTestWidget(
            control(complete: complete ? true : null, action: () => calls++),
          ),
        );
        final point = t.getCenter(trigger);
        final held = await t.startGesture(point);
        await t.pump(hold);
        final afterDown = complete ? 0 : 1;
        expect(calls, afterDown);
        await held.cancel();
        expect(calls, afterDown);

        // The small movement ends outside but remains within tap slop.
        final receiver = find.descendant(
          of: trigger,
          matching: find.byType(RawGestureDetector),
        );
        final box = t.getRect(receiver);
        final edge = Offset(box.right - 1, box.center.dy);
        const movement = Offset(3, 0);
        final target = t.renderObject(receiver);
        expect(
          t.hitTestOnBinding(edge).path.any((e) => e.target == target),
          true,
        );
        expect(
          t
              .hitTestOnBinding(edge + movement)
              .path
              .any((e) => e.target == target),
          false,
        );
        final near = await t.startGesture(edge);
        await t.pump(hold);
        final afterNearDown = complete ? afterDown : afterDown + 1;
        expect(calls, afterNearDown);
        await near.moveBy(movement);
        await near.up();
        expect(calls, afterDown + 1);

        final far = await t.startGesture(point);
        await t.pump(hold);
        await far.moveBy(const Offset(300, 0));
        await far.up();
        expect(calls, complete ? 1 : 3);
      });
    }

    testWidgets('completed trigger loses the real tap arena without acting', (
      t,
    ) async {
      var calls = 0;
      var longPresses = 0;
      await t.pumpWidget(
        createTestWidget(
          GestureDetector(
            onLongPress: () => longPresses++,
            child: control(complete: true, action: () => calls++),
          ),
        ),
      );
      final held = await t.startGesture(t.getCenter(trigger));
      await t.pump(const Duration(milliseconds: 600));
      expect(longPresses, 1);
      await held.up();
      expect(calls, 0);
      await t.tap(trigger, kind: PointerDeviceKind.mouse);
      expect(calls, 1);
    });

    for (final wait in [Duration.zero, hold]) {
      for (final change in [
        'disable and restore',
        'identity',
        'widget key',
        'override',
        'opt out',
        'opt in',
        'variant',
        'selection controller',
        'popup controller',
        'remove and restore',
        'unchanged',
      ]) {
        testWidgets('$change during a press at ${wait.inMilliseconds} ms', (
          t,
        ) async {
          final firstPopup = ShadPopoverController();
          final nextPopup = ShadPopoverController();
          final firstController = ShadSelectController<int>();
          final nextController = ShadSelectController<int>();
          for (final notifier in [
            firstPopup,
            nextPopup,
            firstController,
            nextController,
          ]) {
            addTearDown(notifier.dispose);
          }
          var firstCalls = 0;
          var nextCalls = 0;
          void first() => firstCalls++;
          void next() => nextCalls++;
          Future<void> pump({bool changed = false, bool enabled = true}) =>
              t.pumpWidget(
                createTestWidget(
                  GestureDetector(
                    // Keep the tap arena unresolved until up or the down timer.
                    onHorizontalDragStart: (_) {},
                    child: control(
                      complete: change == 'opt in'
                          ? changed
                          : !(changed && change == 'opt out'),
                      enabled: enabled,
                      identifier: changed && change == 'identity' ? 'new' : id,
                      key: changed && change == 'widget key'
                          ? const ValueKey('new')
                          : null,
                      search: changed && change == 'variant',
                      action: changed && change == 'override' ? next : first,
                      controller: changed && change == 'selection controller'
                          ? nextController
                          : firstController,
                      popup: changed && change == 'popup controller'
                          ? nextPopup
                          : firstPopup,
                    ),
                  ),
                ),
              );
          await pump();
          final held = await t.startGesture(t.getCenter(trigger));
          if (wait != Duration.zero) await t.pump(wait);
          final workedOnDown = change == 'opt in' && wait != Duration.zero;
          expect(firstCalls, workedOnDown ? 1 : 0);
          if (change == 'disable and restore') await pump(enabled: false);
          if (change == 'remove and restore') {
            await t.pumpWidget(createTestWidget(const SizedBox()));
          }
          await pump(changed: true);
          await held.up();
          final expected = workedOnDown || change == 'unchanged' ? 1 : 0;
          expect(firstCalls, expected);
          expect(nextCalls, 0);
          await t.tap(trigger, kind: PointerDeviceKind.mouse);
          expect(firstCalls, expected + (change == 'override' ? 0 : 1));
          expect(nextCalls, change == 'override' ? 1 : 0);
          expect(firstPopup.isOpen, false);
          expect(nextPopup.isOpen, false);
        });
      }
    }

    for (final wait in [Duration.zero, hold]) {
      for (final restore in [false, true]) {
        testWidgets(
          'popup changes at ${wait.inMilliseconds} ms, ABA=$restore',
          (
            t,
          ) async {
            final popup = ShadPopoverController();
            addTearDown(popup.dispose);
            final changes = <bool>[];
            popup.addListener(() => changes.add(popup.isOpen));
            await t.pumpWidget(
              createTestWidget(control(complete: true, popup: popup)),
            );
            final content = t.element(find.text('Choose'));
            final held = await t.startGesture(t.getCenter(trigger));
            if (wait != Duration.zero) await t.pump(wait);
            expect(changes, isEmpty);
            popup.show();
            if (restore) popup.hide();
            if (!restore) await t.pump();
            await held.up();
            expect(changes, [true, if (restore) false]);
            await t.pumpAndSettle();
            expect(t.element(find.text('Choose')), same(content));
            await t.tap(trigger, kind: PointerDeviceKind.mouse);
            expect(changes, [true, if (restore) false, restore]);
          },
        );
      }
    }

    for (final afterFrame in [false, true]) {
      for (final fresh in [false, true]) {
        for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
          testWidgets(
            'popup ABA: ${fresh ? 'fresh' : 'interrupted'} ${kind.name} '
            'down before redraw, up ${afterFrame ? 'after' : 'before'} redraw',
            (t) async {
              final popup = ShadPopoverController();
              final input = FocusNode();
              addTearDown(popup.dispose);
              addTearDown(input.dispose);
              final changes = <bool>[];
              popup.addListener(() => changes.add(popup.isOpen));
              await t.pumpWidget(
                createTestWidget(
                  control(
                    complete: true,
                    search: true,
                    popup: popup,
                    searchFocus: input,
                  ),
                ),
              );
              final receiver = find.descendant(
                of: trigger,
                matching: find.byType(RawGestureDetector),
              );
              final target = t.renderObject(receiver);
              final point = t.getCenter(receiver);
              void cycle() {
                popup
                  ..show()
                  ..hide();
              }

              if (fresh) cycle();
              expect(
                t.hitTestOnBinding(point).path.any((e) => e.target == target),
                true,
              );
              final press = await t.startGesture(point, kind: kind);
              if (!fresh) cycle();
              if (afterFrame) await t.pump();
              expect(changes, [true, false]);
              await press.up();
              expect(changes, [true, false, if (fresh) true]);
              await t.pumpAndSettle();
              expect(changes, [true, false, if (fresh) true]);
              expect(
                input.hasPrimaryFocus,
                fresh && kind == PointerDeviceKind.mouse,
              );
            },
          );
        }
      }
    }

    testWidgets('overlapping down cannot renew an interrupted primary tap', (
      t,
    ) async {
      final popup = ShadPopoverController();
      addTearDown(popup.dispose);
      var calls = 0;
      await t.pumpWidget(
        createTestWidget(
          control(complete: true, popup: popup, action: () => calls++),
        ),
      );
      final point = t.getCenter(trigger);
      final first = await t.startGesture(point);
      popup
        ..show()
        ..hide();
      final second = await t.startGesture(point);
      await second.up();
      await first.up();
      expect(calls, 0);
      await t.tapAt(point, kind: PointerDeviceKind.mouse);
      expect(calls, 1);
    });

    for (final interrupt in [false, true]) {
      testWidgets(
        'popup interruption after up before arena sweep: $interrupt',
        (t) async {
          final popup = ShadPopoverController();
          addTearDown(popup.dispose);
          var calls = 0;
          await t.pumpWidget(
            createTestWidget(
              GestureDetector(
                onTap: () => fail('ancestor won'),
                child: control(
                  complete: true,
                  popup: popup,
                  action: () => calls++,
                ),
              ),
            ),
          );
          final point = t.getCenter(trigger);
          final press = await t.startGesture(point, pointer: 42);
          t.binding.gestureArena.hold(42);
          await press.up();
          expect(calls, 0);
          if (interrupt) {
            popup
              ..show()
              ..hide();
          }
          t.binding.gestureArena.release(42);
          expect(calls, interrupt ? 0 : 1);
          await t.tapAt(point, kind: PointerDeviceKind.mouse);
          expect(calls, interrupt ? 1 : 2);
        },
      );
    }

    testWidgets('legacy trigger content remounts on popup controller swap', (
      t,
    ) async {
      final first = ShadPopoverController();
      final second = ShadPopoverController();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      Future<void> pump(ShadPopoverController popup) => t.pumpWidget(
        createTestWidget(control(complete: false, popup: popup)),
      );
      await pump(first);
      final original = t.element(find.text('Choose'));
      await pump(first);
      expect(t.element(find.text('Choose')), same(original));
      await pump(second);
      expect(t.element(find.text('Choose')), isNot(same(original)));
    });

    testWidgets('a drag rejected before tap down cannot block a fresh tap', (
      t,
    ) async {
      final popup = ShadPopoverController();
      addTearDown(popup.dispose);
      var calls = 0;
      await t.pumpWidget(
        createTestWidget(
          GestureDetector(
            onTap: () => fail('ancestor won'),
            child: control(complete: true, popup: popup, action: () => calls++),
          ),
        ),
      );
      final point = t.getCenter(trigger);
      final drag = await t.startGesture(point);
      await drag.moveBy(const Offset(120, 0));
      popup
        ..show()
        ..hide();
      await t.tapAt(point, kind: PointerDeviceKind.mouse);
      expect(calls, 1);
      await drag.up();
      expect(calls, 1);
    });

    for (final search in [false, true]) {
      for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
        testWidgets('actual focus parity: search=$search, $kind', (t) async {
          final results = <(bool, bool, bool)>[];
          for (final complete in [false, true]) {
            final popup = ShadPopoverController();
            final opener = FocusNode();
            final input = FocusNode();
            addTearDown(popup.dispose);
            addTearDown(opener.dispose);
            addTearDown(input.dispose);
            final changes = <bool>[];
            popup.addListener(() => changes.add(popup.isOpen));
            await t.pumpWidget(
              createTestWidget(
                control(
                  key: ValueKey(complete),
                  complete: complete,
                  search: search,
                  popup: popup,
                  focus: opener,
                  searchFocus: input,
                ),
              ),
            );
            opener.requestFocus();
            await t.pump();
            final held = await t.startGesture(t.getCenter(trigger), kind: kind);
            await t.pump(hold);
            if (complete) {
              expect(changes, isEmpty);
              expect(opener.hasPrimaryFocus, true);
            }
            await held.up();
            await t.pumpAndSettle();
            expect(changes, [true]);
            final content = find.descendant(
              of: find.byType(ShadPortal),
              matching: find.byType(Focus),
            );
            results.add((
              opener.hasPrimaryFocus,
              input.hasPrimaryFocus,
              t
                  .widgetList<Focus>(content)
                  .any((w) => w.focusNode?.hasPrimaryFocus ?? false),
            ));
          }
          expect(results.last, results.first);
          expect(results.last, (
            false,
            search && kind == PointerDeviceKind.mouse,
            true,
          ));
        });
      }
    }

    testWidgets(
      'touch and mouse completions do not reuse device or double toggle',
      (
        t,
      ) async {
        final popup = ShadPopoverController();
        final input = FocusNode();
        addTearDown(popup.dispose);
        addTearDown(input.dispose);
        final changes = <bool>[];
        popup.addListener(() => changes.add(popup.isOpen));
        await t.pumpWidget(
          createTestWidget(
            control(
              complete: true,
              search: true,
              popup: popup,
              searchFocus: input,
            ),
          ),
        );
        final point = t.getCenter(trigger);
        await t.tapAt(point);
        await t.tapAt(point, kind: PointerDeviceKind.mouse);
        await t.tapAt(point, kind: PointerDeviceKind.mouse);
        expect(changes, [true, false, true]);
        await t.pumpAndSettle();
        expect(input.hasPrimaryFocus, true);
        await t.tapAt(point, kind: PointerDeviceKind.mouse);
        await t.pumpAndSettle();
        await t.tapAt(point);
        await t.pumpAndSettle();
        expect(changes, [true, false, true, false, true]);
        expect(input.hasPrimaryFocus, false);
      },
    );

    testWidgets('semantics tap alone and after touch uses desktop focus', (
      t,
    ) async {
      final popup = ShadPopoverController();
      final input = FocusNode();
      addTearDown(popup.dispose);
      addTearDown(input.dispose);
      final changes = <bool>[];
      popup.addListener(() => changes.add(popup.isOpen));
      await t.pumpWidget(
        createTestWidget(
          control(
            complete: true,
            search: true,
            popup: popup,
            searchFocus: input,
          ),
        ),
      );
      semanticTap(t);
      await t.pumpAndSettle();
      expect(changes, [true]);
      expect(input.hasPrimaryFocus, true);
      await t.tap(trigger);
      await t.pumpAndSettle();
      semanticTap(t);
      await t.pumpAndSettle();
      expect(changes, [true, false, true]);
      expect(input.hasPrimaryFocus, true);
    });

    testWidgets(
      'keyboard is independent of pointer override and invalidates a hold',
      (
        t,
      ) async {
        final popup = ShadPopoverController();
        final opener = FocusNode();
        final input = FocusNode();
        addTearDown(popup.dispose);
        addTearDown(opener.dispose);
        addTearDown(input.dispose);
        var calls = 0;
        final changes = <bool>[];
        popup.addListener(() => changes.add(popup.isOpen));
        await t.pumpWidget(
          createTestWidget(
            control(
              complete: true,
              search: true,
              popup: popup,
              focus: opener,
              searchFocus: input,
              action: () => calls++,
            ),
          ),
        );
        opener.requestFocus();
        await t.pump();
        final held = await t.startGesture(t.getCenter(trigger));
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
        await held.up();
        expect(input.hasPrimaryFocus, true);
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.sendKeyEvent(LogicalKeyboardKey.space);
        expect(changes, [true]);
        expect(calls, 0);
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        opener.requestFocus();
        await t.pump();
        await t.sendKeyEvent(LogicalKeyboardKey.space);
        expect(changes, [true, false, true]);
        expect(calls, 0);
      },
    );

    testWidgets(
      'semantics override can remove its receiver without a default action',
      (
        t,
      ) async {
        final popup = ShadPopoverController();
        addTearDown(popup.dispose);
        var calls = 0;
        var toggles = 0;
        popup.addListener(() => toggles++);
        late StateSetter update;
        await t.pumpWidget(
          createTestWidget(
            StatefulBuilder(
              builder: (_, state) {
                update = state;
                if (calls > 0) return const SizedBox();
                return control(
                  complete: true,
                  popup: popup,
                  action: () => update(() => calls++),
                );
              },
            ),
          ),
        );
        final held = await t.startGesture(t.getCenter(trigger));
        semanticTap(t);
        expect(calls, 1);
        await t.pump();
        expect(trigger, findsNothing);
        await held.up();
        expect(calls, 1);
        expect(toggles, 0);
      },
    );

    testWidgets(
      'disabled trigger and option have no pointer or semantics effect',
      (
        t,
      ) async {
        final popup = ShadPopoverController();
        addTearDown(popup.dispose);
        var calls = 0;
        final changes = <bool>[];
        final choices = <int?>[];
        popup.addListener(() => changes.add(popup.isOpen));
        await t.pumpWidget(
          createTestWidget(
            control(
              complete: true,
              enabled: false,
              popup: popup,
              action: () => calls++,
            ),
          ),
        );
        final triggerNode = t.getSemantics(find.bySemanticsIdentifier(id));
        expect(triggerNode.flagsCollection.isEnabled.toBoolOrNull(), false);
        expect(
          triggerNode.getSemanticsData().hasAction(SemanticsAction.tap),
          false,
        );
        await t.tapAt(t.getCenter(trigger));
        await t.tapAt(t.getCenter(trigger), kind: PointerDeviceKind.mouse);
        expect(calls, 0);
        expect(changes, isEmpty);
        await t.pumpWidget(
          createTestWidget(
            control(
              complete: true,
              popup: popup,
              changed: choices.add,
            ),
          ),
        );
        await t.tap(trigger);
        await t.pumpAndSettle();
        final option = find.bySemanticsIdentifier('disabled-choice');
        final optionNode = t.getSemantics(option);
        expect(optionNode.flagsCollection.isEnabled.toBoolOrNull(), false);
        expect(
          optionNode.getSemanticsData().hasAction(SemanticsAction.tap),
          false,
        );
        await t.tapAt(t.getCenter(option));
        await t.tapAt(t.getCenter(option), kind: PointerDeviceKind.mouse);
        await t.pumpAndSettle();
        expect(choices, isEmpty);
        expect(changes, [true]);
        await t.tap(find.text('First'));
        expect(choices, [1]);
        expect(changes, [true, false]);
      },
    );
  });

  group('ShadSelect semantics', () {
    SemanticsNode node(String id, String label) {
      final result = find.semantics
          .byPredicate((node) => node.identifier == id)
          .evaluate()
          .single;
      expect(result.isPartOfNodeMerging, isFalse);
      expect(result.label, label);
      return result;
    }

    void trigger(
      String id,
      String value, {
      required bool expanded,
      bool enabled = true,
    }) {
      final result = node(id, 'Choose a fruit');
      expect(result.value, value);
      expect(result.flagsCollection.isButton, isTrue);
      expect(result.flagsCollection.isExpanded.toBoolOrNull(), expanded);
      expect(result.flagsCollection.isEnabled.toBoolOrNull(), enabled);
      expect(result.flagsCollection.isSelected.toBoolOrNull(), isNull);
      expect(result.getSemanticsData().hasAction(SemanticsAction.tap), enabled);
    }

    void option(int value, {required bool selected, bool enabled = true}) {
      final result = node('fruit-$value', 'Fruit $value');
      expect(result.flagsCollection.isSelected.toBoolOrNull(), selected);
      expect(result.flagsCollection.isEnabled.toBoolOrNull(), enabled);
      expect(result.flagsCollection.isExpanded.toBoolOrNull(), isNull);
      expect(result.getSemanticsData().hasAction(SemanticsAction.tap), enabled);
    }

    Finder receiver(WidgetTester tester, String id) {
      final target = find.bySemanticsIdentifier(id);
      final gesture = find.descendant(
        of: target,
        matching: find.byType(ShadGestureDetector),
      );
      expect(gesture, findsOneWidget);
      expect(tester.getCenter(target), tester.getCenter(gesture));
      return target;
    }

    String selectedFruit(Set<int> values) =>
        values.isEmpty ? 'No fruit' : values.map((v) => 'Fruit $v').join(', ');

    ShadOption<int> fruit(int i, {bool enabled = true}) => ShadOption(
      key: ValueKey(i),
      identifier: 'fruit-$i',
      semanticLabel: 'Fruit $i',
      enabled: enabled,
      value: i,
      child: Text('Menu row $i'),
    );

    testWidgets('lazy options are real receivers only in the open portal', (
      tester,
    ) async {
      final built = <int>{};
      final changes = <int?>[];
      const far = 47;
      const layerHeader = ValueKey('fruit-popup');
      final layer = find.byKey(layerHeader, skipOffstage: false);
      final distant = find.byKey(const ValueKey(far), skipOffstage: false);

      await tester.pumpWidget(
        createTestWidget(
          Align(
            alignment: Alignment.topLeft,
            child: ShadSelect<int>(
              identifier: 'fruit-select',
              semanticLabel: 'Choose a fruit',
              semanticValueBuilder: selectedFruit,
              selectedOptionBuilder: (_, value) => Text('Display only $value'),
              initialValue: 0,
              onChanged: changes.add,
              minWidth: 180,
              maxWidth: 220,
              maxHeight: 180,
              header: const Text('Options', key: layerHeader),
              ensureSelectedVisible: false,
              showScrollToBottomChevron: false,
              showScrollToTopChevron: false,
              itemCount: 60,
              optionsBuilder: (_, i) {
                built.add(i);
                return fruit(i);
              },
            ),
          ),
        ),
      );
      final opener = receiver(tester, 'fruit-select');
      trigger('fruit-select', 'Fruit 0', expanded: false);
      expect(find.text('Display only 0'), findsOneWidget);
      expect(find.byType(ShadOption<int>, skipOffstage: false), findsNothing);
      expect(layer, findsNothing);
      expect(built, isEmpty);

      await tester.tap(opener);
      await tester.pumpAndSettle();
      trigger('fruit-select', 'Fruit 0', expanded: true);
      expect(layer, findsOneWidget);
      expect(find.byType(ListView), findsOneWidget);
      expect(find.byKey(const ValueKey(0)), findsOneWidget);
      option(0, selected: true);
      expect(built, isNot(contains(far)));
      expect(distant, findsNothing);

      Future<void> reveal() async {
        await tester.scrollUntilVisible(distant, 95);
        await tester.pumpAndSettle();
        expect(distant, findsOneWidget);
        expect(built, contains(far));
      }

      await reveal();
      option(far, selected: false);
      await tester.tap(receiver(tester, 'fruit-$far'));
      await tester.pumpAndSettle();
      expect(changes, [far]);
      trigger('fruit-select', 'Fruit $far', expanded: false);
      expect(find.text('Display only $far'), findsOneWidget);
      expect(find.byType(ShadOption<int>, skipOffstage: false), findsNothing);
      expect(find.byType(ListView, skipOffstage: false), findsNothing);
      expect(layer, findsNothing);

      await tester.tap(opener);
      await tester.pumpAndSettle();
      trigger('fruit-select', 'Fruit $far', expanded: true);
      option(0, selected: false);
      expect(distant, findsNothing);
      await reveal();
      option(far, selected: true);
      expect(changes, [far]);
      await tester.tapAt(const Offset(700, 500));
      await tester.pumpAndSettle();
      trigger('fruit-select', 'Fruit $far', expanded: false);
      expect(layer, findsNothing);
    });

    for (final variant in ShadSelectVariant.values) {
      testWidgets('${variant.name} constructor forwards trigger metadata', (
        tester,
      ) async {
        final changes = <Object?>[];
        final queries = <String>[];
        const placeholder = Text('Select fruit');
        final options = [fruit(1), fruit(2)];
        final primary = variant == ShadSelectVariant.primary;
        final multiple =
            variant == ShadSelectVariant.multiple ||
            variant == ShadSelectVariant.multipleWithSearch;
        Widget display(BuildContext _, int value) => Text('Single $value');
        Widget displays(BuildContext _, List<int> values) =>
            Text('Multi $values');
        final select = switch (variant) {
          ShadSelectVariant.primary => ShadSelect<int>.raw(
            variant: variant,
            identifier: 'variant-select',
            semanticLabel: 'Choose a fruit',
            semanticValueBuilder: selectedFruit,
            placeholder: placeholder,
            options: options,
            onChanged: changes.add,
            selectedOptionBuilder: display,
          ),
          ShadSelectVariant.search => ShadSelect<int>.withSearch(
            identifier: 'variant-select',
            semanticLabel: 'Choose a fruit',
            semanticValueBuilder: selectedFruit,
            placeholder: placeholder,
            options: options,
            onChanged: changes.add,
            onSearchChanged: queries.add,
            selectedOptionBuilder: display,
          ),
          ShadSelectVariant.multiple => ShadSelect<int>.multiple(
            identifier: 'variant-select',
            semanticLabel: 'Choose a fruit',
            semanticValueBuilder: selectedFruit,
            placeholder: placeholder,
            options: options,
            onChanged: changes.add,
            selectedOptionsBuilder: displays,
          ),
          ShadSelectVariant.multipleWithSearch =>
            ShadSelect<int>.multipleWithSearch(
              identifier: 'variant-select',
              semanticLabel: 'Choose a fruit',
              semanticValueBuilder: selectedFruit,
              placeholder: placeholder,
              options: options,
              onChanged: changes.add,
              onSearchChanged: queries.add,
              selectedOptionsBuilder: displays,
            ),
        };
        await tester.pumpWidget(
          createTestWidget(Align(alignment: Alignment.topLeft, child: select)),
        );
        trigger('variant-select', 'No fruit', expanded: false);
        await tester.tap(receiver(tester, 'variant-select'));
        await tester.pumpAndSettle();
        trigger('variant-select', 'No fruit', expanded: true);
        if (!primary && variant != ShadSelectVariant.multiple) {
          await tester.enterText(find.byType(EditableText), 'one');
          await tester.pumpAndSettle();
          expect(queries, ['one']);
        }
        await tester.tap(receiver(tester, 'fruit-1'));
        await tester.pumpAndSettle();
        expect(changes, [
          if (multiple) {1} else 1,
        ]);
        trigger('variant-select', 'Fruit 1', expanded: false);
        expect(find.byType(ShadOption<int>, skipOffstage: false), findsNothing);
        if (multiple) {
          await tester.tap(receiver(tester, 'variant-select'));
          await tester.pumpAndSettle();
          await tester.tap(receiver(tester, 'fruit-2'));
          await tester.pumpAndSettle();
          expect(changes, [
            {1},
            {1, 2},
          ]);
          trigger('variant-select', 'Fruit 1, Fruit 2', expanded: false);
        }
      });
    }

    testWidgets(
      'option and trigger refuse disabled pointer and keyboard input',
      (
        tester,
      ) async {
        final disabledTrigger = FocusNode();
        final activeTrigger = FocusNode();
        addTearDown(disabledTrigger.dispose);
        addTearDown(activeTrigger.dispose);
        final activeChanges = <int?>[];
        final disabledChanges = <int?>[];

        await tester.pumpWidget(
          createTestWidget(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShadSelect<int>(
                  identifier: 'disabled-select',
                  semanticLabel: 'Choose a fruit',
                  semanticValueBuilder: selectedFruit,
                  enabled: false,
                  focusNode: disabledTrigger,
                  placeholder: const Text('Disabled'),
                  selectedOptionBuilder: (_, v) => Text('$v'),
                  options: [fruit(3)],
                  onChanged: disabledChanges.add,
                ),
                ShadSelect<int>(
                  identifier: 'active-select',
                  semanticLabel: 'Choose a fruit',
                  semanticValueBuilder: selectedFruit,
                  focusNode: activeTrigger,
                  placeholder: const Text('Active'),
                  selectedOptionBuilder: (_, v) => Text('$v'),
                  options: [fruit(1, enabled: false), fruit(2)],
                  onChanged: activeChanges.add,
                ),
              ],
            ),
          ),
        );

        trigger('disabled-select', 'No fruit', expanded: false, enabled: false);
        await tester.tap(receiver(tester, 'disabled-select'));
        disabledTrigger.requestFocus();
        await tester.pumpAndSettle();
        expect(disabledTrigger.hasFocus, isFalse);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        trigger('disabled-select', 'No fruit', expanded: false, enabled: false);
        expect(find.byType(ShadOption<int>, skipOffstage: false), findsNothing);
        expect(disabledChanges, isEmpty);

        activeTrigger.requestFocus();
        await tester.pumpAndSettle();
        expect(activeTrigger.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        trigger('active-select', 'No fruit', expanded: true);
        option(1, selected: false, enabled: false);
        option(2, selected: false);

        final disabled = receiver(tester, 'fruit-1');
        await tester.tap(disabled);
        await tester.pumpAndSettle();
        trigger('active-select', 'No fruit', expanded: true);
        option(1, selected: false, enabled: false);
        expect(activeChanges, isEmpty);

        FocusNode optionFocus(int key) => tester
            .element(
              find.descendant(
                of: find.byKey(ValueKey(key)),
                matching: find.byType(ShadGestureDetector),
              ),
            )
            .findAncestorWidgetOfExactType<Focus>()!
            .focusNode!;
        optionFocus(1).requestFocus();
        await tester.pumpAndSettle();
        expect(optionFocus(1).hasFocus, isFalse);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(optionFocus(2).hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(activeChanges, [2]);
        trigger('active-select', 'Fruit 2', expanded: false);
        expect(find.byType(ShadOption<int>, skipOffstage: false), findsNothing);
      },
    );

    testWidgets('formatter preserves option membership without write access', (
      tester,
    ) async {
      final fruits = SplayTreeSet<String>(
        (a, b) => a.toLowerCase().compareTo(b.toLowerCase()),
      )..add('Apple');
      final controller = ShadSelectController(initialValue: fruits);
      addTearDown(controller.dispose);
      late Set<String> formatted;
      await tester.pumpWidget(
        createTestWidget(
          ShadSelect<String>.multiple(
            controller: controller,
            identifier: 'fruit-select',
            semanticLabel: 'Choose a fruit',
            semanticValueBuilder: (values) {
              formatted = values;
              return values.contains('apple') ? values.single : 'No fruit';
            },
            selectedOptionsBuilder: (_, values) => Text(values.single),
            options: const [
              ShadOption(
                key: ValueKey('apple'),
                identifier: 'fruit-apple',
                semanticLabel: 'Apple option',
                value: 'apple',
                child: Text('Menu row'),
              ),
            ],
          ),
        ),
      );
      await tester.tap(receiver(tester, 'fruit-select'));
      await tester.pumpAndSettle();
      final apple = node('fruit-apple', 'Apple option');
      expect(apple.flagsCollection.isSelected.toBoolOrNull(), isTrue);
      expect(() => formatted.add('Banana'), throwsUnsupportedError);
      expect(() => formatted.cast<Object>().clear(), throwsUnsupportedError);
      expect(controller.value, same(fruits));
      expect(fruits.single, 'Apple');
      trigger('fruit-select', 'Apple', expanded: true);
    });

    testWidgets('returning to the owned popup does not reopen a stale layer', (
      tester,
    ) async {
      final external = _TrackedPopup();
      addTearDown(external.dispose);
      final queries = <String>[];
      Future<void> mount(ShadPopoverController? popup) async {
        await tester.pumpWidget(
          createTestWidget(
            ShadSelect<int>.withSearch(
              identifier: 'fruit-select',
              semanticLabel: 'Choose a fruit',
              semanticValueBuilder: selectedFruit,
              popoverController: popup,
              initialValue: 1,
              selectedOptionBuilder: (_, v) => Text('Picked $v'),
              options: [fruit(1)],
              onSearchChanged: queries.add,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      void expectPopup({required bool open}) {
        trigger('fruit-select', 'Fruit 1', expanded: open);
        final count = open ? findsOneWidget : findsNothing;
        expect(find.byType(EditableText, skipOffstage: false), count);
        expect(find.byType(ShadOption<int>, skipOffstage: false), count);
        expect(queries, isEmpty);
      }

      await mount(null);
      await tester.tap(receiver(tester, 'fruit-select'));
      await tester.pumpAndSettle();
      expectPopup(open: true);
      await mount(external);
      expect(external.isObserved, isTrue);
      expectPopup(open: false);
      await mount(null);
      expect(external.isObserved, isFalse);
      expect(external.isOpen, isFalse);
      expectPopup(open: false);

      await tester.tap(receiver(tester, 'fruit-select'));
      await tester.pumpAndSettle();
      expectPopup(open: true);
      option(1, selected: true);
      external.show();
      await mount(external);
      expectPopup(open: true);
      await mount(null);
      expectPopup(open: false);
      expect(external.isOpen, isTrue);
      expect(external.isObserved, isFalse);
    });

    testWidgets('open options and trigger follow replacement controllers', (
      tester,
    ) async {
      final first = _TrackedSelection();
      final next = _TrackedSelection(initialValue: {2});
      final firstPopup = _TrackedPopup();
      final nextPopup = _TrackedPopup();
      for (final controller in [first, next, firstPopup, nextPopup]) {
        addTearDown(controller.dispose);
      }
      final queries = <String>[];
      final changes = <int?>[];
      Future<void> mount(
        ShadSelectController<int>? selection,
        ShadPopoverController? popup,
      ) async {
        await tester.pumpWidget(
          createTestWidget(
            Align(
              alignment: Alignment.topLeft,
              child: ShadSelect<int>.withSearch(
                identifier: 'controlled-select',
                semanticLabel: 'Choose a fruit',
                semanticValueBuilder: selectedFruit,
                controller: selection,
                popoverController: popup,
                initialValue: 1,
                placeholder: const Text('Select fruit'),
                selectedOptionBuilder: (_, v) => Text('Picked $v'),
                options: [fruit(1), fruit(2)],
                onChanged: changes.add,
                onSearchChanged: queries.add,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await mount(first, firstPopup);
      trigger('controlled-select', 'No fruit', expanded: false);
      firstPopup.show();
      await tester.pumpAndSettle();
      option(1, selected: false);
      first.value = {1};
      await tester.pumpAndSettle();
      trigger('controlled-select', 'Fruit 1', expanded: true);
      option(1, selected: true);

      await mount(next, firstPopup);
      trigger('controlled-select', 'Fruit 2', expanded: true);
      option(1, selected: false);
      option(2, selected: true);
      expect(first.isObserved, isFalse);
      first.value = {};
      await tester.pumpAndSettle();
      trigger('controlled-select', 'Fruit 2', expanded: true);
      expect(changes, isEmpty);

      await mount(next, nextPopup);
      trigger('controlled-select', 'Fruit 2', expanded: false);
      expect(find.byType(ShadOption<int>, skipOffstage: false), findsNothing);
      expect(firstPopup.isObserved, isFalse);
      firstPopup.hide();
      await tester.pumpAndSettle();
      expect(queries, isEmpty);
      nextPopup.show();
      await tester.pumpAndSettle();
      option(2, selected: true);

      next.value = {1};
      await tester.pumpAndSettle();
      option(1, selected: true);
      option(2, selected: false);
      trigger('controlled-select', 'Fruit 1', expanded: true);
      nextPopup.hide();
      await tester.pumpAndSettle();
      expect(queries, ['']);
      trigger('controlled-select', 'Fruit 1', expanded: false);
      expect(find.byType(ShadOption<int>, skipOffstage: false), findsNothing);

      await mount(null, null);
      expect(next.isObserved, isFalse);
      expect(nextPopup.isObserved, isFalse);
      trigger('controlled-select', 'Fruit 1', expanded: false);
      await tester.tap(receiver(tester, 'controlled-select'));
      await tester.pumpAndSettle();
      option(1, selected: true);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'untagged eager select retains its text and normal activation',
      (
        tester,
      ) async {
        final changes = <int?>[];
        await tester.pumpWidget(
          createTestWidget(
            Align(
              alignment: Alignment.topLeft,
              child: ShadSelect<int>(
                placeholder: const Text('Choose'),
                selectedOptionBuilder: (_, v) => Text('Picked $v'),
                options: const [ShadOption(value: 1, child: Text('One'))],
                onChanged: changes.add,
              ),
            ),
          ),
        );
        final opener = find.semantics
            .byPredicate((node) => node.label == 'Choose')
            .evaluate()
            .single;
        expect(opener.identifier, isEmpty);
        expect(opener.flagsCollection.isExpanded.toBoolOrNull(), isNull);
        expect(opener.flagsCollection.isEnabled.toBoolOrNull(), isNull);
        await tester.tap(find.text('Choose'));
        await tester.pumpAndSettle();
        final item = find.semantics
            .byPredicate((node) => node.label == 'One')
            .evaluate()
            .single;
        expect(item.identifier, isEmpty);
        expect(item.flagsCollection.isSelected.toBoolOrNull(), isNull);
        expect(item.flagsCollection.isEnabled.toBoolOrNull(), isNull);
        await tester.tap(find.text('One'));
        await tester.pumpAndSettle();
        expect(changes, [1]);
        expect(find.text('Picked 1'), findsOneWidget);
      },
    );
  });

  group('ShadSelectMultipleFormField', () {
    /// Returns an iterable of [ShadOption] widgets for the given [fruits].
    Iterable<Widget> fruitOptions(List<String> fruits) {
      return fruits.map((f) => ShadOption<String>(value: f, child: Text(f)));
    }

    testWidgets('onChanged fires on the first selection', (tester) async {
      final changes = <Set<String>?>[];

      await tester.pumpWidget(
        createTestWidget(
          ShadSelectMultipleFormField<String>(
            onChanged: changes.add,
            placeholder: const Text('Select fruits'),
            selectedOptionsBuilder: (context, values) =>
                Text(values.join(', ')),
            options: fruitOptions(['apple', 'banana', 'cherry']),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final selectState = tester.state<ShadSelectState<String>>(
        find.byType(ShadSelect<String>),
      );

      selectState.select('apple');
      await tester.pumpAndSettle();

      expect(changes, hasLength(1));
      expect(changes.last, {'apple'});
    });

    testWidgets(
      'onChanged fires on every subsequent selection (regression)',
      (tester) async {
        final changes = <Set<String>?>[];

        await tester.pumpWidget(
          createTestWidget(
            ShadSelectMultipleFormField<String>(
              onChanged: changes.add,
              placeholder: const Text('Select fruits'),
              selectedOptionsBuilder: (context, values) =>
                  Text(values.join(', ')),
              options: fruitOptions(['apple', 'banana', 'cherry']),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final selectState = tester.state<ShadSelectState<String>>(
          find.byType(ShadSelect<String>),
        );

        selectState.select('apple');
        await tester.pumpAndSettle();
        expect(changes, hasLength(1));
        expect(changes.last, {'apple'});

        // Before the fix this second call was silently ignored because
        // controller.value and form-field value pointed to the same Set.
        selectState.select('banana');
        await tester.pumpAndSettle();
        expect(changes, hasLength(2));
        expect(changes.last, {'apple', 'banana'});

        selectState.select('cherry');
        await tester.pumpAndSettle();
        expect(changes, hasLength(3));
        expect(changes.last, {'apple', 'banana', 'cherry'});
      },
    );

    testWidgets('onChanged fires correctly when deselecting', (tester) async {
      final changes = <Set<String>?>[];

      await tester.pumpWidget(
        createTestWidget(
          ShadSelectMultipleFormField<String>(
            onChanged: changes.add,
            placeholder: const Text('Select fruits'),
            selectedOptionsBuilder: (context, values) =>
                Text(values.join(', ')),
            options: fruitOptions(['apple', 'banana']),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final selectState = tester.state<ShadSelectState<String>>(
        find.byType(ShadSelect<String>),
      );

      selectState.select('apple');
      await tester.pumpAndSettle();
      expect(changes.last, {'apple'});

      selectState.select('banana');
      await tester.pumpAndSettle();
      expect(changes.last, {'apple', 'banana'});

      // Deselect apple.
      selectState.select('apple');
      await tester.pumpAndSettle();
      expect(changes, hasLength(3));
      expect(changes.last, {'banana'});
    });

    testWidgets(
      'form value reflects every selection',
      (tester) async {
        final formKey = GlobalKey<ShadFormState>();

        await tester.pumpWidget(
          createTestWidget(
            ShadForm(
              key: formKey,
              child: ShadSelectMultipleFormField<String>(
                id: 'fruits',
                placeholder: const Text('Select fruits'),
                selectedOptionsBuilder: (context, values) =>
                    Text(values.join(', ')),
                options: fruitOptions(['apple', 'banana', 'cherry']),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final selectState = tester.state<ShadSelectState<String>>(
          find.byType(ShadSelect<String>),
        );

        selectState.select('apple');
        await tester.pumpAndSettle();
        expect(formKey.currentState!.value['fruits'], {'apple'});

        selectState.select('banana');
        await tester.pumpAndSettle();
        expect(formKey.currentState!.value['fruits'], {'apple', 'banana'});
      },
    );
  });

  // https://github.com/nank1ro/flutter-shadcn-ui/issues/734
  group('ShadSelect initialValue and controller', () {
    const options = <Widget>[
      ShadOption(value: 'a', child: Text('a')),
      ShadOption(value: 'b', child: Text('b')),
      ShadOption(value: 'c', child: Text('c')),
    ];

    Widget single({
      required String? initialValue,
      ShadSelectController<String>? controller,
    }) {
      return createTestWidget(
        ShadSelect<String>(
          controller: controller,
          initialValue: initialValue,
          placeholder: const Text('Select'),
          selectedOptionBuilder: (context, value) => Text(value),
          options: options,
        ),
      );
    }

    Widget multiple({
      required Set<String> initialValues,
      ShadSelectController<String>? controller,
    }) {
      return createTestWidget(
        ShadSelect<String>.multiple(
          controller: controller,
          initialValues: initialValues,
          placeholder: const Text('Select'),
          selectedOptionsBuilder: (context, values) => Text(values.join(',')),
          options: options,
        ),
      );
    }

    ShadSelectController<String> internalSelect(WidgetTester tester) {
      return tester
          .state<ShadSelectState<String>>(find.byType(ShadSelect<String>))
          .controller;
    }

    testWidgets(
      'external controller is not overwritten when initialValue changes',
      (tester) async {
        final controller = ShadSelectController<String>(initialValue: {'b'});

        await tester.pumpWidget(
          single(initialValue: 'a', controller: controller),
        );
        expect(controller.value, {'b'});

        await tester.pumpWidget(
          single(initialValue: 'c', controller: controller),
        );
        expect(controller.value, {'b'});

        await tester.pumpWidget(const SizedBox());
        controller.dispose();
      },
    );

    testWidgets('initialValue updates the internal controller', (tester) async {
      await tester.pumpWidget(single(initialValue: 'a'));
      expect(internalSelect(tester).value, {'a'});

      await tester.pumpWidget(single(initialValue: 'c'));
      expect(internalSelect(tester).value, {'c'});
    });

    testWidgets(
      'external controller is not overwritten when initialValues changes',
      (tester) async {
        final controller = ShadSelectController<String>(initialValue: {'b'});

        await tester.pumpWidget(
          multiple(initialValues: {'a'}, controller: controller),
        );
        expect(controller.value, {'b'});

        await tester.pumpWidget(
          multiple(initialValues: {'c'}, controller: controller),
        );
        expect(controller.value, {'b'});

        await tester.pumpWidget(const SizedBox());
        controller.dispose();
      },
    );

    testWidgets('initialValues updates the internal controller', (
      tester,
    ) async {
      await tester.pumpWidget(multiple(initialValues: {'a'}));
      expect(internalSelect(tester).value, {'a'});

      await tester.pumpWidget(multiple(initialValues: {'c'}));
      expect(internalSelect(tester).value, {'c'});
    });

    testWidgets(
      'form field external controller is not overwritten by initialValue',
      (tester) async {
        final controller = ShadSelectController<String>(initialValue: {'b'});

        Widget field(String? initialValue) {
          return createTestWidget(
            ShadSelectFormField<String>(
              controller: controller,
              initialValue: initialValue,
              placeholder: const Text('Select'),
              selectedOptionBuilder: (context, value) => Text(value),
              options: options,
            ),
          );
        }

        await tester.pumpWidget(field('a'));
        expect(controller.value, {'b'});

        await tester.pumpWidget(field('c'));
        expect(controller.value, {'b'});

        await tester.pumpWidget(const SizedBox());
        controller.dispose();
      },
    );

    testWidgets('form field initialValue updates the internal controller', (
      tester,
    ) async {
      Widget field(String? initialValue) {
        return createTestWidget(
          ShadSelectFormField<String>(
            initialValue: initialValue,
            placeholder: const Text('Select'),
            selectedOptionBuilder: (context, value) => Text(value),
            options: options,
          ),
        );
      }

      await tester.pumpWidget(field('a'));

      ShadSelectController<String> internal() {
        return tester
            .state<ShadFormBuilderSelectState<String>>(
              find.byType(ShadSelectFormField<String>),
            )
            .controller;
      }

      expect(internal().value, {'a'});

      await tester.pumpWidget(field('c'));
      expect(internal().value, {'c'});
    });

    testWidgets(
      'form field initialValue on rebuild updates the form value',
      (tester) async {
        final formKey = GlobalKey<ShadFormState>();

        Widget field(String? initialValue) {
          return createTestWidget(
            ShadForm(
              key: formKey,
              child: ShadSelectFormField<String>(
                id: 'fruit',
                initialValue: initialValue,
                placeholder: const Text('Select'),
                selectedOptionBuilder: (context, value) => Text(value),
                options: options,
              ),
            ),
          );
        }

        await tester.pumpWidget(field('a'));
        expect(formKey.currentState!.value['fruit'], 'a');
        expect(find.text('a'), findsOneWidget);

        await tester.pumpWidget(field('c'));
        expect(formKey.currentState!.value['fruit'], 'c');
        expect(find.text('c'), findsOneWidget);
        expect(find.text('a'), findsNothing);
      },
    );

    testWidgets('form field ignores a null initialValue on update', (
      tester,
    ) async {
      final formKey = GlobalKey<ShadFormState>();

      // No placeholder: clearing the selection would throw
      // "placeholder must not be null when value is null".
      Widget field(String? initial) {
        return createTestWidget(
          ShadForm(
            key: formKey,
            initialValue: const {'s': 'b'},
            child: ShadSelectFormField<String>(
              id: 's',
              initialValue: initial,
              options: options,
              selectedOptionBuilder: (context, value) =>
                  Text('selected:$value'),
            ),
          ),
        );
      }

      await tester.pumpWidget(field('a'));
      expect(tester.takeException(), isNull);
      expect(formKey.currentState!.value['s'], 'a');
      expect(find.text('selected:a'), findsOneWidget);

      await tester.pumpWidget(field(null));
      expect(tester.takeException(), isNull);

      final state = tester.state<ShadFormBuilderSelectState<String>>(
        find.byType(ShadSelectFormField<String>),
      );
      expect(state.controller.value, {'a'});
      expect(state.value, 'a');
      expect(formKey.currentState!.value['s'], 'a');
      expect(find.text('selected:a'), findsOneWidget);
    });

    testWidgets('form field shows the form value after its id changes', (
      tester,
    ) async {
      final formKey = GlobalKey<ShadFormState>();
      var id = 'first';

      Widget field() {
        return createTestWidget(
          ShadForm(
            key: formKey,
            initialValue: const {'first': 'a', 'second': 'b'},
            child: ShadSelectFormField<String>(
              id: id,
              options: options,
              selectedOptionBuilder: (context, value) =>
                  Text('selected:$value'),
            ),
          ),
        );
      }

      await tester.pumpWidget(field());
      expect(tester.takeException(), isNull);
      expect(formKey.currentState!.value['first'], 'a');
      expect(find.text('selected:a'), findsOneWidget);

      id = 'second';
      await tester.pumpWidget(field());
      expect(tester.takeException(), isNull);

      final state = tester.state<ShadFormBuilderSelectState<String>>(
        find.byType(ShadSelectFormField<String>),
      );
      expect(state.value, 'b');
      expect(state.controller.value, {'b'});
      expect(formKey.currentState!.value['second'], 'b');
      expect(find.text('selected:b'), findsOneWidget);
      expect(find.text('selected:a'), findsNothing);
    });

    testWidgets(
      'form field id change keeps an external controller selection',
      (tester) async {
        final formKey = GlobalKey<ShadFormState>();
        final controller = ShadSelectController<String>(initialValue: {'a'});
        addTearDown(controller.dispose);
        var id = 'first';
        final changes = <String?>[];

        Widget field() {
          return createTestWidget(
            ShadForm(
              key: formKey,
              initialValue: const {'first': 'a', 'second': 'b'},
              child: ShadSelectFormField<String>(
                id: id,
                controller: controller,
                options: options,
                selectedOptionBuilder: (context, value) =>
                    Text('selected:$value'),
                onChanged: changes.add,
              ),
            ),
          );
        }

        await tester.pumpWidget(field());
        expect(tester.takeException(), isNull);
        expect(controller.value, {'a'});
        expect(formKey.currentState!.value['first'], 'a');
        expect(find.text('selected:a'), findsOneWidget);

        id = 'second';
        await tester.pumpWidget(field());
        expect(tester.takeException(), isNull);
        expect(changes, isEmpty);
        expect(controller.value, {'a'});
        expect(formKey.currentState!.value['second'], 'a');
        expect(find.text('selected:a'), findsOneWidget);
        expect(find.text('selected:b'), findsNothing);

        final state = tester.state<ShadFormBuilderSelectState<String>>(
          find.byType(ShadSelectFormField<String>),
        );
        expect(state.value, 'a');
        expect(state.controller, same(controller));
      },
    );

    testWidgets(
      'parent setState inside onChanged does not throw when initialValue '
      'changes',
      (tester) async {
        final formKey = GlobalKey<ShadFormState>();
        final fieldKey = GlobalKey();
        late StateSetter parentSetState;
        var initialValue = 'a';
        final changes = <String?>[];

        Widget field() {
          return createTestWidget(
            StatefulBuilder(
              builder: (context, setState) {
                parentSetState = setState;
                return ShadForm(
                  key: formKey,
                  child: ShadSelectFormField<String>(
                    key: fieldKey,
                    id: 'fruit',
                    initialValue: initialValue,
                    placeholder: const Text('Select'),
                    selectedOptionBuilder: (context, value) => Text(value),
                    options: options,
                    onChanged: (value) {
                      changes.add(value);
                      // Would throw "setState() called during build" if
                      // didUpdateWidget invoked onChanged synchronously.
                      parentSetState(() {});
                    },
                  ),
                );
              },
            ),
          );
        }

        await tester.pumpWidget(field());
        expect(tester.takeException(), isNull);
        expect(changes, isEmpty);
        expect(formKey.currentState!.value['fruit'], 'a');

        final stateBefore = tester.state<ShadFormBuilderSelectState<String>>(
          find.byKey(fieldKey),
        );

        initialValue = 'c';
        await tester.pumpWidget(field());

        expect(tester.takeException(), isNull);
        expect(changes, isEmpty);
        expect(formKey.currentState!.value['fruit'], 'c');
        expect(
          tester.state<ShadFormBuilderSelectState<String>>(
            find.byKey(fieldKey),
          ),
          same(stateBefore),
        );
        expect(stateBefore.value, 'c');
        expect(find.text('c'), findsOneWidget);
        expect(find.text('a'), findsNothing);
      },
    );

    testWidgets(
      'form field external controller is not overwritten when initialValue '
      'changes',
      (tester) async {
        final controller = ShadSelectController<String>(initialValue: {'b'});
        final formKey = GlobalKey<ShadFormState>();

        Widget field(String? initialValue) {
          return createTestWidget(
            ShadForm(
              key: formKey,
              child: ShadSelectFormField<String>(
                id: 'fruit',
                controller: controller,
                initialValue: initialValue,
                placeholder: const Text('Select'),
                selectedOptionBuilder: (context, value) => Text(value),
                options: options,
              ),
            ),
          );
        }

        await tester.pumpWidget(field('a'));
        expect(controller.value, {'b'});
        expect(find.text('b'), findsOneWidget);
        expect(formKey.currentState!.value['fruit'], 'a');

        await tester.pumpWidget(field('c'));
        expect(controller.value, {'b'});
        expect(find.text('b'), findsOneWidget);
        expect(find.text('c'), findsNothing);
        expect(formKey.currentState!.value['fruit'], 'a');

        await tester.pumpWidget(field(null));
        expect(controller.value, {'b'});
        expect(find.text('b'), findsOneWidget);
        expect(find.text('Select'), findsNothing);
        expect(formKey.currentState!.value['fruit'], 'a');

        await tester.pumpWidget(const SizedBox());
        controller.dispose();
      },
    );

    // {null} is "the null option is selected"; {} is "nothing is selected".
    testWidgets(
      'form field id change keeps a valid null selection when T is nullable',
      (tester) async {
        Widget field(String id) {
          return createTestWidget(
            ShadForm(
              initialValue: const {'first': 'a', 'second': null},
              child: ShadSelectFormField<String?>(
                id: id,
                options: const [
                  ShadOption<String?>(value: null, child: Text('None')),
                  ShadOption<String?>(value: 'a', child: Text('A')),
                ],
                selectedOptionBuilder: (_, v) => Text(v ?? 'None'),
              ),
            ),
          );
        }

        await tester.pumpWidget(field('first'));
        await tester.pumpWidget(field('second'));
        // Without a placeholder, dropping the null option throws
        // "placeholder must not be null when value is null".
        expect(tester.takeException(), isNull);
        expect(find.text('None'), findsOneWidget);
      },
    );

    testWidgets(
      'form field applies a null initialValue when T is nullable',
      (tester) async {
        Widget field(String? initial) {
          return createTestWidget(
            ShadSelectFormField<String?>(
              initialValue: initial,
              options: const [
                ShadOption<String?>(value: null, child: Text('None')),
                ShadOption<String?>(value: 'a', child: Text('A')),
              ],
              selectedOptionBuilder: (_, v) => Text(v ?? 'None'),
            ),
          );
        }

        await tester.pumpWidget(field('a'));
        await tester.pumpWidget(field(null));
        expect(find.text('None'), findsOneWidget);
      },
    );

    // Inside a ShadForm, a null initialValue means "use the form value".
    testWidgets(
      'form field in a ShadForm keeps its value when initialValue becomes '
      'null and T is nullable',
      (tester) async {
        final formKey = GlobalKey<ShadFormState>();
        Widget field(String? initial) {
          return createTestWidget(
            ShadForm(
              key: formKey,
              initialValue: const {'s': 'b'},
              child: ShadSelectFormField<String?>(
                id: 's',
                initialValue: initial,
                options: const [
                  ShadOption<String?>(value: null, child: Text('None')),
                  ShadOption<String?>(value: 'a', child: Text('A')),
                  ShadOption<String?>(value: 'b', child: Text('B')),
                ],
                selectedOptionBuilder: (_, v) => Text('selected:$v'),
              ),
            ),
          );
        }

        await tester.pumpWidget(field('a'));
        await tester.pumpWidget(field(null));
        expect(find.text('selected:a'), findsOneWidget);
        expect(formKey.currentState!.value['s'], 'a');
      },
    );

    testWidgets(
      'form field keeps the new id form value when id and initialValue '
      'change together and T is nullable',
      (tester) async {
        final formKey = GlobalKey<ShadFormState>();
        Widget field(String id, String? initial) {
          return createTestWidget(
            ShadForm(
              key: formKey,
              initialValue: const {'second': 'b'},
              child: ShadSelectFormField<String?>(
                id: id,
                initialValue: initial,
                options: const [
                  ShadOption<String?>(value: null, child: Text('None')),
                  ShadOption<String?>(value: 'a', child: Text('A')),
                  ShadOption<String?>(value: 'b', child: Text('B')),
                ],
                selectedOptionBuilder: (_, v) => Text('selected:$v'),
              ),
            ),
          );
        }

        await tester.pumpWidget(field('first', 'a'));
        await tester.pumpWidget(field('second', null));
        expect(find.text('selected:b'), findsOneWidget);
        expect(formKey.currentState!.value['second'], 'b');
      },
    );

    testWidgets(
      'form field id change outside a ShadForm keeps a cleared selection '
      'when T is nullable',
      (tester) async {
        final fieldKey = GlobalKey<ShadFormBuilderSelectState<String?>>();
        Widget field(String id) {
          return createTestWidget(
            ShadSelectFormField<String?>(
              key: fieldKey,
              id: id,
              allowDeselection: true,
              placeholder: const Text('Empty'),
              options: const [
                ShadOption<String?>(value: null, child: Text('Null option')),
              ],
              selectedOptionBuilder: (_, v) => Text(v ?? 'None'),
            ),
          );
        }

        await tester.pumpWidget(field('first'));
        // Deselect the null option: {} is "nothing is selected".
        await tester.tap(find.text('None'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Null option'));
        await tester.pumpAndSettle();
        expect(fieldKey.currentState!.controller.value, isEmpty);

        await tester.pumpWidget(field('second'));
        expect(fieldKey.currentState!.controller.value, isEmpty);
        expect(find.text('Empty'), findsOneWidget);
      },
    );
  });
}
