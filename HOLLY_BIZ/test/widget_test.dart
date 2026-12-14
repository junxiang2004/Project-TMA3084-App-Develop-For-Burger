import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holly_biz_demo/main.dart';
import 'package:holly_biz_demo/screens/finance/finance_pages.dart'
    as finance_pages;
import 'package:holly_biz_demo/screens/finance/financial_dashboard_pages.dart'
    as dashboard_pages;
import 'package:holly_biz_demo/screens/finance/report_pages.dart'
    as report_pages;
import 'package:holly_biz_demo/services/business_event_service.dart';
import 'package:holly_biz_demo/services/financial_entry_service.dart';
import 'package:holly_biz_demo/services/financial_summary_service.dart';
import 'package:holly_biz_demo/services/sales_service.dart';

Future<void> selectTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

/// Uses the outer shell Scaffold (which owns the NavigationBar & route) when
/// a page also nests an inner Scaffold.
BuildContext shellContext(WidgetTester tester) => tester.element(
  find.ancestor(
    of: find.byType(NavigationBar),
    matching: find.byType(Scaffold),
  ),
);

void _installFakeServices(FakeFirebaseFirestore db) {
  final events = BusinessEventService(db: db);
  final entries = FinancialEntryService(db: db);
  final summaries = FinancialSummaryService(db: db);
  final sales = SalesService(db: db);

  finance_pages.eventService = events;
  finance_pages.entryService = entries;
  finance_pages.summaryService = summaries;

  dashboard_pages.eventService = events;
  dashboard_pages.entryService = entries;
  dashboard_pages.summaryService = summaries;
  dashboard_pages.salesService = sales;

  report_pages.eventService = events;
  report_pages.entryService = entries;
  report_pages.summaryService = summaries;
}

void _resetDefaultServices() {
  final freshFakeDb = FakeFirebaseFirestore();
  final events = BusinessEventService(db: freshFakeDb);
  final entries = FinancialEntryService(db: freshFakeDb);
  final summaries = FinancialSummaryService(db: freshFakeDb);
  final sales = SalesService(db: freshFakeDb);

  finance_pages.eventService = events;
  finance_pages.entryService = entries;
  finance_pages.summaryService = summaries;

  dashboard_pages.eventService = events;
  dashboard_pages.entryService = entries;
  dashboard_pages.summaryService = summaries;
  dashboard_pages.salesService = sales;

  report_pages.eventService = events;
  report_pages.entryService = entries;
  report_pages.summaryService = summaries;
}

void main() {
  late FakeFirebaseFirestore fakeDb;

  setUp(() async {
    fakeDb = FakeFirebaseFirestore();
    await fakeDb.collection('events').doc('evt-1').set({
      'name': 'Test Event',
      'location': 'Kota Samarahan',
      'startDate': Timestamp.fromDate(DateTime(2026, 12, 1)),
      'endDate': Timestamp.fromDate(DateTime(2026, 12, 2)),
      'status': 'Open',
      'closedAt': null,
    });
    _installFakeServices(fakeDb);
  });

  tearDown(() {
    _resetDefaultServices();
  });

  testWidgets('Tabs select module destinations without stacking routes', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(ModalRoute.of(shellContext(tester))!.settings.name, '/');
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
    expect(Navigator.of(shellContext(tester)).canPop(), isFalse);

    for (final destination in [
      ('Sales', '/sales', 1),
      ('Stock', '/inventory', 2),
      ('Home', '/home', 0),
    ]) {
      await selectTab(tester, destination.$1);
      expect(
        ModalRoute.of(shellContext(tester))!.settings.name,
        destination.$2,
      );
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        destination.$3,
      );
      expect(find.byTooltip('Back'), findsNothing);
      expect(Navigator.of(shellContext(tester)).canPop(), isFalse);
    }
  });

  testWidgets('Every More destination opens and Back returns to its menu', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await selectTab(tester, 'More');

    for (final destination in [
      ('Product costing', '/product-costing'),
      ('Event finances', '/event-finances'),
      ('Financial records', '/financial-records'),
      ('Performance', '/performance'),
      ('Compare events', '/compare-events'),
      ('AI insights', '/ai-insights'),
      ('Settings', '/settings'),
    ]) {
      final menuItem = find.descendant(
        of: find.byType(ListView),
        matching: find.text(destination.$1),
      );
      await tester.scrollUntilVisible(
        menuItem,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(menuItem);
      await tester.pumpAndSettle();

      expect(
        ModalRoute.of(shellContext(tester))!.settings.name,
        destination.$2,
      );
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        3,
      );

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(ModalRoute.of(shellContext(tester))!.settings.name, '/more');
    }
  });

  testWidgets('Subpage navigation can return to More or reset to Home', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await selectTab(tester, 'More');
    await tester.tap(find.text('Product costing'));
    await tester.pumpAndSettle();

    await selectTab(tester, 'More');
    expect(ModalRoute.of(shellContext(tester))!.settings.name, '/more');
    expect(Navigator.of(shellContext(tester)).canPop(), isFalse);

    await tester.tap(find.text('Product costing'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Home'));
    await tester.pumpAndSettle();

    expect(ModalRoute.of(shellContext(tester))!.settings.name, '/home');
    expect(Navigator.of(shellContext(tester)).canPop(), isFalse);
  });

  testWidgets('Menu remains reachable on a narrow screen with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(2),
        ),
        child: MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await selectTab(tester, 'More');
    final settingsItem = find.descendant(
      of: find.byType(ListView),
      matching: find.text('Settings'),
    );
    await tester.scrollUntilVisible(
      settingsItem,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(settingsItem);
    await tester.pumpAndSettle();

    expect(ModalRoute.of(shellContext(tester))!.settings.name, '/settings');
    expect(tester.takeException(), isNull);
  });
}
