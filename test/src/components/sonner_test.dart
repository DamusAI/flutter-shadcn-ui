import 'dart:ui' show SemanticsAction;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/button.dart';
import 'package:shadcn_ui/src/components/sonner.dart';
import 'package:shadcn_ui/src/components/toast.dart';
import 'package:shadcn_ui/src/theme/components/sonner.dart';
import 'package:shadcn_ui/src/theme/data.dart';

void main() {
  const pageKey = ValueKey('sonner-page');
  const page = SizedBox.expand(key: pageKey);

  SemanticsFinder semanticsFor(String id) =>
      find.semantics.byPredicate((node) => node.identifier == id);

  Finder renderedWords(String id, String words) => find.descendant(
    of: find.bySemanticsIdentifier(id),
    matching: find.byWidgetPredicate(
      (widget) => widget is RichText && widget.text.toPlainText() == words,
    ),
  );

  testWidgets('front action dismisses only its own stacked message', (
    tester,
  ) async {
    await tester.pumpWidget(
      ShadApp(
        // Expose the older title without relying on pointer hover to expand.
        theme: ShadThemeData(
          sonnerTheme: const ShadSonnerTheme(collapsedGap: 44),
        ),
        home: page,
      ),
    );
    final sonner = ShadSonner.of(tester.element(find.byKey(pageKey)));
    const backId = 'sonner-message-saved';
    const frontId = 'sonner-message-moved';
    const actionId = 'sonner-message-moved-action';
    final back = ShadToast(
      duration: const Duration(seconds: 30),
      title: Semantics(
        identifier: backId,
        label: 'Save confirmation',
        excludeSemantics: true,
        child: const Text('Draft saved'),
      ),
    );
    final moveHandle = Object();
    var calls = 0;
    final front = ShadToast(
      id: moveHandle,
      duration: const Duration(seconds: 30),
      title: Semantics(
        identifier: frontId,
        label: 'Move confirmation',
        excludeSemantics: true,
        child: const Text('Item moved'),
      ),
      action: ShadButton(
        identifier: actionId,
        semanticLabel: 'Undo move',
        onPressed: () {
          calls++;
          sonner.hide(moveHandle);
        },
        child: const Text('Undo'),
      ),
    );
    sonner.show(back);
    expect(sonner.show(front), same(moveHandle));
    await tester.pumpAndSettle();

    final backWords = renderedWords(backId, 'Draft saved');
    final frontWords = renderedWords(frontId, 'Item moved');
    expect(backWords.hitTestable(), findsOneWidget);
    expect(frontWords.hitTestable(), findsOneWidget);
    expect(semanticsFor(backId).evaluate().single.label, 'Save confirmation');
    expect(semanticsFor(frontId).evaluate().single.label, 'Move confirmation');
    final backCard = find.byWidget(back);
    final frontCard = find.byWidget(front);
    final backRect = tester.getRect(backCard);
    final frontRect = tester.getRect(frontCard);
    expect(backRect.overlaps(frontRect), isTrue);
    expect(backRect.contains(tester.getCenter(backWords)), isTrue);
    expect(frontRect.contains(tester.getCenter(frontWords)), isTrue);
    expect(tester.getRect(backWords).bottom, lessThan(frontRect.top));
    final overlapHits = tester
        .hitTestOnBinding(backRect.intersect(frontRect).center)
        .path
        .map((entry) => entry.target);
    expect(overlapHits, contains(tester.renderObject(frontCard)));
    expect(overlapHits, isNot(contains(tester.renderObject(backCard))));

    final receiver = find.bySemanticsIdentifier(actionId);
    expect(receiver.hitTestable(), findsOneWidget);
    final action = semanticsFor(actionId);
    final actionNode = action.evaluate().single;
    expect(actionNode, same(tester.getSemantics(receiver)));
    expect(actionNode.label, 'Undo move');
    expect(actionNode.flagsCollection.isButton, isTrue);
    expect(actionNode.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
    expect(
      find.semantics
          .descendant(
            of: action,
            matching: find.semantics.byAction(SemanticsAction.tap),
            matchRoot: true,
          )
          .evaluate(),
      hasLength(1),
    );
    expect(calls, 0);
    await tester.tap(receiver);
    await tester.pumpAndSettle();

    expect(calls, 1);
    expect(find.byWidget(front, skipOffstage: false), findsNothing);
    expect(frontWords, findsNothing);
    expect(semanticsFor(frontId).evaluate(), isEmpty);
    expect(semanticsFor(actionId).evaluate(), isEmpty);
    expect(find.byWidget(back), findsOneWidget);
    expect(backWords.hitTestable(), findsOneWidget);
    expect(semanticsFor(backId).evaluate().single.label, 'Save confirmation');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('legacy payload without metadata keeps its label and timeout', (
    tester,
  ) async {
    await tester.pumpWidget(const ShadApp(home: page));
    final sonner = ShadSonner.of(tester.element(find.byKey(pageKey)));
    const toast = ShadToast(title: Text('Legacy message'));
    expect(sonner.show(toast), isA<UniqueKey>());
    await tester.pumpAndSettle();

    expect(find.text('Legacy message'), findsOneWidget);
    expect(
      find.semantics.byLabel('Legacy message').evaluate().single.identifier,
      isEmpty,
    );
    await tester.pump(kDefaultToastDuration);
    await tester.pumpAndSettle();
    expect(find.byWidget(toast, skipOffstage: false), findsNothing);
    expect(find.semantics.byLabel('Legacy message').evaluate(), isEmpty);
  });
}
