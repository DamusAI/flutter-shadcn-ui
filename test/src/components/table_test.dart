import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/src/app.dart';
import 'package:shadcn_ui/src/components/button.dart';
import 'package:shadcn_ui/src/components/table.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

const invoices = [
  (
    invoice: 'INV001',
    paymentStatus: 'Paid',
    totalAmount: r'$250.00',
    paymentMethod: 'Credit Card',
  ),
  (
    invoice: 'INV002',
    paymentStatus: 'Pending',
    totalAmount: r'$150.00',
    paymentMethod: 'PayPal',
  ),
  (
    invoice: 'INV003',
    paymentStatus: 'Unpaid',
    totalAmount: r'$350.00',
    paymentMethod: 'Bank Transfer',
  ),
  (
    invoice: 'INV004',
    paymentStatus: 'Paid',
    totalAmount: r'$450.00',
    paymentMethod: 'Credit Card',
  ),
  (
    invoice: 'INV005',
    paymentStatus: 'Paid',
    totalAmount: r'$550.00',
    paymentMethod: 'PayPal',
  ),
  (
    invoice: 'INV006',
    paymentStatus: 'Pending',
    totalAmount: r'$200.00',
    paymentMethod: 'Bank Transfer',
  ),
  (
    invoice: 'INV007',
    paymentStatus: 'Unpaid',
    totalAmount: r'$300.00',
    paymentMethod: 'Credit Card',
  ),
];
void main() {
  // Helper method to create a test widget wrapped in ShadApp and Scaffold
  Widget createTestWidget(Widget child) {
    return ShadApp(home: Scaffold(body: child));
  }

  SemanticsFinder reading(String identifier) => find.semantics.byPredicate(
    (node) => node.identifier == identifier,
    describeMatch: (_) => 'table reading $identifier',
  );

  void expectReading(String identifier, String label, [String value = '']) {
    final node = reading(identifier).evaluate().single;
    expect(node.label, label);
    expect(node.value, value);
    expect(node.isInvisible, isFalse);
    expect(node.flagsCollection.isButton, isFalse);
    expect(node.flagsCollection.isEnabled.toBoolOrNull(), isNull);
    final data = node.getSemanticsData();
    expect(data.hasAction(SemanticsAction.tap), isFalse);
    expect(data.hasAction(SemanticsAction.longPress), isFalse);
  }

  group('ShadTable', () {
    testWidgets('list keeps row, cell and child identities separate', (
      tester,
    ) async {
      var opens = 0;
      await tester.pumpWidget(
        createTestWidget(
          ShadTable.list(
            columnSpanExtent: (_) => const FixedTableSpanExtent(160),
            children: [
              [
                const ShadTableCell(
                  rowIdentifier: 'orders-row-alpha',
                  rowSemanticLabel: 'Order Alpha',
                  identifier: 'orders-row-alpha-cell-number',
                  semanticLabel: 'Order number',
                  semanticValue: 'A001',
                  child: Text('A001'),
                ),
                ShadTableCell.raw(
                  variant: ShadTableCellVariant.cell,
                  identifier: 'orders-row-alpha-cell-details',
                  semanticLabel: 'Order details',
                  child: ShadButton(
                    identifier: 'orders-open-alpha',
                    semanticLabel: 'Open order',
                    onPressed: () => opens++,
                    child: const Text('Open'),
                  ),
                ),
              ],
              const [
                ShadTableCell(child: Text('Untagged order')),
                ShadTableCell(child: SizedBox.shrink()),
              ],
            ],
          ),
        ),
      );

      expectReading('orders-row-alpha', 'Order Alpha');
      expectReading('orders-row-alpha-cell-number', 'Order number', 'A001');
      expectReading('orders-row-alpha-cell-details', 'Order details');
      final row = find.bySemanticsIdentifier('orders-row-alpha');
      final cell = find.bySemanticsIdentifier('orders-row-alpha-cell-number');
      expect(tester.getRect(row), tester.getRect(cell));
      expect(find.semantics.byLabel('A001').evaluate(), hasLength(1));
      final untagged = find.semantics
          .byLabel('Untagged order')
          .evaluate()
          .single;
      expect(untagged.identifier, isEmpty);
      final button = reading('orders-open-alpha');
      final action = button.evaluate().single;
      expect(action.label, 'Open order');
      expect(action.flagsCollection.isButton, isTrue);
      expect(action.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
      final tap = find.semantics
          .descendant(
            of: button,
            matching: find.semantics.byAction(SemanticsAction.tap),
            matchRoot: true,
          )
          .evaluate()
          .single;
      final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
      owner.performAction(tap.id, SemanticsAction.tap);
      await tester.pump();
      expect(opens, 1);

      await tester.tap(find.bySemanticsIdentifier('orders-open-alpha'));
      await tester.pump();
      expect(opens, 2);
    });

    testWidgets('lazy readings follow the mounted cells across both axes', (
      tester,
    ) async {
      final horizontal = ScrollController();
      final vertical = ScrollController();
      addTearDown(horizontal.dispose);
      addTearDown(vertical.dispose);
      const viewportKey = ValueKey('orders-viewport');
      const statusKey = ValueKey('orders-row-omega-cell-status');
      final rows = ['alpha', ...List.filled(38, 'filler'), 'omega'];
      const columnCount = 12;
      var builtLastStatus = false;

      Future<void> pumpTable(String status) => tester.pumpWidget(
        createTestWidget(
          Center(
            child: SizedBox(
              key: viewportKey,
              width: 220,
              height: 145,
              child: ShadTable(
                primary: false,
                horizontalScrollController: horizontal,
                verticalScrollController: vertical,
                pinnedColumnCount: 1,
                rowSpanExtent: (_) => const FixedTableSpanExtent(48),
                columnSpanExtent: (_) => const FixedTableSpanExtent(100),
                columnCount: columnCount,
                rowCount: rows.length,
                header: (_, column) => column == 0
                    ? const ShadTableCell.header(
                        identifier: 'orders-header-number',
                        semanticLabel: 'Number column',
                        child: Text('Number'),
                      )
                    : const ShadTableCell.header(child: SizedBox.shrink()),
                footer: (_, column) => column == 0
                    ? const ShadTableCell.footer(
                        identifier: 'orders-footer-count',
                        semanticLabel: 'Order count',
                        semanticValue: '40',
                        child: Text('40'),
                      )
                    : const ShadTableCell.footer(child: SizedBox.shrink()),
                builder: (_, vicinity) {
                  final row = rows[vicinity.row];
                  if (row == 'filler') {
                    return const ShadTableCell(child: SizedBox.shrink());
                  }
                  if (vicinity.column == 0) {
                    return ShadTableCell(
                      rowIdentifier: 'orders-row-$row',
                      rowSemanticLabel: 'Order $row',
                      child: Text(row),
                    );
                  }
                  if (row == 'omega' && vicinity.column == columnCount - 1) {
                    builtLastStatus = true;
                    return ShadTableCell(
                      key: statusKey,
                      identifier: statusKey.value,
                      semanticLabel: 'Payment status',
                      semanticValue: status,
                      child: Text(status),
                    );
                  }
                  return const ShadTableCell(child: SizedBox.shrink());
                },
              ),
            ),
          ),
        ),
      );

      await pumpTable('Pending');
      expectReading('orders-header-number', 'Number column');
      expectReading('orders-row-alpha', 'Order alpha');
      expect(builtLastStatus, isFalse);
      expect(reading('orders-row-omega').evaluate(), isEmpty);
      expect(reading(statusKey.value).evaluate(), isEmpty);

      final alpha = find.bySemanticsIdentifier('orders-row-alpha');
      final anchorRect = tester.getRect(alpha);
      horizontal.jumpTo(horizontal.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(horizontal.offset, greaterThan(0));
      expectReading('orders-row-alpha', 'Order alpha');
      expect(tester.getRect(alpha), anchorRect);
      expect(builtLastStatus, isFalse);

      vertical.jumpTo(vertical.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(vertical.offset, greaterThan(0));
      expect(builtLastStatus, isTrue);
      expectReading('orders-row-omega', 'Order omega');
      expectReading(statusKey.value, 'Payment status', 'Pending');
      expectReading('orders-footer-count', 'Order count', '40');
      final viewport = tester.getRect(find.byKey(viewportKey));
      final omega = find.bySemanticsIdentifier('orders-row-omega');
      final status = find.byKey(statusKey);
      final rowRect = tester.getRect(omega);
      final cellRect = tester.getRect(status);
      expect(rowRect.intersect(viewport), rowRect);
      expect(cellRect.intersect(viewport), cellRect);
      expect(cellRect.top, rowRect.top);
      expect(cellRect.left, greaterThanOrEqualTo(rowRect.right));

      final cell = tester.element(status);
      await pumpTable('Paid');
      expect(tester.element(status), same(cell));
      expectReading('orders-row-omega', 'Order omega');
      expectReading(statusKey.value, 'Payment status', 'Paid');
      expect(find.text('Paid'), findsOneWidget);
    });

    testWidgets('ShadTable matches goldens', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          ShadTable.list(
            header: const [
              ShadTableCell.header(child: Text('Invoice')),
              ShadTableCell.header(child: Text('Status')),
              ShadTableCell.header(child: Text('Method')),
              ShadTableCell.header(
                alignment: Alignment.centerRight,
                child: Text('Amount'),
              ),
            ],
            footer: const [
              ShadTableCell.footer(child: Text('Total')),
              ShadTableCell.footer(child: Text('')),
              ShadTableCell.footer(child: Text('')),
              ShadTableCell.footer(
                alignment: Alignment.centerRight,
                child: Text(r'$2500.00'),
              ),
            ],
            columnSpanExtent: (index) {
              if (index == 2) return const FixedTableSpanExtent(130);
              if (index == 3) {
                return const MaxTableSpanExtent(
                  FixedTableSpanExtent(120),
                  RemainingTableSpanExtent(),
                );
              }
              // uses the default value
              return null;
            },
            children: invoices.map(
              (invoice) => [
                ShadTableCell(
                  child: Text(
                    invoice.invoice,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                ShadTableCell(child: Text(invoice.paymentStatus)),
                ShadTableCell(child: Text(invoice.paymentMethod)),
                ShadTableCell(
                  alignment: Alignment.centerRight,
                  child: Text(
                    invoice.totalAmount,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(
        find.byType(ShadTable),
        matchesGoldenFile('goldens/table.png'),
      );
    });
  });
}
