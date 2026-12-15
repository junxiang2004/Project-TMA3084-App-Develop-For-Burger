import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:holly_biz_demo/main.dart';
import 'package:holly_biz_demo/services/business_event_service.dart';
import 'package:holly_biz_demo/services/sales_service.dart';
import 'package:holly_biz_demo/services/app_store.dart';
import 'package:holly_biz_demo/models/business_event.dart';
import 'package:holly_biz_demo/models/receipt.dart';
import 'package:holly_biz_demo/models/enums.dart';
import 'package:holly_biz_demo/models/sale_item.dart';
import 'package:holly_biz_demo/screens/EVENT/event_pages.dart';
import 'package:holly_biz_demo/screens/SALES/sales_pages.dart';

class _Events extends BusinessEventService {
  _Events(FirebaseFirestore db, this.changes) : super(db: db);
  final StreamController<List<BusinessEvent>> changes;
  @override
  Stream<List<BusinessEvent>> getEvents() => changes.stream;
}

void main() {
  late FakeFirebaseFirestore db;
  late SalesService sales;
  late BusinessEventService events;
  final items = [
    SaleItem(productId: 'P001', quantity: 2, expectedProductVersion: 1),
  ];
  setUp(() async {
    db = FakeFirebaseFirestore();
    sales = SalesService(db: db);
    events = BusinessEventService(db: db);
    final now = DateTime.now();
    await db.collection('events').doc('event001').set({
      'name': 'Test event',
      'startDate': Timestamp.fromDate(now.subtract(const Duration(days: 1))),
      'endDate': Timestamp.fromDate(now.add(const Duration(days: 1))),
      'status': 'Open',
    });
    await db.collection('products').doc('P001').set({
      'name': 'Burger',
      'sellingPriceCents': 1200,
      'version': 1,
      'recipe': [
        {
          'ingredientId': 'ing_bun',
          'quantityPerProduct': {'milliUnits': 1000, 'unit': 'pcs'},
        },
      ],
      'isActive': true,
    });
    await db.collection('ingredients').doc('ing_bun').set({
      'id': 'ing_bun',
      'name': 'Bun',
      'unit': 'pcs',
      'isActive': true,
    });
    await db.collection('stock_batches').doc('B-001').set({
      'id': 'B-001',
      'ingredientId': 'ing_bun',
      'receivedQuantity': {'milliUnits': 20000, 'unit': 'pcs'},
      'remainingQuantity': {'milliUnits': 20000, 'unit': 'pcs'},
      'purchaseCostCents': 9000,
      'remainingCostCents': 9000,
      'receivedAt': now.subtract(const Duration(days: 1)).toIso8601String(),
      'expiryDate': now.add(const Duration(days: 3)).toIso8601String(),
      'version': 1,
    });
  });

  testWidgets('The actual application opens its dashboard', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppStore(eventService: events, salesService: sales),
        child: const HollyBizApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.byTooltip('Sales'), findsOneWidget);
  });

  testWidgets('Event dialog and Sales routes share the root store', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppStore(eventService: events, salesService: sales),
        child: const HollyBizApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Event'));
    await tester.pumpAndSettle();
    final store = tester.element(find.byType(EventPage)).read<AppStore>();

    await tester.tap(find.widgetWithText(FilledButton, 'Create Event'));
    await tester.pumpAndSettle();
    expect(
      tester.element(find.byType(EventFormDialog)).read<AppStore>(),
      same(store),
    );
    await tester.enterText(find.byType(TextFormField), 'Shared event');
    final createButton = find.widgetWithText(FilledButton, 'Create Event').last;
    await tester.ensureVisible(createButton);
    await tester.tap(createButton);
    await tester.pumpAndSettle();
    expect(find.byType(EventFormDialog), findsNothing);
    expect(store.events.any((event) => event.name == 'Shared event'), isTrue);
    expect((await db.collection('events').get()).docs.length, 2);

    await tester.tap(find.byTooltip('Sales'));
    await tester.pumpAndSettle();
    expect(
      tester.element(find.byType(SalesPage)).read<AppStore>(),
      same(store),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Record sale'));
    await tester.pumpAndSettle();
    expect(
      tester.element(find.byType(RecordSalePage)).read<AppStore>(),
      same(store),
    );
    expect(find.text('Burger'), findsOneWidget);
    await db.collection('products').doc('P001').update({
      'name': 'Updated Burger',
    });
    await tester.pumpAndSettle();
    expect(find.text('Updated Burger'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  Future<void> openSalesForm(WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppStore(eventService: events, salesService: sales),
        child: const HollyBizApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sales'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Record sale'));
    await tester.pumpAndSettle();
  }

  testWidgets('Inactive products stay out of the order menu', (tester) async {
    await db.collection('products').doc('P001').update({'isActive': false});
    await openSalesForm(tester);
    expect(find.text('Burger'), findsNothing);
    final save = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Save Sale'),
    );
    expect(save.onPressed, isNull);
  });

  testWidgets(
    'Deleting a selected product clears the cart and another sale can proceed',
    (tester) async {
      final burger = (await db.collection('products').doc('P001').get())
          .data()!;
      await db.collection('products').doc('P002').set({
        ...burger,
        'name': 'Drink',
      });
      await openSalesForm(tester);
      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pumpAndSettle();
      expect(find.text('1 items'), findsOneWidget);
      await db.collection('products').doc('P001').delete();
      await tester.pumpAndSettle();
      expect(find.text('Burger'), findsNothing);
      expect(find.text('0 items'), findsOneWidget);
      expect(
        find.textContaining('Unavailable products were removed'),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save Sale'));
      await tester.pumpAndSettle();
      expect((await db.collection('receipts').get()).docs.length, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Deactivating a selected product removes it without a stuck cart',
    (tester) async {
      await openSalesForm(tester);
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      await db.collection('products').doc('P001').update({'isActive': false});
      await tester.pumpAndSettle();
      expect(find.text('Burger'), findsNothing);
      expect(find.text('0 items'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Save Sale'),
            )
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    'Changed prices and versions require confirmation before a sale',
    (tester) async {
      await openSalesForm(tester);
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      await db.collection('products').doc('P001').update({
        'version': 2,
        'sellingPriceCents': 1300,
      });
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Save Sale'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Accept product updates'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Save Sale'),
            )
            .onPressed,
        isNotNull,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save Sale'));
      await tester.pumpAndSettle();
      final receipt = sales.receiptFromMap(
        (await db.collection('receipts').get()).docs.single.id,
        (await db.collection('receipts').get()).docs.single.data(),
      );
      expect(receipt.items.single.unitSellingPriceCents, 1300);
    },
  );

  testWidgets(
    'Saving then undoing through the UI restores the original batch',
    (tester) async {
      await openSalesForm(tester);
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save Sale'));
      await tester.pumpAndSettle();
      final batchRef = db.collection('stock_batches').doc('B-001');
      expect((await batchRef.get()).data()!['remainingCostCents'], 8550);
      await tester.tap(find.text('Undo last receipt'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Undo Receipt'));
      await tester.pumpAndSettle();
      final batch = (await batchRef.get()).data()!;
      expect(batch['remainingQuantity'], {'milliUnits': 20000, 'unit': 'pcs'});
      expect(batch['remainingCostCents'], 9000);
      expect(
        (await db.collection('receipts').get()).docs.single.data()['status'],
        'voided',
      );
    },
  );

  testWidgets('Closing an event through its dialog disables receipt undo', (
    tester,
  ) async {
    await sales.recordSale('event001', items, 'before-close');
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppStore(eventService: events, salesService: sales),
        child: const HollyBizApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Event'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close Event'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Close Event'));
    await tester.pumpAndSettle();
    expect(
      (await db.collection('events').doc('event001').get()).data()!['status'],
      'Closed',
    );
    expect(find.text('Status: Closed'), findsOneWidget);
    await tester.tap(find.byTooltip('Sales'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo last receipt'));
    await tester.pumpAndSettle();
    expect(
      find.text('This event is closed. Its receipts cannot be undone.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Undo Receipt'),
          )
          .onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });

  test('Sale stores historical prices, names and total line cost', () async {
    final saved = await sales.recordSale('event001', items, 'request001');
    expect(saved.totalRevenueCents(), 2400);
    expect(saved.totalCostCents(), 900);
    expect(saved.items.single.productNameSnapshot, 'Burger');
    await db.collection('products').doc('P001').update({
      'name': 'New name',
      'sellingPriceCents': 1500,
    });
    final reloaded = await sales.getReceipt(saved.id);
    expect(reloaded!.totalRevenueCents(), 2400);
    expect(reloaded.items.single.productNameSnapshot, 'Burger');
  });

  test(
    'Concurrent/retried copies of one request address one receipt',
    () async {
      final otherDevice = SalesService(db: db);
      final saved = await Future.wait([
        sales.recordSale('event001', items, 'request001'),
        otherDevice.recordSale('event001', items, 'request001'),
      ]);
      expect(saved[0].id, saved[1].id);
      expect((await db.collection('receipts').get()).docs.length, 1);
      expect(
        (await db.collection('events').doc('event001').get())
            .data()!['hasReceipts'],
        true,
      );
    },
  );

  test('One request cannot silently become a different sale', () async {
    await sales.recordSale('event001', items, 'request001');
    await expectLater(
      sales.recordSale('event001', [
        SaleItem(productId: 'P001', quantity: 3, expectedProductVersion: 1),
      ], 'request001'),
      throwsA(predicate((error) => error.toString().contains('another sale'))),
    );
  });

  test('Legacy timestamp receipt IDs remain idempotent', () async {
    final old = Receipt(
      id: 'HB-123456789',
      eventId: 'event001',
      requestId: 'legacy001',
      soldAt: DateTime.now(),
      items: [
        ReceiptLine(
          productId: 'P001',
          productNameSnapshot: 'Old Burger',
          quantity: 2,
          unitSellingPriceCents: 1100,
          lineCostCents: 800,
        ),
      ],
    );
    await db.collection('receipts').doc(old.id).set(sales.receiptToMap(old));
    final saved = await sales.recordSale('event001', items, 'legacy001');
    expect(saved.id, old.id);
    expect(saved.totalRevenueCents(), 2200);
    expect((await db.collection('receipts').get()).docs.length, 1);
  });

  test('Repeated undo preserves the first void timestamp and cannot resurrect a sale', () async {
    final saved = await sales.recordSale('event001', items, 'request001');
    final firstTime = DateTime(2026, 12, 11, 12);
    await sales.undoReceipt(saved.id, firstTime);
    final again = await sales.undoReceipt(
      saved.id,
      firstTime.add(const Duration(minutes: 1)),
    );
    expect(again.status, ReceiptStatus.voided);
    expect(again.voidedAt, firstTime);
    await expectLater(
      sales.recordSale('event001', items, 'request001'),
      throwsException,
    );
    expect((await sales.getReceipt(saved.id))!.status, ReceiptStatus.voided);
  });

  test(
    'A closed event prevents undo and leaves its receipt unchanged',
    () async {
      final saved = await sales.recordSale('event001', items, 'request001');
      final receiptRef = db.collection('receipts').doc(saved.id);
      final before = (await receiptRef.get()).data();
      await db.collection('events').doc('event001').update({
        'status': 'Closed',
      });

      await expectLater(
        sales.undoReceipt(saved.id, DateTime.now()),
        throwsA(
          predicate((error) => error.toString().contains('event is closed')),
        ),
      );

      expect((await receiptRef.get()).data(), equals(before));
      expect((await sales.getReceipt(saved.id))!.status, ReceiptStatus.active);
    },
  );

  test(
    'A missing event prevents undo and leaves its receipt unchanged',
    () async {
      final saved = await sales.recordSale('event001', items, 'request001');
      final receiptRef = db.collection('receipts').doc(saved.id);
      final before = (await receiptRef.get()).data();
      await db.collection('events').doc('event001').delete();

      await expectLater(
        sales.undoReceipt(saved.id, DateTime.now()),
        throwsA(
          predicate((error) => error.toString().contains('Event not found')),
        ),
      );

      expect((await receiptRef.get()).data(), equals(before));
      expect((await sales.getReceipt(saved.id))!.status, ReceiptStatus.active);
    },
  );

  test(
    'A stale client cannot sell into a closed, missing or out-of-date event',
    () async {
      await db.collection('events').doc('event001').update({
        'status': 'Closed',
      });
      await expectLater(
        sales.recordSale('event001', items, 'closed'),
        throwsException,
      );
      await db.collection('events').doc('event001').delete();
      await expectLater(
        sales.recordSale('event001', items, 'missing'),
        throwsException,
      );
      await db.collection('events').doc('event001').set({
        'status': 'Open',
        'startDate': Timestamp.fromDate(DateTime(2000)),
        'endDate': Timestamp.fromDate(DateTime(2001)),
      });
      await expectLater(
        sales.recordSale('event001', items, 'old'),
        throwsException,
      );
      expect((await db.collection('receipts').get()).docs, isEmpty);
    },
  );

  test('Missing cost, inactive product and changed quoted prices do not create receipts', () async {
    await db.collection('stock_batches').doc('B-001').update({
      'remainingCostCents': FieldValue.delete(),
    });
    await expectLater(
      sales.recordSale('event001', items, 'noCost'),
      throwsException,
    );
    await db.collection('stock_batches').doc('B-001').update({
      'remainingCostCents': 9000,
    });
    await db.collection('products').doc('P001').update({
      'costPriceCents': 450,
      'isActive': false,
    });
    await expectLater(
      sales.recordSale('event001', items, 'inactive'),
      throwsException,
    );
    await db.collection('products').doc('P001').update({
      'isActive': true,
      'sellingPriceCents': 1300,
    });
    await expectLater(
      sales.recordSale(
        'event001',
        items,
        'priceChanged',
        expectedPrices: {'P001': 1200},
      ),
      throwsException,
    );
    expect((await db.collection('receipts').get()).docs, isEmpty);
  });

  test('Invalid quantities and duplicate product rows are rejected', () async {
    for (final invalid in [
      <SaleItem>[],
      [SaleItem(productId: 'P001', quantity: 0, expectedProductVersion: 1)],
      [SaleItem(productId: 'P001', quantity: -1, expectedProductVersion: 1)],
      [...items, ...items],
    ]) {
      await expectLater(
        sales.recordSale('event001', invalid, 'invalid'),
        throwsException,
      );
    }
    expect((await db.collection('receipts').get()).docs, isEmpty);
  });

  test(
    'Creating an event twice with the same request does not duplicate it',
    () async {
      BusinessEvent value() => BusinessEvent(
        name: 'New event',
        startDate: DateTime.now(),
        endDate: DateTime.now(),
      );
      final first = await events.addEvent(value(), requestId: 'create001');
      final retry = await events.addEvent(value(), requestId: 'create001');
      expect(first.id, retry.id);
      expect((await db.collection('events').get()).docs.length, 2);
    },
  );

  test(
    'Same-calendar-day events are valid; backwards date ranges are rejected',
    () async {
      final sameDay = BusinessEvent(
        name: 'Same day',
        startDate: DateTime(2026, 12, 11, 18),
        endDate: DateTime(2026, 12, 11),
      );
      final saved = await events.addEvent(sameDay);
      expect(saved.startDate, DateTime(2026, 12, 11));
      final invalid = BusinessEvent(
        name: 'Invalid',
        startDate: DateTime(2026, 12, 12),
        endDate: DateTime(2026, 12, 11),
      );
      await expectLater(events.addEvent(invalid), throwsException);
    },
  );

  test(
    'Editing event details preserves a remotely closed status and sales marker',
    () async {
      final closedAt = Timestamp.fromDate(DateTime.now());
      await db.collection('events').doc('event001').update({
        'status': 'Closed',
        'closedAt': closedAt,
        'hasReceipts': true,
      });
      final saved = await events.updateEvent(
        BusinessEvent(
          id: 'event001',
          name: 'Edited name',
          startDate: DateTime.now(),
          endDate: DateTime.now(),
          status: EventStatus.open,
        ),
      );
      expect(saved.status, EventStatus.closed);
      final data = (await db.collection('events').doc('event001').get())
          .data()!;
      expect(data['closedAt'], closedAt);
      expect(data['hasReceipts'], true);
    },
  );

  test('Events with historical receipts, Finance entries or a sales marker cannot be deleted', () async {
    final receipt = await sales.recordSale('event001', items, 'sale001');
    await sales.undoReceipt(receipt.id, DateTime.now());
    await expectLater(events.deleteEvent('event001'), throwsException);
    await db.collection('receipts').doc(receipt.id).delete();
    await expectLater(events.deleteEvent('event001'), throwsException);
    await db.collection('events').doc('event001').update({
      'hasReceipts': FieldValue.delete(),
    });
    await db
        .collection('events')
        .doc('event001')
        .collection('entries')
        .doc('entry001')
        .set({'amountCents': 100});
    await expectLater(events.deleteEvent('event001'), throwsException);
    await db
        .collection('events')
        .doc('event001')
        .collection('entries')
        .doc('entry001')
        .delete();
    await db.collection('financialSummaries').doc('event001').set({
      'receiptCount': 1,
    });
    await expectLater(events.deleteEvent('event001'), throwsException);
    await db.collection('financialSummaries').doc('event001').delete();
    await events.deleteEvent('event001');
    expect((await db.collection('events').doc('event001').get()).exists, false);
  });

  test('Missing dates are reported instead of being changed to today', () {
    expect(() => sales.readDate(null), throwsFormatException);
    expect(() => events.readDate('invalid'), throwsFormatException);
  });

  test('Loading starts read-only and does not seed demo products', () async {
    await db.collection('products').doc('P001').delete();
    final store = AppStore(eventService: events, salesService: sales);
    final ready = Completer<void>();
    store.addListener(() {
      if (!store.isLoading && !ready.isCompleted) ready.complete();
    });
    await ready.future.timeout(const Duration(seconds: 2));
    expect((await db.collection('products').get()).docs, isEmpty);
    expect(store.loadError, isNull);
    store.dispose();
  });

  test(
    'An error on one stream is not cleared by an unrelated successful stream',
    () async {
      final changes = StreamController<List<BusinessEvent>>.broadcast();
      final store = AppStore(
        eventService: _Events(db, changes),
        salesService: sales,
      );
      await Future<void>.delayed(Duration.zero);
      changes.addError(StateError('Event access denied'));
      await Future<void>.delayed(Duration.zero);
      expect(store.loadError, contains('Event access denied'));
      await db.collection('products').doc('P001').update({'name': 'Changed'});
      await Future<void>.delayed(Duration.zero);
      expect(store.loadError, contains('Event access denied'));
      changes.add([]);
      await Future<void>.delayed(Duration.zero);
      expect(store.loadError, isNull);
      store.dispose();
      await changes.close();
    },
  );
}
