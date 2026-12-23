import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:holly_biz/models/app_error.dart';
import 'package:holly_biz/models/sale_item.dart';
import 'package:holly_biz/services/sales_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';

class MockFirestore extends Mock implements FirebaseFirestore {}

void main() {
  // TC24
  test('TC-24: Reject sale without products', () async {
    final mockFirestore = MockFirestore();
    final salesService = SalesService(db: mockFirestore);

    await expectLater(
      salesService.recordSale('event-001', [], 'req-024'),
      throwsA(
        isA<AppError>().having(
              (error) => error.code,
          'code',
          'invalid-items',
        ),
      ),
    );
  });

  // TC25
  test('TC-25: Reject negative sale quantity', () async {
    final mockFirestore = MockFirestore();
    final salesService = SalesService(db: mockFirestore);

    final item = SaleItem(
      productId: 'product-001',
      quantity: -1,
      expectedProductVersion: 1,
    );

    await expectLater(
      salesService.recordSale('event-001', [item], 'req-025'),
      throwsA(
        isA<AppError>().having(
              (error) => error.code,
          'code',
          'invalid-items',
        ),
      ),
    );
  });

  group('Sales stock', () { // Prepare test data for TC-46 and TC-47 : an active event, a burger and 3 buns.
    late FakeFirebaseFirestore db;
    late SalesService salesService;

    setUp(() async {
      db = FakeFirebaseFirestore();
      salesService = SalesService(db: db);
      final now = DateTime.now();

      await db.collection('events').doc('event-046').set({
        'name': 'Campus Market',
        'status': 'Open',
        'startDate': Timestamp.fromDate(now.subtract(const Duration(days: 1))),
        'endDate': Timestamp.fromDate(now.add(const Duration(days: 1))),
      });

      await db.collection('products').doc('burger').set({
        'name': 'Burger',
        'sellingPriceCents': 1200,
        'isActive': true,
        'version': 1,
        'recipe': [
          {
            'ingredientId': 'bun',
            'quantityPerProduct': {'milliUnits': 1000, 'unit': 'pcs'},
          },
        ],
      });

      await db.collection('ingredients').doc('bun').set({
        'name': 'Bun',
        'unit': 'pcs',
        'isActive': true,
      });

      await db.collection('stock_batches').doc('batch-046').set({
        'ingredientId': 'bun',
        'receivedQuantity': {'milliUnits': 3000, 'unit': 'pcs'},
        'remainingQuantity': {'milliUnits': 3000, 'unit': 'pcs'},
        'purchaseCostCents': 300,
        'remainingCostCents': 300,
        'receivedAt': Timestamp.fromDate(now.subtract(const Duration(days: 1))),
        'expiryDate': Timestamp.fromDate(now.add(const Duration(days: 7))),
        'version': 1,
      });
    });

    // TC46
    test('TC-46: Sell the last available stock', () async {
      final item = SaleItem(
        productId: 'burger',
        quantity: 3,
        expectedProductVersion: 1,
      );

      await salesService.recordSale('event-046', [item], 'req-046');

      final receipts = await db.collection('receipts').get();
      final stock =
      await db.collection('stock_batches').doc('batch-046').get();

      expect(receipts.docs.length, 1);

      final saved = receipts.docs.single;
      final receipt = salesService.receiptFromMap(saved.id, saved.data());

      expect(receipt.totalRevenueCents(), 3600);
      expect(stock.data()!['remainingQuantity']['milliUnits'], 0);
    });

    // TC47
    test('TC-47: Reject sale before event starts', () async {
      final now = DateTime.now();

      // Change the event to start tomorrow
      await db.collection('events').doc('event-046').update({
        'startDate': Timestamp.fromDate(now.add(const Duration(days: 1))),
        'endDate': Timestamp.fromDate(now.add(const Duration(days: 2))),
      });

      final item = SaleItem(
        productId: 'burger',
        quantity: 1,
        expectedProductVersion: 1,
      );

      await expectLater(
        salesService.recordSale('event-046', [item], 'req-047'),
        throwsA(
          isA<AppError>().having(
                (error) => error.code,
            'code',
            'inactive-event',
          ),
        ),
      );

      final stock =
      await db.collection('stock_batches').doc('batch-046').get();
      final receipts = await db.collection('receipts').get();

      expect(stock.data()!['remainingQuantity']['milliUnits'], 3000);
      expect(receipts.docs, isEmpty);
    });
  });
}