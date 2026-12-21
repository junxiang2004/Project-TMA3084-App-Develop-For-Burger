import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import 'package:holly_biz/screens/finance/report_pages.dart';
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

    final testEvent1 = BusinessEvent(
      id: 'event_001',
      name: 'Spring Burger Fest',
      startDate: DateTime(2026, 6, 1),
      endDate: DateTime(2026, 6, 5),
      status: EventStatus.open,
    );

    final testEvent2 = BusinessEvent(
      id: 'event_002',
      name: 'Summer Burger Fest',
      startDate: DateTime(2026, 7, 1),
      endDate: DateTime(2026, 7, 5),
      status: EventStatus.open,
    );

    final testSummary1 = FinancialSummary(
      eventId: 'event_001',
      salesRevenueCents: 100000,
      additionalIncomeCents: 20000,
      operatingExpenseCents: 30000,
      cogsCents: 15000,
      receiptCount: 10,
    );

    final testSummary2 = FinancialSummary(
      eventId: 'event_002',
      salesRevenueCents: 80000,
      additionalIncomeCents: 10000,
      operatingExpenseCents: 20000,
      cogsCents: 10000,
      receiptCount: 8,
    );

    when(() => mockEventService.getEvents())
        .thenAnswer((_) => Stream.value([testEvent1, testEvent2]));
    when(() => mockSummaryService.getSummary('event_001'))
        .thenAnswer((_) => Stream.value(testSummary1));
    when(() => mockSummaryService.getSummary('event_002'))
        .thenAnswer((_) => Stream.value(testSummary2));
    when(() => mockEntryService.getEntries('event_001'))
        .thenAnswer((_) => Stream.value([]));
    when(() => mockEntryService.getEntries('event_002'))
        .thenAnswer((_) => Stream.value([]));

    appStore = AppStore(
      eventService: mockEventService,
      summaryService: mockSummaryService,
      entryService: mockEntryService,
      salesService: mockSalesService,
    );
  });

  //TC-16
  testWidgets("Check the Financial Records Page is shown properly", (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: appStore,
        child: const MaterialApp(
          home: FinancialRecordsPage(
            eventId: 'event_001',
            compareEventId: 'event_002',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text("Financial Records"), findsOneWidget);
    expect(find.text("A • Spring Burger Fest"), findsOneWidget);
    expect(find.text("B • Summer Burger Fest"), findsOneWidget);

    expect(find.text("MYR"), findsOneWidget);
    expect(find.text("A"), findsOneWidget);
    expect(find.text("B"), findsOneWidget);
    expect(find.text("Income"), findsOneWidget);
    expect(find.text("Ingredient Used"), findsOneWidget);
    expect(find.text("Operating Expenses"), findsOneWidget);
    expect(find.text("Event Profit"), findsOneWidget);

    expect(find.text("Income Change"), findsOneWidget);
    expect(find.text("Profit Change"), findsOneWidget);
  });

  //TC-17
  testWidgets("Check the Comparison financial data is being shown correctly", (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: appStore,
        child: const MaterialApp(
          home: FinancialRecordsPage(
            eventId: 'event_001',
            compareEventId: 'event_002',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text("RM 1200.00"), findsOneWidget); // income
    expect(find.text("RM 150.00"), findsOneWidget); // cogs
    expect(find.text("RM 300.00"), findsOneWidget); // operating
    expect(find.text("RM 750.00"), findsOneWidget); // profit

    expect(find.text("RM 900.00"), findsOneWidget); // income
    expect(find.text("RM 100.00"), findsOneWidget); // cogs
    expect(find.text("RM 200.00"), findsOneWidget); // operating
    expect(find.text("RM 600.00"), findsOneWidget); // profit

    expect(find.text("+ 33.33 %"), findsOneWidget); // income percentage
    expect(find.text("+ 25.00 %"), findsOneWidget); // profit percentage
  });
}
