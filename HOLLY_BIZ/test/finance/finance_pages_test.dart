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
import 'package:holly_biz/models/financial_entry.dart';
import 'package:holly_biz/models/financial_summary.dart';
import 'package:holly_biz/models/enums.dart';

class MockBusinessEventService extends Mock implements BusinessEventService {}

class MockFinancialSummaryService extends Mock
    implements FinancialSummaryService {}

class MockFinancialEntryService extends Mock implements FinancialEntryService {}

class MockSalesService extends Mock implements SalesService {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      FinancialEntry(
        id: 'fallback',
        eventId: 'event_001',
        type: EntryType.additionalIncome,
        amountCents: 0,
        occurredAt: DateTime.now(),
      ),
    );
    registerFallbackValue(EntryType.additionalIncome);
  });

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

  //TC-13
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

  // TC-49
  testWidgets("Test the add entry function (valid)", (
    WidgetTester tester,
  ) async {
    when(() => mockEntryService.addEntry(any())).thenAnswer((_) async {});
    when(
      () => mockSummaryService.applyEntryToSummary(
        eventId: any(named: 'eventId'),
        type: any(named: 'type'),
        amountCents: any(named: 'amountCents'),
      ),
    ).thenAnswer((_) async {});

    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: appStore,
        child: const MaterialApp(home: Scaffold(body: EventFinancesPage())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text("+ Add Entry"));
    await tester.pumpAndSettle();

    expect(find.text("Add Financial Entry"), findsOneWidget);

    final labelField = find.widgetWithText(TextField, "Label");
    final amountField = find.widgetWithText(TextField, "Amount (RM)");

    await tester.enterText(labelField, "testEntry");
    await tester.enterText(amountField, "150.00");
    await tester.pumpAndSettle();

    await tester.tap(find.text("Save"));
    await tester.pumpAndSettle();

    verify(() => mockEntryService.addEntry(any())).called(1);
    verify(
      () => mockSummaryService.applyEntryToSummary(
        eventId: 'event_001',
        type: EntryType.additionalIncome,
        amountCents: 15000,
      ),
    ).called(1);

    expect(find.text("Entry added"), findsOneWidget);
  });

  // TC-50
  testWidgets("Test the add entry function (invalid)", (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: appStore,
        child: const MaterialApp(home: Scaffold(body: EventFinancesPage())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text("+ Add Entry"));
    await tester.pumpAndSettle();

    final labelField = find.widgetWithText(TextField, "Label");
    final amountField = find.widgetWithText(TextField, "Amount (RM)");

    await tester.enterText(labelField, "testEntry");
    await tester.enterText(amountField, "0");
    await tester.pumpAndSettle();

    await tester.tap(find.text("Save"));
    await tester.pumpAndSettle();

    expect(find.text("Enter a Valid Amount Greater than 0"), findsOneWidget);

    verifyNever(() => mockEntryService.addEntry(any()));
  });

  // TC-51
  testWidgets("Test the add entry function (boundary)", (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: appStore,
        child: const MaterialApp(home: Scaffold(body: EventFinancesPage())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text("+ Add Entry"));
    await tester.pumpAndSettle();

    // 2. Enter invalid amount (0)
    final labelField = find.widgetWithText(TextField, "Label");
    final amountField = find.widgetWithText(TextField, "Amount (RM)");

    await tester.enterText(labelField, "testEntry");
    await tester.enterText(amountField, "-1");
    await tester.pumpAndSettle();

    await tester.tap(find.text("Save"));
    await tester.pumpAndSettle();

    expect(find.text("Enter a Valid Amount Greater than 0"), findsOneWidget);

    verifyNever(() => mockEntryService.addEntry(any()));
  });
}
