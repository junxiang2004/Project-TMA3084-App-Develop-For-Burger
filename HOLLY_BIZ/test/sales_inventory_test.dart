import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holly_biz_demo/models/app_error.dart';
import 'package:holly_biz_demo/models/business_event.dart';
import 'package:holly_biz_demo/models/enums.dart';
import 'package:holly_biz_demo/models/receipt.dart';
import 'package:holly_biz_demo/models/sale_item.dart';
import 'package:holly_biz_demo/services/business_event_service.dart';
import 'package:holly_biz_demo/services/financial_summary_service.dart';
import 'package:holly_biz_demo/services/sales_service.dart';

void main() {
  late FakeFirebaseFirestore db;
  late SalesService sales;
  final now = DateTime.now();
  List<SaleItem> cart({int quantity = 2, int version = 1}) => [
    SaleItem(
      productId: 'burger',
      quantity: quantity,
      expectedProductVersion: version,
    ),
  ];
  Map<String, dynamic> quantity(int value, [String unit = 'pcs']) => {
    'milliUnits': value,
    'unit': unit,
  };

  Future<void> batch(
    String id,
    int units,
    int? cost, {
    int days = 2,
    bool timestamp = false,
  }) async {
    await db.collection('stock_batches').doc(id).set({
      'id': id,
      'ingredientId': 'bun',
      'receivedQuantity': quantity(units),
      'remainingQuantity': quantity(units),
      'purchaseCostCents': cost,
      'remainingCostCents': cost,
      'receivedAt': timestamp
          ? Timestamp.fromDate(now.subtract(const Duration(days: 1)))
          : now.subtract(const Duration(days: 1)).toIso8601String(),
      'expiryDate': timestamp
          ? Timestamp.fromDate(now.add(Duration(days: days)))
          : now.add(Duration(days: days)).toIso8601String(),
      'version': 1,
    });
  }

  Future<Map<String, dynamic>> stock(String id) async =>
      (await db.collection('stock_batches').doc(id).get()).data()!;

  Future<Map<String, dynamic>> summary([String eventId = 'event']) async =>
      (await db.collection('financialSummaries').doc(eventId).get()).data()!;

  Future<void> expectFailure(String code, Future<Object?> operation) =>
      expectLater(
        operation,
        throwsA(isA<AppError>().having((error) => error.code, 'code', code)),
      );

  setUp(() async {
    db = FakeFirebaseFirestore();
    sales = SalesService(db: db);
    await db.collection('events').doc('event').set({
      'name': 'Event',
      'status': 'Open',
      'startDate': Timestamp.fromDate(now.subtract(const Duration(days: 1))),
      'endDate': Timestamp.fromDate(now.add(const Duration(days: 1))),
    });
    await db.collection('ingredients').doc('bun').set({
      'id': 'bun',
      'name': 'Bun',
      'unit': 'pcs',
      'isActive': true,
    });
    await db.collection('products').doc('burger').set({
      'name': 'Burger',
      'sellingPriceCents': 1200,
      'isActive': true,
      'version': 1,
      'recipe': [
        {'ingredientId': 'bun', 'quantityPerProduct': quantity(1000)},
      ],
    });
    await batch('later', 5000, 1000, days: 5);
    await batch('first', 1000, 100, days: 1);
  });

  test(
    'FEFO splits consumption and snapshots actual batch costs atomically',
    () async {
      await db.collection('products').doc('burger').update({
        'costPriceCents': 9999,
      });
      final saved = await sales.recordSale('event', cart(), 'sale1');
      expect(saved.totalRevenueCents(), 2400);
      expect(saved.totalCostCents(), 300);
      expect(saved.requestHash, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(saved.items.single.allocations.map((item) => item.batchId), [
        'first',
        'later',
      ]);
      expect(
        saved.items.single.allocations.map((item) => item.allocatedCostCents),
        [100, 200],
      );
      expect((await stock('first'))['remainingQuantity'], quantity(0));
      expect((await stock('first'))['remainingCostCents'], 0);
      expect((await stock('later'))['remainingQuantity'], quantity(4000));
      expect((await stock('later'))['remainingCostCents'], 800);
      expect((await stock('later'))['version'], 2);
      final restored = await sales.getReceipt(saved.id);
      expect(
        restored!.items.single.allocations
            .singleWhere((item) => item.batchId == 'first')
            .quantityUsed
            .milliUnits,
        1000,
      );
      expect(restored.requestHash, saved.requestHash);
      expect(await summary(), {
        ...FinancialSummaryService.initialValues,
        'salesRevenueCents': 2400,
        'cogsCents': 300,
        'receiptCount': 1,
      });
    },
  );

  test('Same request retry never deducts quantities or costs twice', () async {
    final saved = await sales.recordSale('event', cart(), 'sale1');
    final before = await stock('later');
    final beforeSummary = await summary();
    final retried = await sales.recordSale('event', cart(), 'sale1');
    expect(retried.id, saved.id);
    expect(await stock('later'), before);
    expect((await db.collection('receipts').get()).docs.length, 1);
    expect(await summary(), beforeSummary);
  });

  test(
    'Request hash rejects a changed product version on the same request',
    () async {
      await sales.recordSale('event', cart(), 'sale1');
      await expectFailure(
        'request-conflict',
        sales.recordSale('event', cart(version: 2), 'sale1'),
      );
    },
  );

  test(
    'Two products share one working batch balance; shortages write nothing',
    () async {
      final product = (await db.collection('products').doc('burger').get())
          .data()!;
      await db.collection('products').doc('other').set({
        ...product,
        'name': 'Other',
      });
      final before = await stock('later');
      await expectFailure(
        'insufficient-stock',
        sales.recordSale('event', [
          ...cart(quantity: 4),
          SaleItem(productId: 'other', quantity: 3, expectedProductVersion: 1),
        ], 'short'),
      );
      expect(await stock('later'), before);
      expect((await stock('first'))['remainingQuantity'], quantity(1000));
      expect((await db.collection('receipts').get()).docs, isEmpty);
      expect(await summary(), FinancialSummaryService.initialValues);
      expect(
        (await db.collection('events').doc('event').get()).data()!.containsKey(
          'hasReceipts',
        ),
        isFalse,
      );
    },
  );

  test(
    'A shared batch is updated once and all product allocations undo exactly',
    () async {
      await db.collection('stock_batches').doc('first').delete();
      final product = (await db.collection('products').doc('burger').get())
          .data()!;
      await db.collection('products').doc('other').set({
        ...product,
        'name': 'Other',
      });
      final saved = await sales.recordSale('event', [
        ...cart(),
        SaleItem(productId: 'other', quantity: 1, expectedProductVersion: 1),
      ], 'shared');
      expect(saved.totalCostCents(), 600);
      expect((await stock('later'))['remainingQuantity'], quantity(2000));
      expect((await stock('later'))['version'], 2);
      await sales.undoReceipt(saved.id, now);
      expect((await stock('later'))['remainingQuantity'], quantity(5000));
      expect((await stock('later'))['remainingCostCents'], 1000);
      expect((await stock('later'))['version'], 3);
    },
  );

  test('Expired and future-received stock cannot satisfy an order', () async {
    await db.collection('stock_batches').doc('first').delete();
    await db.collection('stock_batches').doc('later').delete();
    await batch('expired', 10000, 1000, days: -1);
    await batch('future', 10000, 1000);
    await db.collection('stock_batches').doc('future').update({
      'receivedAt': now.add(const Duration(days: 1)).toIso8601String(),
    });
    await expectFailure(
      'insufficient-stock',
      sales.recordSale('event', cart(), 'expired'),
    );
    expect((await stock('expired'))['remainingQuantity'], quantity(10000));
    expect((await db.collection('receipts').get()).docs, isEmpty);
  });

  test('A batch expiring today stays usable through its Malaysia calendar day', () async {
    final malaysia = now.toUtc().add(const Duration(hours: 8));
    final date =
        '${malaysia.year.toString().padLeft(4, '0')}-${malaysia.month.toString().padLeft(2, '0')}-${malaysia.day.toString().padLeft(2, '0')}';
    await db.collection('stock_batches').doc('first').update({
      'expiryDate': '${date}T00:00:00',
    });
    final saved = await sales.recordSale('event', cart(quantity: 1), 'today');
    expect(saved.items.single.allocations.single.batchId, 'first');
  });

  test(
    'Both inventory ISO strings and Firestore timestamps are supported',
    () async {
      await batch('first', 1000, 100, days: 1, timestamp: true);
      expect(
        (await sales.recordSale(
          'event',
          cart(quantity: 1),
          'timestamp',
        )).totalCostCents(),
        100,
      );
    },
  );

  test('Missing cost on a consumed batch prevents every write', () async {
    await db.collection('stock_batches').doc('first').update({
      'remainingCostCents': null,
    });
    final before = await stock('later');
    await expectFailure(
      'missing-cost',
      sales.recordSale('event', cart(), 'unknown'),
    );
    expect(await stock('later'), before);
    expect((await db.collection('receipts').get()).docs, isEmpty);
  });

  test(
    'Missing cost on unused stock does not block an otherwise valid sale',
    () async {
      await db.collection('stock_batches').doc('later').update({
        'remainingCostCents': null,
      });
      expect(
        (await sales.recordSale(
          'event',
          cart(quantity: 1),
          'known',
        )).totalCostCents(),
        100,
      );
    },
  );

  test(
    'Changed product version, invalid recipe and unit mismatches are rejected',
    () async {
      await expectFailure(
        'product-changed',
        sales.recordSale('event', cart(version: 2), 'version'),
      );
      await db.collection('products').doc('burger').update({'recipe': []});
      await expectFailure(
        'invalid-product',
        sales.recordSale('event', cart(), 'empty'),
      );
      await db.collection('products').doc('burger').update({
        'recipe': [
          {'ingredientId': 'bun', 'quantityPerProduct': quantity(1000, 'g')},
        ],
      });
      await expectFailure(
        'unit-mismatch',
        sales.recordSale('event', cart(), 'unit'),
      );
      expect((await db.collection('receipts').get()).docs, isEmpty);
    },
  );

  test(
    'Duplicate ingredient rows and missing ingredients cannot create sales',
    () async {
      final item = {
        'ingredientId': 'bun',
        'quantityPerProduct': quantity(1000),
      };
      await db.collection('products').doc('burger').update({
        'recipe': [item, item],
      });
      await expectFailure(
        'invalid-product',
        sales.recordSale('event', cart(), 'duplicate'),
      );
      await db.collection('products').doc('burger').update({
        'recipe': [item],
      });
      await db.collection('ingredients').doc('bun').delete();
      await expectFailure(
        'missing-ingredient',
        sales.recordSale('event', cart(), 'ingredient'),
      );
    },
  );

  test('Fractional quantities preserve every cent when a batch is exhausted and undone', () async {
    await db.collection('stock_batches').doc('first').delete();
    await db.collection('stock_batches').doc('later').delete();
    await batch('tiny', 3, 2);
    await db.collection('products').doc('burger').update({
      'recipe': [
        {'ingredientId': 'bun', 'quantityPerProduct': quantity(1)},
      ],
    });
    final receipts = <Receipt>[];
    for (var i = 0; i < 3; i++) {
      receipts.add(
        await sales.recordSale('event', cart(quantity: 1), 'tiny$i'),
      );
    }
    expect(receipts.map((receipt) => receipt.totalCostCents()), [1, 1, 0]);
    expect((await stock('tiny'))['remainingQuantity'], quantity(0));
    expect((await stock('tiny'))['remainingCostCents'], 0);
    for (final receipt in receipts.reversed) {
      await sales.undoReceipt(receipt.id, now);
    }
    expect((await stock('tiny'))['remainingQuantity'], quantity(3));
    expect((await stock('tiny'))['remainingCostCents'], 2);
  });

  test(
    'Undo uses historical allocations after the recipe, price and name change',
    () async {
      final saved = await sales.recordSale('event', cart(), 'sale1');
      await db.collection('financialSummaries').doc('event').update({
        'additionalIncomeCents': 500,
        'operatingExpenseCents': 300,
      });
      await db.collection('products').doc('burger').update({
        'name': 'New',
        'recipe': [],
        'version': 2,
        'sellingPriceCents': 3000,
      });
      final undone = await sales.undoReceipt(saved.id, now);
      expect(undone.status, ReceiptStatus.voided);
      expect(undone.items.single.productNameSnapshot, 'Burger');
      expect(undone.totalRevenueCents(), 2400);
      expect((await stock('first'))['remainingQuantity'], quantity(1000));
      expect((await stock('later'))['remainingCostCents'], 1000);
      final before = await stock('later');
      final retry = await sales.undoReceipt(
        saved.id,
        now.add(const Duration(minutes: 1)),
      );
      expect(retry.voidedAt, now);
      expect(await stock('later'), before);
      expect(await summary(), {
        ...FinancialSummaryService.initialValues,
        'additionalIncomeCents': 500,
        'operatingExpenseCents': 300,
      });
    },
  );

  test('Missing original batch prevents partial undo and leaves the receipt active', () async {
    final saved = await sales.recordSale('event', cart(), 'sale1');
    final before = await stock('first');
    final beforeSummary = await summary();
    await db.collection('stock_batches').doc('later').delete();
    await expectFailure('missing-batch', sales.undoReceipt(saved.id, now));
    expect(await stock('first'), before);
    expect((await sales.getReceipt(saved.id))!.status, ReceiptStatus.active);
    expect(await summary(), beforeSummary);
  });

  test(
    'Legacy receipts remain readable but cannot invent restoration quantities',
    () async {
      final receipt = Receipt(
        id: 'legacy',
        eventId: 'event',
        requestId: 'legacy',
        soldAt: now,
        items: [
          ReceiptLine(
            productId: 'burger',
            productNameSnapshot: 'Burger',
            quantity: 1,
            unitSellingPriceCents: 1200,
            lineCostCents: 100,
          ),
        ],
      );
      await db
          .collection('receipts')
          .doc(receipt.id)
          .set(sales.receiptToMap(receipt));
      final before = await stock('first');
      expect((await sales.getReceipt(receipt.id))!.totalRevenueCents(), 1200);
      await expectFailure(
        'missing-allocations',
        sales.undoReceipt(receipt.id, now),
      );
      expect(await stock('first'), before);
    },
  );

  test('Closing is idempotent, keeps event links and blocks new sales and stock undo', () async {
    final saved = await sales.recordSale('event', cart(), 'sale1');
    final events = BusinessEventService(db: db);
    final closed = await events.closeEvent('event');
    expect(closed.status, EventStatus.closed);
    expect(closed.closedAt, isNotNull);
    expect((await events.closeEvent('event')).closedAt, closed.closedAt);
    expect(
      (await db.collection('events').doc('event').get()).data()!['hasReceipts'],
      true,
    );
    final before = await stock('later');
    final beforeSummary = await summary();
    await expectFailure(
      'inactive-event',
      sales.recordSale('event', cart(quantity: 1), 'new'),
    );
    await expectFailure('closed-event', sales.undoReceipt(saved.id, now));
    expect(await stock('later'), before);
    expect((await sales.getReceipt(saved.id))!.status, ReceiptStatus.active);
    expect(await summary(), beforeSummary);
  });

  test(
    'New events start at zero and create retries never reset sales',
    () async {
      final events = BusinessEventService(db: db);
      BusinessEvent value() =>
          BusinessEvent(name: 'New event', startDate: now, endDate: now);
      final event = await events.addEvent(value(), requestId: 'newEvent');
      expect(await summary(event.id!), FinancialSummaryService.initialValues);
      expect((await db.collection('receipts').get()).docs, isEmpty);
      final receipt = await sales.recordSale(
        event.id!,
        cart(quantity: 1),
        'newSale',
      );
      final before = await summary(event.id!);
      await events.addEvent(value(), requestId: 'newEvent');
      expect(await summary(event.id!), before);
      expect(before['salesRevenueCents'], receipt.totalRevenueCents());
      expect(before['cogsCents'], receipt.totalCostCents());
      expect(before['receiptCount'], 1);
    },
  );

  test('Each event keeps its own sales totals and Finance fields', () async {
    final events = BusinessEventService(db: db);
    final other = await events.addEvent(
      BusinessEvent(name: 'Other', startDate: now, endDate: now),
    );
    final first = await sales.recordSale(
      'event',
      cart(quantity: 1),
      'eventSale',
    );
    await db.collection('financialSummaries').doc('event').update({
      'additionalIncomeCents': 500,
      'operatingExpenseCents': 300,
    });
    final second = await sales.recordSale(
      'event',
      cart(quantity: 1),
      'eventSale2',
    );
    final separate = await sales.recordSale(
      other.id!,
      cart(quantity: 1),
      'otherSale',
    );
    expect(await summary(), {
      'salesRevenueCents':
          first.totalRevenueCents() + second.totalRevenueCents(),
      'cogsCents': first.totalCostCents() + second.totalCostCents(),
      'receiptCount': 2,
      'additionalIncomeCents': 500,
      'operatingExpenseCents': 300,
    });
    expect(await summary(other.id!), {
      ...FinancialSummaryService.initialValues,
      'salesRevenueCents': separate.totalRevenueCents(),
      'cogsCents': separate.totalCostCents(),
      'receiptCount': 1,
    });
    await sales.undoReceipt(second.id, now);
    expect((await summary())['cogsCents'], first.totalCostCents());
    expect((await summary(other.id!))['receiptCount'], 1);
  });

  test(
    'Missing summaries include old active receipts before a new stock sale',
    () async {
      final first = await sales.recordSale('event', cart(), 'oldActive');
      final voided = await sales.recordSale(
        'event',
        cart(quantity: 1),
        'oldVoided',
      );
      await sales.undoReceipt(voided.id, now);
      await db.collection('financialSummaries').doc('event').delete();
      final added = await sales.recordSale(
        'event',
        cart(quantity: 1),
        'newSale',
      );
      expect(await summary(), {
        ...FinancialSummaryService.initialValues,
        'salesRevenueCents':
            first.totalRevenueCents() + added.totalRevenueCents(),
        'cogsCents': first.totalCostCents() + added.totalCostCents(),
        'receiptCount': 2,
      });
    },
  );

  test(
    'Retry of an old sale initializes totals without deducting stock again',
    () async {
      final saved = await sales.recordSale('event', cart(), 'oldSale');
      final before = await stock('later');
      await db.collection('financialSummaries').doc('event').delete();
      final retry = await sales.recordSale('event', cart(), 'oldSale');
      expect(retry.id, saved.id);
      expect(await stock('later'), before);
      expect((await summary())['receiptCount'], 1);
      expect((await summary())['cogsCents'], saved.totalCostCents());
    },
  );

  test('Undo initializes a missing summary and restores the exact stock and totals', () async {
    final saved = await sales.recordSale('event', cart(), 'oldSale');
    await db.collection('financialSummaries').doc('event').delete();
    await sales.undoReceipt(saved.id, now);
    expect(await summary(), FinancialSummaryService.initialValues);
    expect((await stock('first'))['remainingQuantity'], quantity(1000));
    expect((await stock('later'))['remainingQuantity'], quantity(5000));
    expect((await stock('later'))['remainingCostCents'], 1000);
  });

  test('Summary errors prevent all sale and stock undo writes', () async {
    final ref = db.collection('financialSummaries').doc('event');
    await ref.set({
      ...FinancialSummaryService.initialValues,
      'cogsCents': null,
    });
    final firstBefore = await stock('first');
    final laterBefore = await stock('later');
    await expectLater(
      sales.recordSale('event', cart(), 'badSummary'),
      throwsA(isA<TypeError>()),
    );
    expect(await stock('first'), firstBefore);
    expect(await stock('later'), laterBefore);
    expect((await db.collection('receipts').get()).docs, isEmpty);
    await ref.set(FinancialSummaryService.initialValues);
    final saved = await sales.recordSale('event', cart(), 'valid');
    final soldFirst = await stock('first');
    final soldLater = await stock('later');
    await ref.update({'receiptCount': 0});
    await expectLater(sales.undoReceipt(saved.id, now), throwsException);
    expect(await stock('first'), soldFirst);
    expect(await stock('later'), soldLater);
    expect((await sales.getReceipt(saved.id))!.status, ReceiptStatus.active);
    expect((await summary())['salesRevenueCents'], saved.totalRevenueCents());
  });

  test('Empty events delete their zero summary but Finance balances prevent deletion', () async {
    final events = BusinessEventService(db: db);
    final event = await events.addEvent(
      BusinessEvent(name: 'Empty', startDate: now, endDate: now),
    );
    final ref = db.collection('financialSummaries').doc(event.id);
    await ref.update({'operatingExpenseCents': 100});
    await expectLater(events.deleteEvent(event.id!), throwsException);
    expect((await db.collection('events').doc(event.id).get()).exists, true);
    await ref.update({'operatingExpenseCents': 0});
    await events.deleteEvent(event.id!);
    expect((await db.collection('events').doc(event.id).get()).exists, false);
    expect((await ref.get()).exists, false);
  });
}
