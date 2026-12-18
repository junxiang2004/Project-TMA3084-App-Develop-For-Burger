import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holly_biz/screens/finance/bar_chart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';

import 'package:holly_biz/screens/finance/financial_dashboard_pages.dart';
import 'package:holly_biz/services/app_store.dart';
import 'package:holly_biz/services/business_event_service.dart';
import 'package:holly_biz/services/financial_summary_service.dart';
import 'package:holly_biz/services/financial_entry_service.dart';
import 'package:holly_biz/services/sales_service.dart';
import 'package:holly_biz/models/business_event.dart';
import 'package:holly_biz/models/financial_summary.dart';
import 'package:holly_biz/models/enums.dart';
import 'package:holly_biz/models/receipt.dart';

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

  late BusinessEvent testEvent;
  late FinancialSummary testSummary;
  late List<EventDailyFinance> testSalesData;

  setUp(() {
    mockEventService = MockBusinessEventService();
    mockSummaryService = MockFinancialSummaryService();
    mockEntryService = MockFinancialEntryService();
    mockSalesService = MockSalesService();

    testEvent = BusinessEvent(
      id: 'event_001',
      name: 'Spring Burger Fest',
      startDate: DateTime(2026, 6, 1),
      endDate: DateTime(2026, 6, 5),
      status: EventStatus.open,
    );

    testSummary = FinancialSummary(
      eventId: 'event_001',
      salesRevenueCents: 2400,
      additionalIncomeCents: 0,
      operatingExpenseCents: 0,
      cogsCents: 900,
      receiptCount: 1,
    );

    List<Receipt> testReceipt = [
      Receipt(
        id: "test1",
        eventId: "event_001",
        requestId: "event_001",
        soldAt: DateTime(2026, 6, 1),
        items: [
          ReceiptLine(
            productId: "testProduct_001",
            productNameSnapshot: "testProduct_001_name",
            quantity: 1,
            unitSellingPriceCents: 1200,
            lineCostCents: 450,
          ),
        ],
        status: ReceiptStatus.active,
      ),
      Receipt(
        id: "test1",
        eventId: "event_001",
        requestId: "event_001",
        soldAt: DateTime(2026, 6, 2),
        items: [
          ReceiptLine(
            productId: "testProduct_002",
            productNameSnapshot: "testProduct_002_name",
            quantity: 1,
            unitSellingPriceCents: 2400,
            lineCostCents: 1000,
          ),
        ],
        status: ReceiptStatus.active,
      ),
    ];

    testSalesData = dailyFinance(
      event: testEvent,
      receipts: testReceipt,
      entries: [],
    );

    when(() => mockEventService.getEvents())
        .thenAnswer((_) => Stream.value([testEvent]));
    when(() => mockSummaryService.getSummary('event_001'))
        .thenAnswer((_) => Stream.value(testSummary));
    when(() => mockEntryService.getEntries('event_001'))
        .thenAnswer((_) => Stream.value([]));
    when(() => mockSalesService.getReceipts())
        .thenAnswer((_) => Stream.value(testReceipt));

    appStore = AppStore(
      eventService: mockEventService,
      summaryService: mockSummaryService,
      entryService: mockEntryService,
      salesService: mockSalesService,
    );
  });

  //TC-14
  testWidgets("Check the chart is being shown properly", (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: appStore,
        child: const MaterialApp(
          home: Scaffold(body: FinancialDashboardPages()),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text("Spring Burger Fest"), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
    expect(find.text('Income'), findsOneWidget);
    expect(find.text('Expenses'), findsOneWidget);
    expect(find.text('Profit (+)'), findsOneWidget);
    expect(find.textContaining('Loss (-)'), findsOneWidget);
  });

  //TC-15
  testWidgets("Check the chart is being shown correctly", (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: appStore,
        child: MaterialApp(
          home: Scaffold(
            body: EventFinanceBarChart(
              data: testSalesData,
              currencySymbol: "RM",
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final barChart = tester.widget<BarChart>(find.byType(BarChart));

    expect(find.byType(BarChart), findsOneWidget);
    expect(find.text('Income'), findsOneWidget);
    expect(find.text('Expenses'), findsOneWidget);
    expect(find.text('Profit (+)'), findsOneWidget);
    expect(find.textContaining('Loss (-)'), findsOneWidget);

    expect(barChart.data.barGroups.length, 5);
    expect(barChart.data.barGroups[0].barRods[0].toY, 12.0);
    expect(barChart.data.barGroups[0].barRods[1].toY, 4.5);
    expect(barChart.data.barGroups[0].barRods[2].toY, 7.5);
    expect(barChart.data.barGroups[1].barRods[0].toY, 24.0);
    expect(barChart.data.barGroups[1].barRods[1].toY, 10.0);
    expect(barChart.data.barGroups[1].barRods[2].toY, 14.0);
  });
}
