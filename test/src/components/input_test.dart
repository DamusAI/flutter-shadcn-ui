import 'dart:ui' show PointerDeviceKind, SemanticsAction;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/form/fields/input.dart';
import 'package:shadcn_ui/src/components/form/form.dart';
import 'package:shadcn_ui/src/components/input.dart';
import 'package:shadcn_ui/src/components/textarea.dart';

void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  group('ShadInput', () {
    testWidgets('publishes enabled state on the editable semantics node', (
      tester,
    ) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(createTestWidget(const ShadInput()));
        final node = tester.getSemantics(find.byType(EditableText));
        expect(node.identifier, isEmpty);
        expect(node.label, isEmpty);
        final enabledData = node.getSemanticsData();
        expect(
          enabledData.flagsCollection.isEnabled.toBoolOrNull(),
          isTrue,
        );

        await tester.pumpWidget(
          createTestWidget(const ShadInput(enabled: false)),
        );
        final disabledData = tester
            .getSemantics(find.byType(EditableText))
            .getSemanticsData();
        expect(
          disabledData.flagsCollection.isEnabled.toBoolOrNull(),
          isFalse,
        );
      } finally {
        semanticsHandle.dispose();
      }
    });

    testWidgets('form input identifies the editable through validation', (
      tester,
    ) async {
      final formKey = GlobalKey<ShadFormState>();
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final changes = <String>[];
      const id = 'name-editor';
      const label = 'Full name';
      final editable = find.byType(EditableText);
      final target = find.bySemanticsIdentifier(id);

      await tester.pumpWidget(
        createTestWidget(
          ShadForm(
            key: formKey,
            child: ShadInputFormField(
              id: 'name',
              identifier: id,
              semanticLabel: label,
              controller: controller,
              onChanged: changes.add,
              validator: (value) => value.isEmpty ? 'Name is required' : null,
            ),
          ),
        ),
      );
      final form = formKey.currentState!;
      expect(form.validate(focusOnInvalid: false), isFalse);
      await tester.pump();
      expect(find.text('Name is required'), findsOneWidget);

      void checkEditable(String value, {required bool focused}) {
        final node = find.semantics
            .byPredicate((node) => node.identifier == id)
            .evaluate()
            .single;
        expect(node.isMergedIntoParent, isFalse);
        expect(node, same(tester.getSemantics(editable)));
        expect(node.label, label);
        expect(node.value, value);
        final flags = node.flagsCollection;
        expect(flags.isTextField, isTrue);
        expect(flags.isMultiline, isFalse);
        expect(flags.isEnabled.toBoolOrNull(), isTrue);
        expect(flags.isReadOnly, isFalse);
        expect(flags.isFocused.toBoolOrNull(), focused);
      }

      checkEditable('', focused: false);
      await tester.tap(target);
      await tester.pump();
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      tester.testTextInput.enterText('Ada');
      await tester.pump();
      checkEditable('Ada', focused: true);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(controller.selection.start, 0);
      expect(controller.selection.end, 'Ada'.length);
      tester.testTextInput.enterText('Grace');
      await tester.pump();
      expect(form.validate(), isTrue);
      await tester.pump();
      checkEditable('Grace', focused: true);
      expect(controller.text, 'Grace');
      expect(changes, ['Ada', 'Grace']);
      expect(form.value['name'], 'Grace');
      expect(find.text('Name is required'), findsNothing);
    });

    for (final (size, kind) in const [
      (Size(390, 844), PointerDeviceKind.touch),
      (Size(1280, 800), PointerDeviceKind.mouse),
    ]) {
      for (final multiline in [false, true]) {
        final name = multiline ? 'Textarea' : 'Input';
        testWidgets('$name keeps its editor across enable changes at $size', (
          tester,
        ) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          const id = 'editor';
          final initial = multiline ? 'Seed 🌱\nBed' : 'Seed 🌱';
          final replacement = multiline ? 'New leaf\nBed 2' : 'New leaf';
          final changes = <String>[];
          var presses = 0;
          final target = find.bySemanticsIdentifier(id);
          final editable = find.descendant(
            of: target,
            matching: find.byType(EditableText),
          );

          Future<void> pump({required bool enabled}) async {
            final field = multiline
                ? ShadTextarea(
                    identifier: id,
                    semanticLabel: name,
                    enabled: enabled,
                    initialValue: initial,
                    onChanged: changes.add,
                    onPressed: () => presses++,
                  )
                : ShadInput(
                    identifier: id,
                    semanticLabel: name,
                    enabled: enabled,
                    initialValue: initial,
                    onChanged: changes.add,
                    onPressed: () => presses++,
                  );
            await tester.pumpWidget(
              createTestWidget(
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: SizedBox(width: 420, child: field),
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          await pump(enabled: false);
          final state = tester.state<EditableTextState>(editable);
          final controller = state.widget.controller;
          final box = tester.renderObject(target);
          final bounds = tester.getRect(target);
          final center = bounds.center;

          void check(
            String value, {
            required bool enabled,
            bool focused = false,
          }) {
            expect(tester.state<EditableTextState>(editable), same(state));
            expect(tester.renderObject(target), same(box));
            expect(tester.getRect(target), bounds);
            expect(tester.getRect(editable), bounds);
            expect(bounds.intersect(Offset.zero & size), bounds);
            final path = tester
                .hitTestOnBinding(center)
                .path
                .map((e) => e.target);
            expect(path, contains(box));
            expect(path.contains(state.renderEditable), enabled);
            final gesture = find.ancestor(
              of: target,
              matching: find.byType(TextSelectionGestureDetector),
            );
            if (enabled) {
              expect(path, contains(tester.renderObject(gesture)));
            } else {
              expect(gesture, findsNothing);
            }
            final node = find.semantics
                .byPredicate((node) => node.identifier == id)
                .evaluate()
                .single;
            expect(node, same(tester.getSemantics(editable)));
            expect(node.isMergedIntoParent, isFalse);
            expect(node.label, name);
            expect(node.value, value);
            expect(node.flagsCollection.isTextField, isTrue);
            expect(node.flagsCollection.isMultiline, multiline);
            expect(node.flagsCollection.isReadOnly, isFalse);
            expect(node.flagsCollection.isEnabled.toBoolOrNull(), enabled);
            expect(node.flagsCollection.isFocused.toBoolOrNull(), focused);
            expect(state.widget.focusNode.hasFocus, focused);
            expect(controller.text, value);
            if (!enabled) {
              final data = node.getSemanticsData();
              expect(data.hasAction(SemanticsAction.tap), isFalse);
              expect(state.widget.focusNode.canRequestFocus, isFalse);
            }
          }

          check(initial, enabled: false);
          final before = controller.value;
          await tester.tapAt(center, kind: kind);
          await tester.pumpAndSettle();
          expect(controller.value, before);
          expect(presses, 0);
          expect(changes, isEmpty);
          check(initial, enabled: false);

          await pump(enabled: true);
          check(initial, enabled: true);
          await tester.tapAt(center, kind: kind);
          await tester.pump();
          expect(state.widget.focusNode.hasPrimaryFocus, isTrue);
          expect(presses, 1);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          expect(controller.selection.start, 0);
          expect(controller.selection.end, initial.length);
          tester.testTextInput.enterText(replacement);
          await tester.pump();
          check(replacement, enabled: true, focused: true);
          await pump(enabled: false);
          check(replacement, enabled: false);
          expect(changes, [replacement]);
        });
      }
    }

    testWidgets('identified disabled and read-only inputs are distinct', (
      tester,
    ) async {
      final changes = <String>[];
      const id = 'sample-editor';
      const value = 'sample';
      for (final disabled in [true, false]) {
        await tester.pumpWidget(
          createTestWidget(
            ShadInput(
              identifier: id,
              semanticLabel: 'Sample',
              initialValue: value,
              enabled: !disabled,
              readOnly: !disabled,
              onChanged: changes.add,
            ),
          ),
        );
        final node = find.semantics
            .byPredicate((node) => node.identifier == id)
            .evaluate()
            .single;
        expect(node.label, 'Sample');
        expect(node.value, value);
        expect(node.flagsCollection.isTextField, isTrue);
        expect(node.flagsCollection.isEnabled.toBoolOrNull(), !disabled);
        expect(node.flagsCollection.isReadOnly, !disabled);

        final editor = tester.widget<EditableText>(find.byType(EditableText));
        await tester.tapAt(tester.getCenter(find.bySemanticsIdentifier(id)));
        await tester.pump();
        expect(editor.focusNode.hasFocus, isFalse);
        expect(editor.controller.text, value);
        expect(changes, isEmpty);
      }
    });

    testWidgets('disabled corner shields the action underneath', (
      tester,
    ) async {
      var taps = 0;
      final action = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => taps++,
      );
      await tester.pumpWidget(
        createTestWidget(
          Stack(
            children: [
              action,
              const ShadInput(identifier: 'field', enabled: false),
            ],
          ),
        ),
      );
      final field = find.byType(ShadInput);
      final bounds = tester.getRect(field);
      const inset = Offset(0.5, 0.5);
      final corner = bounds.topLeft + inset;
      final border = find
          .descendant(
            of: field,
            matching: find.byType(DecoratedBox),
          )
          .first;
      expect(tester.getRect(border), bounds);
      expect(bounds.contains(corner), isTrue);
      expect(
        tester
            .widget<DecoratedBox>(border)
            .decoration
            .hitTest(
              bounds.size,
              inset,
              textDirection: TextDirection.ltr,
            ),
        isFalse,
      );
      expect(
        tester.getRect(find.bySemanticsIdentifier('field')).contains(corner),
        isFalse,
      );

      await tester.tapAt(corner);
      final coveredTaps = taps;
      await tester.pumpWidget(createTestWidget(Stack(children: [action])));
      await tester.tapAt(corner);
      expect(taps - coveredTaps, 1);
      expect(coveredTaps, 0, reason: 'Tap at $corner inside $bounds');
    });

    testWidgets('disabled input keeps masking and blocks its adornments', (
      tester,
    ) async {
      var taps = 0;
      for (final id in [null, 'secret']) {
        await tester.pumpWidget(
          createTestWidget(
            ShadInput(
              identifier: id,
              semanticLabel: 'Masked',
              enabled: false,
              obscureText: true,
              initialValue: 'sample',
              trailing: GestureDetector(
                onTap: () => taps++,
                child: const Text('Show'),
              ),
            ),
          ),
        );
        final node = tester.getSemantics(find.byType(EditableText));
        expect(node.identifier, id ?? '');
        expect(node.label, 'Masked');
        expect(node.flagsCollection.isObscured, isTrue);
        expect(node.value, '••••••');
        await tester.tapAt(tester.getCenter(find.text('Show')));
        await tester.pump();
        expect(taps, 0);
      }
    });

    testWidgets('identifying an obscured input keeps its native masking', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadInput(
            identifier: 'masked-editor',
            semanticLabel: 'Masked sample',
            initialValue: 'sample',
            obscureText: true,
          ),
        ),
      );
      final node = find.semantics
          .byPredicate((node) => node.identifier == 'masked-editor')
          .evaluate()
          .single;
      expect(node.label, 'Masked sample');
      expect(node.flagsCollection.isObscured, isTrue);
      expect(node.value, '••••••');
    });

    testWidgets('ShadInput matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          const ShadInput(placeholder: Text('Email')),
        ),
      );

      expect(
        find.byType(ShadInput),
        matchesGoldenFile('goldens/input.png'),
      );
    });
  });
}
