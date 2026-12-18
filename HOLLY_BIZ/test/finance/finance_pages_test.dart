import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import 'package:holly_biz/screens/finance/finance_pages.dart';
import 'package:holly_biz/services/app_store.dart';
import 'package:holly_biz/services/business_event_service.dart';
import 'package:holly_biz/services/financial_summary_service.dart';
import 'package:holly_biz/services/financial_entry_service.dart';
import 'package:holly_biz/services/sales_service.dart';
import 'package:holly_biz/models/business_event.dart';
import 'package:holly_biz/models/financial_summary.dart';
import 'package:holly_biz/models/enums.dart';

class MockBusinessEventService extends Mock implements BusinessEventService {}

class MockFinancialSummaryService extends Mock
    implements FinancialSummaryService {}

class MockFinancialEntryService extends Mock implements FinancialEntryService {}

class MockSalesService extends Mock implements SalesService {}

void main() {
  late MockBusinessEventService mockEventService;
  late MockFinancialSummaryService mockSummaryService;
  late MockFinancialEntryService mockEntryService;
  late MockSalesService mockSalesService;
  late AppStore appStore;

  setUp(() {
    mockEventService = MockBusinessEventService();
    mockSummaryService = MockFinancialSummaryService();
    mockEntryService = MockFinancialEntryService();
    mockSalesService = MockSalesService();

    final testEvent = BusinessEvent(
      id: 'event_001',
      name: 'Spring Burger Fest',
      startDate: DateTime(2026, 6, 1),
      endDate: DateTime(2026, 6, 5),
      status: EventStatus.open,
    );

    final testSummary = FinancialSummary(
      eventId: 'event_001',
      salesRevenueCents: 100000,
      additionalIncomeCents: 20000,
      operatingExpenseCents: 30000,
      cogsCents: 15000,
      receiptCount: 10,
    );

    when(() => mockEventService.getEvents())
        .thenAnswer((_) => Stream.value([testEvent]));
    when(() => mockSummaryService.getSummary('event_001'))
        .thenAnswer((_) => Stream.value(testSummary));
    when(() => mockEntryService.getEntries('event_001'))
        .thenAnswer((_) => Stream.value([]));

    appStore = AppStore(
      eventService: mockEventService,
      summaryService: mockSummaryService,
      entryService: mockEntryService,
      salesService: mockSalesService,
    );
  });

  // TC-12
  testWidgets("Check the financial record is shown properly", (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: appStore,
        child: const MaterialApp(home: Scaffold(body: EventFinancesPage())),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text("Spring Burger Fest"), findsOneWidget);
    expect(find.text("Current Event Profits"), findsOneWidget);

    expect(find.text("Income"), findsOneWidget);
    expect(find.text('Ingredients used'), findsOneWidget);
    expect(find.text('Operating expenses'), findsOneWidget);
  });

  //TC-13 test case would need to change
  testWidgets("Check the financial record which there are no sales in event", (
    WidgetTester tester,
  ) async {
    final noSalesSummary = FinancialSummary(
      eventId: 'event_001',
      salesRevenueCents: 0,
      additionalIncomeCents: 0,
      operatingExpenseCents: 0,
      cogsCents: 0,
      receiptCount: 0,
    );

    when(() => mockSummaryService.getSummary('event_001'))
        .thenAnswer((_) => Stream.value(noSalesSummary));

    appStore = AppStore(
      eventService: mockEventService,
      summaryService: mockSummaryService,
      entryService: mockEntryService,
      salesService: mockSalesService,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: appStore,
        child: const MaterialApp(home: Scaffold(body: EventFinancesPage())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Spring Burger Fest"), findsOneWidget);
    expect(find.text("Current Event Profits"), findsOneWidget);

    expect(find.text("Income"), findsOneWidget);
    expect(find.text('Ingredients used'), findsOneWidget);
    expect(find.text('Operating expenses'), findsOneWidget);

    expect(find.text("RM 0.00"), findsWidgets);
  });
}
