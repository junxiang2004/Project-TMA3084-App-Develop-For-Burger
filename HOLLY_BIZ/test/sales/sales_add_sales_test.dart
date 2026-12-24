import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:holly_biz/models/business_event.dart';
import 'package:holly_biz/models/enums.dart';
import 'package:holly_biz/models/inventory_models.dart';
import 'package:holly_biz/models/product.dart';
import 'package:holly_biz/models/receipt.dart';
import 'package:holly_biz/screens/sales/sales_pages.dart';
import 'package:holly_biz/services/app_store.dart';
import 'package:holly_biz/services/sales_service.dart';

class MockSalesService extends Mock implements SalesService {}

class MockAppStore extends Mock with ChangeNotifier implements AppStore {}

class MockFirestore extends Mock implements FirebaseFirestore {}

void main() {
  late MockSalesService mockSalesService;
  late MockAppStore mockAppStore;
  late BusinessEvent testEvent;
  late Product testProduct;
  late Receipt testReceipt;

  setUp(() {
    mockSalesService = MockSalesService();
    mockAppStore = MockAppStore();

    testEvent = BusinessEvent(
      id: 'event-001',
      name: 'Spring Burger Fest',
      startDate: DateTime(2026, 6, 1),
      endDate: DateTime(2026, 6, 5),
      status: EventStatus.open,
    );

    testProduct = Product(
      id: 'product-001',
      name: 'Cheeseburger',
      sellingPriceCents: 10000,
      recipe: [
        RecipeItem(
          ingredientId: 'ing-001',
          quantityPerProduct: Quantity(milliUnits: 10, unit: MeasurementUnit.g),
        ),
      ],
      isActive: true,
      version: 1,
    );

    testReceipt = Receipt(
      id: 'receipt-001',
      eventId: 'event-001',
      requestId: 'req-test1',
      soldAt: DateTime.now(),
      items: [
        ReceiptLine(
          productId: 'product-001',
          productNameSnapshot: 'Cheeseburger',
          quantity: 1,
          unitSellingPriceCents: 10000,
          lineCostCents: 3000,
        ),
      ],
    );

    when(() => mockSalesService.newRequestId()).thenReturn('req-test1');
    when(() => mockAppStore.salesService).thenReturn(mockSalesService);
    when(() => mockAppStore.isLoading).thenReturn(false);
    when(() => mockAppStore.loadError).thenReturn(null);
    when(() => mockAppStore.todaysEvents)
        .thenReturn(<BusinessEvent>[testEvent]);
    when(() => mockAppStore.products).thenReturn(<Product>[testProduct]);
    when(() => mockAppStore.eventById('event-001')).thenReturn(testEvent);
    when(() => mockAppStore.productById('product-001')).thenReturn(testProduct);
    when(() => mockAppStore.recordSale(any(), any(), any()))
        .thenAnswer((_) async => testReceipt);
  });

  group('Sales - Record Sale test', () {
    testWidgets(
      'Check the new sales function with 1 active event (auto-selected)',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ChangeNotifierProvider<AppStore>.value(
            value: mockAppStore,
            child: const MaterialApp(home: Scaffold(body: RecordSalePage())),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Single event is displayed automatically
        expect(find.text('Spring Burger Fest'), findsOneWidget);
        expect(find.text('Cheeseburger'), findsOneWidget);

        // 2. Add product quantity (tap + button)
        await tester.tap(find.byIcon(Icons.add));
        await tester.pumpAndSettle();

        // 3. Tap 'Save Sale' button
        await tester.tap(find.text('Save Sale'));
        await tester.pumpAndSettle();

        // 4. Verify recordSale was called on AppStore
        verify(() => mockAppStore.recordSale('event-001', any(), 'req-test1'))
            .called(1);
      },
    );

    // TC-04
    testWidgets(
      'Check the new sales function with 1 active event (auto-selected)',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ChangeNotifierProvider<AppStore>.value(
            value: mockAppStore,
            child: const MaterialApp(home: Scaffold(body: RecordSalePage())),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Single event is displayed automatically
        expect(find.text('Spring Burger Fest'), findsOneWidget);
        expect(find.text('Cheeseburger'), findsOneWidget);

        // 2. Add product quantity (tap + button)
        await tester.tap(find.byIcon(Icons.add));
        await tester.pumpAndSettle();

        // 3. Tap 'Save Sale' button
        await tester.tap(find.text('Save Sale'));
        await tester.pumpAndSettle();

        // 4. Verify recordSale was called on AppStore
        verify(() => mockAppStore.recordSale('event-001', any(), 'req-test1'))
            .called(1);
      },
    );

    // TC-05
    testWidgets(
      'Check selecting event from dropdown when multiple active events exist',
      (WidgetTester tester) async {
        final secondEvent = BusinessEvent(
          id: 'event-002',
          name: 'Summer BBQ Party',
          startDate: DateTime(2026, 6, 1),
          endDate: DateTime(2026, 6, 5),
          status: EventStatus.open,
        );

        when(() => mockAppStore.todaysEvents)
            .thenReturn(<BusinessEvent>[testEvent, secondEvent]);
        when(() => mockAppStore.eventById('event-002')).thenReturn(secondEvent);

        await tester.pumpWidget(
          ChangeNotifierProvider<AppStore>.value(
            value: mockAppStore,
            child: const MaterialApp(home: Scaffold(body: RecordSalePage())),
          ),
        );
        await tester.pumpAndSettle();

        // Dropdown 'Choose event' is shown because there are multiple events
        expect(find.text('Choose event'), findsOneWidget);

        // Open dropdown and select 'Summer BBQ Party'
        await tester.tap(find.text('Choose event'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Summer BBQ Party').last);
        await tester.pumpAndSettle();

        // Add product quantity
        await tester.tap(find.byIcon(Icons.add));
        await tester.pumpAndSettle();

        // Save sale
        await tester.tap(find.text('Save Sale'));
        await tester.pumpAndSettle();

        // Verify recordSale was called with event-002
        verify(() => mockAppStore.recordSale('event-002', any(), 'req-test1'))
            .called(1);
      },
    );
  });

  // TC-18
  testWidgets('TC-18: New sale is shown properly', (WidgetTester tester) async {
    when(() => mockAppStore.activeReceipts).thenReturn(<Receipt>[]);

    when(() => mockAppStore.salesTodayCents).thenReturn(0);

    when(() => mockAppStore.recordSale(any(), any(), any()))
        .thenAnswer((_) async {
          when(() => mockAppStore.activeReceipts)
              .thenReturn(<Receipt>[testReceipt]);

          when(() => mockAppStore.salesTodayCents)
              .thenReturn(testReceipt.totalRevenueCents());

          mockAppStore.notifyListeners();

          return testReceipt;
        });

    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: mockAppStore,
        child: const MaterialApp(home: SalesPage()),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('No recent receipts'), findsOneWidget);

    await tester.ensureVisible(find.text('Record sale'));
    await tester.tap(find.text('Record sale'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save Sale'));
    await tester.tap(find.text('Save Sale'));
    await tester.pumpAndSettle();

    expect(find.text('Receipt receipt-001'), findsOneWidget);
    expect(find.text('No recent receipts'), findsNothing);
    expect(find.text('RM 100.00'), findsNWidgets(2));

    verify(() => mockAppStore.recordSale('event-001', any(), 'req-test1'))
        .called(1);
  });
}
