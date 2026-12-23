import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:holly_biz/screens/EVENT/event_pages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:holly_biz/services/business_event_service.dart';
import 'package:holly_biz/models/business_event.dart';
import 'package:holly_biz/services/sales_service.dart';
import 'package:holly_biz/services/financial_entry_service.dart';
import 'package:holly_biz/services/financial_summary_service.dart';
import 'package:holly_biz/services/app_store.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class MockBusinessEventService extends Mock implements BusinessEventService {}

class MockFirestore extends Mock implements FirebaseFirestore {}

class MockSaleService extends Mock implements SalesService {}

class MockFinancialEntryService extends Mock implements FinancialEntryService {}

class MockFinancialSummaryService extends Mock
    implements FinancialSummaryService {}

void main() {
  group('Event page', () {
    late BusinessEvent event;
    late MockBusinessEventService mockEventService;
    late MockSaleService mockSalesService;
    late MockFinancialEntryService mockEntryService;
    late MockFinancialSummaryService mockSummaryService;
    late AppStore appStore;
    late Widget testApp;

    setUp(() {
      event = BusinessEvent(
        id: 'event-020',
        name: 'Test Event',
        location: 'test location',
        startDate: DateTime(2026, 12, 10),
        endDate: DateTime(2026, 12, 20),
      );

      mockEventService = MockBusinessEventService();
      mockSalesService = MockSaleService();
      mockEntryService = MockFinancialEntryService();
      mockSummaryService = MockFinancialSummaryService();

      when(() => mockEventService.getEvents())
          .thenAnswer((_) => Stream.value([]));
      when(() => mockSalesService.getProducts())
          .thenAnswer((_) => Stream.value([]));
      when(() => mockSalesService.getReceipts())
          .thenAnswer((_) => Stream.value([]));
      when(() => mockEventService.addEvent(event, requestId: 'req-020'))
          .thenAnswer((_) async => event);

      testApp = ChangeNotifierProvider<AppStore>(
        create: (_) {
          appStore = AppStore(
            eventService: mockEventService,
            salesService: mockSalesService,
            entryService: mockEntryService,
            summaryService: mockSummaryService,
          );
          return appStore;
        },
        child: const MaterialApp(home: EventPage()),
      );
    });

    // TC10
    test('TC-10 : Create event function (valid)', () async {
      final event = BusinessEvent(
        name: 'Test Event',
        location: 'test Location',
        startDate: DateTime(2026, 12, 10),
        endDate: DateTime(2026, 12, 20),
      );
      final mockEventService = MockBusinessEventService();
      final mockSalesService = MockSaleService();
      final mockEntryService = MockFinancialEntryService();
      final mockSummaryService = MockFinancialSummaryService();

      when(() => mockEventService.addEvent(event, requestId: 'req-001'))
          .thenAnswer((_) async => event);

      when(() => mockEventService.getEvents())
          .thenAnswer((_) => const Stream.empty());
      when(() => mockSalesService.getProducts())
          .thenAnswer((_) => const Stream.empty());
      when(() => mockSalesService.getReceipts())
          .thenAnswer((_) => const Stream.empty());

      final appStore = AppStore(
        eventService: mockEventService,
        salesService: mockSalesService,
        entryService: mockEntryService,
        summaryService: mockSummaryService,
      );

      addTearDown(appStore.dispose);

      final savedEvent = await appStore.createEvent(event, 'req-001');

      expect(appStore.events.length, 1);
      expect(appStore.events, contains(savedEvent));
    });

    // TC11
    test('TC-11: Reject invalid event dates', () {
      final event = BusinessEvent(
        name: 'Test Event',
        location: 'test location',
        startDate: DateTime(2026, 12, 20),
        endDate: DateTime(2026, 12, 10),
      );

      final mockFirestore = MockFirestore();
      final eventService = BusinessEventService(db: mockFirestore);

      expect(() => eventService.eventToMap(event), throwsException);
    });

    // TC20
    testWidgets('TC-20: New event is shown properly', (tester) async {
      await tester.pumpWidget(testApp);
      await tester.pumpAndSettle();

      expect(
        find.text('No events yet. Create your first event.'),
        findsOneWidget,
      );

      await appStore.createEvent(event, 'req-020');
      await tester.pumpAndSettle();

      expect(find.text('Test Event'), findsOneWidget);
      expect(
        find.text('No events yet. Create your first event.'),
        findsNothing,
      );
    });

    // TC31
    testWidgets('TC-31: Event page shows a sample event', (tester) async {
      when(() => mockEventService.getEvents())
          .thenAnswer((_) => Stream.value([event]));

      await tester.pumpWidget(testApp);
      await tester.pumpAndSettle();

      expect(find.text('Your Events'), findsOneWidget);
      expect(find.text('Test Event'), findsOneWidget);
      expect(find.textContaining('test location'), findsOneWidget);
      expect(find.textContaining('10 Dec - 20 Dec'), findsOneWidget);
    });
  });
}
