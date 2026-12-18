import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:holly_biz/models/home_overview.dart';
import 'package:holly_biz/main.dart' as app;
import 'package:holly_biz/screens/finance/home_event_finances_page.dart';
import 'package:holly_biz/screens/main/home_page.dart';
import 'package:holly_biz/services/home_service.dart';
import 'package:holly_biz/shared/common_ui.dart';

class _HomeSource extends HomeService {
  final events = StreamController<HomeEvent?>.broadcast();
  final ingredients = StreamController<List<Map<String, dynamic>>>.broadcast();
  final stock = StreamController<List<Map<String, dynamic>>>.broadcast();
  final receipts = <String, StreamController<List<Map<String, dynamic>>>>{};
  final entries = <String, StreamController<List<Map<String, dynamic>>>>{};
  final eventDetails = <String, StreamController<HomeEvent?>>{};
  final summaries = <String, StreamController<HomeEventFinance?>>{};

  @override
  Stream<HomeEvent?> watchLatestEvent() => events.stream;
  @override
  Stream<HomeEvent?> watchEvent(String eventId) {
    eventDetails[eventId] ??= StreamController<HomeEvent?>.broadcast();
    return eventDetails[eventId]!.stream;
  }

  @override
  Stream<HomeEventFinance?> watchFinancialSummary(String eventId) {
    summaries[eventId] ??= StreamController<HomeEventFinance?>.broadcast();
    return summaries[eventId]!.stream.map((value) => value);
  }

  @override
  Stream<List<Map<String, dynamic>>> watchIngredients() => ingredients.stream;
  @override
  Stream<List<Map<String, dynamic>>> watchStockBatches() => stock.stream;
  @override
  Stream<List<Map<String, dynamic>>> watchReceipts(String eventId) {
    receipts[eventId] ??=
        StreamController<List<Map<String, dynamic>>>.broadcast();
    return receipts[eventId]!.stream;
  }

  @override
  Stream<List<Map<String, dynamic>>> watchEntries(String eventId) {
    entries[eventId] ??=
        StreamController<List<Map<String, dynamic>>>.broadcast();
    return entries[eventId]!.stream;
  }

  void showSale(String eventId, int salesCents, int profitCents) {
    receipts[eventId]!.add([
      {
        'eventId': eventId,
        'status': 'active',
        'soldAt': Timestamp.now(),
        'items': [
          {
            'quantity': 1,
            'unitSellingPriceCents': salesCents,
            'lineCostCents': salesCents - profitCents,
          },
        ],
      },
    ]);
    entries[eventId]!.add([]);
  }

  void showStock(List<ExpiringStock> batches) {
    ingredients.add([
      for (final batch in batches)
        {'id': batch.batchId, 'name': batch.ingredientName, 'isActive': true},
    ]);
    stock.add([
      for (final batch in batches)
        {
          'id': batch.batchId,
          'ingredientId': batch.batchId,
          'remainingQuantity': {
            'milliUnits': batch.milliUnits,
            'unit': batch.unit,
          },
          'receivedAt': Timestamp.fromDate(
            DateTime.now().subtract(const Duration(days: 1)),
          ),
          'expiryDate': Timestamp.fromDate(batch.expiryDay),
        },
    ]);
  }

  Future<void> close() async {
    await events.close();
    await ingredients.close();
    await stock.close();
    for (final stream in receipts.values) {
      await stream.close();
    }
    for (final stream in entries.values) {
      await stream.close();
    }
    for (final stream in eventDetails.values) {
      await stream.close();
    }
    for (final stream in summaries.values) {
      await stream.close();
    }
  }
}

final _eventStart = DateTime.utc(2026, 12, 17);

Map<String, dynamic> _receipt({
  String eventId = 'latest',
  String status = 'active',
  String time = '2026-12-17T03:00:00Z',
}) => {
  'eventId': eventId,
  'status': status,
  'soldAt': Timestamp.fromDate(DateTime.parse(time)),
  'items': [
    {'quantity': 3, 'unitSellingPriceCents': 1200, 'lineCostCents': 1500},
  ],
};

Map<String, dynamic> _batch(
  String id,
  String expiry, {
  int remaining = 1500,
  String ingredient = 'flour',
  String received = '2026-12-15T10:00:00',
}) => {
  'id': id,
  'ingredientId': ingredient,
  'remainingQuantity': {'milliUnits': remaining, 'unit': 'g'},
  'expiryDate': expiry,
  'receivedAt': received,
};

void main() {
  final today = DateTime.utc(2026, 12, 17, 4);

  test(
    'Latest event uses startDate and a stable ID tie-break, not document order',
    () {
      final selected = HomeEvent.latest([
        {
          'id': 'old',
          'name': 'Old',
          'startDate': Timestamp.fromDate(DateTime.utc(2026, 12, 1)),
        },
        {'id': 'z', 'name': 'Latest Z', 'startDate': Timestamp.fromDate(today)},
        {'id': 'a', 'name': 'Latest A', 'startDate': Timestamp.fromDate(today)},
      ]);
      expect(selected?.id, 'a');
      expect(HomeEvent.latest([]), isNull);
    },
  );

  test('Today totals exclude other events, voided sales and yesterday, include finance entries', () {
    final result = HomeFinance.calculate(
      eventId: 'latest',
      now: today,
      receipts: [
        _receipt(),
        _receipt(status: 'voided'),
        _receipt(eventId: 'other'),
        _receipt(time: '2026-12-16T15:59:59Z'),
      ],
      entries: [
        {
          'occurredAt': '2026-12-17T10:00:00',
          'type': 'additionalIncome',
          'amountCents': 500,
        },
        {
          'occurredAt': '2026-12-17T11:00:00',
          'type': 'operatingExpense',
          'amountCents': 200,
        },
        {
          'occurredAt': '2026-12-16T10:00:00',
          'type': 'operatingExpense',
          'amountCents': 99999,
        },
      ],
    );
    expect(result.salesCents, 3600);
    expect(result.profitCents, 2400); // 3600 - 1500 + 500 - 200.
  });

  test(
    'Malaysia midnight is used even when the receipt UTC date is yesterday',
    () {
      final result = HomeFinance.calculate(
        eventId: 'latest',
        now: today,
        receipts: [_receipt(time: '2026-12-16T16:00:00Z')],
        entries: [],
      );
      expect(result.salesCents, 3600);
      expect(
        readHomeDate('2026-12-17T00:00:00'),
        DateTime.utc(2026, 12, 16, 16),
      );
    },
  );

  test('Missing cost is reported instead of presenting a false profit', () {
    final receipt = _receipt();
    (receipt['items'] as List).first.remove('lineCostCents');
    expect(
      () => HomeFinance.calculate(
        eventId: 'latest',
        now: today,
        receipts: [receipt],
        entries: [],
      ),
      throwsA(isA<TypeError>()),
    );
  });

  test('Inventory includes expiry day, next three days and expired remaining stock', () {
    final result = ExpiringStock.fromRecords(
      now: today,
      ingredients: [
        {'id': 'flour', 'name': 'Flour', 'isActive': true},
      ],
      batches: [
        _batch('today', '2026-12-17T00:00:00'),
        _batch('expired', '2026-12-16T23:59:00'),
        _batch('boundary', '2026-12-20T23:59:00'),
        _batch('later', '2026-12-21T00:00:00'),
        _batch('empty', '2026-12-17T00:00:00', remaining: 0),
        _batch(
          'future-stock',
          '2026-12-20T23:59:00',
          received: '2026-12-18T00:00:00',
        ),
        _batch('unknown', '2026-12-18T00:00:00', ingredient: 'missing'),
      ],
    );
    expect(result.map((b) => b.batchId), [
      'expired',
      'today',
      'unknown',
      'boundary',
    ]);
    expect(result.first.ingredientName, 'Flour');
    expect(result.first.quantityLabel, '1.5 g');
    expect(result[2].ingredientName, contains('missing'));
    expect(result[1].expiryDay.isBefore(malaysiaDay(today)), isFalse);
  });

  test('Money is formatted from cents with grouping and negative profit', () {
    expect(homeMoney(142000), 'RM 1,420.00');
    expect(homeMoney(-125), '-RM 1.25');
  });

  Future<_HomeSource> openHome(
    WidgetTester tester, {
    void Function(RouteSettings)? navigate,
    bool loadFinance = true,
    bool realFinanceRoute = false,
  }) async {
    final source = _HomeSource();
    addTearDown(source.close);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('home-capture'),
        child: Provider<HomeService>.value(
          value: source,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(scaffoldBackgroundColor: hollyBackground),
            home: const HomePage(),
            onGenerateRoute: (settings) {
              navigate?.call(settings);
              if (realFinanceRoute) {
                return const app.HollyBizApp().onGenerateRoute(settings);
              }
              return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) =>
                    const Scaffold(body: Text('Finance destination')),
              );
            },
          ),
        ),
      ),
    );
    source.events.add(
      HomeEvent(
        id: 'latest',
        name: 'Kuching Weekend Market',
        startDate: _eventStart,
      ),
    );
    source.showStock([]);
    await tester.pump();
    if (loadFinance) source.showSale('latest', 142000, 59100);
    await tester.pumpAndSettle();
    return source;
  }

  testWidgets(
    'Home shows live figures, expands expiry batches and passes displayed event ID',
    (tester) async {
      RouteSettings? destination;
      final source = await openHome(
        tester,
        navigate: (settings) => destination = settings,
      );
      expect(find.text('RM 1,420.00'), findsOneWidget);
      expect(find.text('RM 591.00'), findsOneWidget);
      expect(find.textContaining('Record sale'), findsNothing);
      source.showStock([
        ExpiringStock(
          batchId: 'B001',
          ingredientName: 'Flour',
          expiryDay: malaysiaDay(DateTime.now()).add(const Duration(days: 1)),
          milliUnits: 1500,
          unit: 'g',
        ),
      ]);
      await tester.pump();
      expect(find.text('Flour'), findsNothing);
      await tester.tap(find.text('Inventory'));
      await tester.pumpAndSettle();
      expect(find.text('Flour'), findsOneWidget);
      expect(find.text('B001 · 1.5 g'), findsOneWidget);
      source.showSale('latest', 240000, -100);
      await tester.pumpAndSettle();
      expect(find.text('RM 2,400.00'), findsOneWidget);
      expect(find.text('-RM 1.00'), findsOneWidget);
      await tester.tap(find.text('View this event'));
      await tester.pumpAndSettle();
      expect(destination?.name, '/home-event-finances');
      expect(destination?.arguments, 'latest');
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Changing latest event cancels old finance and never shows its totals for the new event',
    (tester) async {
      final source = await openHome(tester);
      source.events.add(
        HomeEvent(id: 'new', name: 'New market', startDate: today),
      );
      await tester.pumpAndSettle();
      expect(find.text('New market'), findsOneWidget);
      expect(find.text('RM 1,420.00'), findsNothing);
      expect(source.receipts['latest']!.hasListener, isFalse);
      source.showSale('new', 1250, 0);
      await tester.pumpAndSettle();
      expect(find.text('RM 12.50'), findsOneWidget);
      source.events.add(null);
      await tester.pumpAndSettle();
      expect(find.text('No events yet'), findsOneWidget);
      expect(source.receipts['new']!.hasListener, isFalse);
      await tester.tap(find.text('View this event'));
      await tester.pumpAndSettle();
      expect(find.text('Finance destination'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Read errors are visible, never represented by zero sales or empty stock',
    (tester) async {
      final source = await openHome(tester);
      source.receipts['latest']!.addError(Exception('permission-denied'));
      source.stock.addError(Exception('permission-denied'));
      await tester.pumpAndSettle();
      expect(find.text('Unable to load today’s figures.'), findsOneWidget);
      expect(find.text('RM 1,420.00'), findsNothing);
      expect(find.text('Unavailable'), findsOneWidget);
      await tester.tap(find.text('Inventory'));
      await tester.pumpAndSettle();
      expect(find.text('Unable to load stock.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Small screen and 200% text remain scrollable without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final source = await openHome(tester);
    source.showStock([
      ExpiringStock(
        batchId: 'B001',
        ingredientName: 'Long ingredient name',
        expiryDay: malaysiaDay(today),
        milliUnits: 1500,
        unit: 'g',
      ),
    ]);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Inventory'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inventory'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Event finances'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('The same cached records produce zero after Malaysia midnight', () {
    final receipts = [_receipt(time: '2026-12-17T15:59:59Z')];
    final before = HomeFinance.calculate(
      eventId: 'latest',
      now: DateTime.parse('2026-12-17T15:59:59Z'),
      receipts: receipts,
      entries: [],
    );
    final after = HomeFinance.calculate(
      eventId: 'latest',
      now: DateTime.parse('2026-12-17T16:00:00Z'),
      receipts: receipts,
      entries: [],
    );
    expect(before.salesCents, 3600);
    expect(after.salesCents, 0);
    expect(after.profitCents, 0);
  });

  testWidgets(
    'Figures wait for both sources; receipts and entries then update independently',
    (tester) async {
      final source = await openHome(tester, loadFinance: false);
      source.receipts['latest']!.add([
        _receipt(time: DateTime.now().toUtc().toIso8601String()),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('RM 36.00'), findsNothing);
      source.entries['latest']!.add([]);
      await tester.pumpAndSettle();
      expect(find.text('RM 36.00'), findsOneWidget);
      expect(find.text('RM 21.00'), findsOneWidget);
      source.entries['latest']!.add([
        {
          'occurredAt': Timestamp.now(),
          'type': 'operatingExpense',
          'amountCents': 100,
        },
      ]);
      await tester.pumpAndSettle();
      expect(find.text('RM 20.00'), findsOneWidget);
      source.receipts['latest']!.add([]);
      await tester.pumpAndSettle();
      expect(find.text('RM 0.00'), findsOneWidget);
      expect(find.text('-RM 1.00'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Inventory names and batches refresh independently without reopening Home',
    (tester) async {
      final source = await openHome(tester);
      source.showStock([
        ExpiringStock(
          batchId: 'B001',
          ingredientName: 'Flour',
          expiryDay: malaysiaDay(DateTime.now()),
          milliUnits: 1500,
          unit: 'g',
        ),
      ]);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inventory'));
      await tester.pumpAndSettle();
      expect(find.text('Flour'), findsOneWidget);
      source.ingredients.add([
        {'id': 'B001', 'name': 'Bread flour', 'isActive': true},
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Bread flour'), findsOneWidget);
      expect(find.text('Flour'), findsNothing);
      source.stock.add([]);
      await tester.pumpAndSettle();
      expect(find.text('No expiring stock'), findsOneWidget);
      expect(find.text('Bread flour'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'An event read error disables finance until the selected event reloads',
    (tester) async {
      RouteSettings? destination;
      final source = await openHome(
        tester,
        navigate: (settings) => destination = settings,
      );
      source.events.addError(Exception('permission-denied'));
      await tester.pumpAndSettle();
      expect(find.text('Unable to load the latest event'), findsOneWidget);
      await tester.tap(find.text('View this event'));
      await tester.pumpAndSettle();
      expect(destination, isNull);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View this event'));
      await tester.pumpAndSettle();
      expect(destination, isNull);
      source.events.add(
        HomeEvent(id: 'reloaded', name: 'Reloaded event', startDate: today),
      );
      await tester.pumpAndSettle();
      source.showSale('reloaded', 1000, 200);
      await tester.pumpAndSettle();
      await tester.tap(find.text('View this event'));
      await tester.pumpAndSettle();
      expect(destination?.arguments, 'reloaded');
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Malformed financial data shows an error rather than a made-up profit',
    (tester) async {
      final source = await openHome(tester);
      final receipt = _receipt(time: DateTime.now().toUtc().toIso8601String());
      (receipt['items'] as List).first.remove('lineCostCents');
      source.receipts['latest']!.add([receipt]);
      await tester.pumpAndSettle();
      expect(find.text('Unable to load today’s figures.'), findsOneWidget);
      expect(find.text('RM 591.00'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  test(
    'Whole event profit uses the saved summary once, including all costs',
    () {
      final summary = HomeEventFinance.fromMap({
        'salesRevenueCents': 92000,
        'additionalIncomeCents': 1000,
        'operatingExpenseCents': 20000,
        'cogsCents': 40000,
        'receiptCount': 20,
      });
      expect(summary.totalIncomeCents, 93000);
      expect(summary.totalExpensesCents, 60000);
      expect(summary.profitCents, 33000);
    },
  );

  Future<_HomeSource> openEventFinance(WidgetTester tester) async {
    final source = await openHome(tester, realFinanceRoute: true);
    await tester.tap(find.text('View this event'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(HomeEventFinancesPage), findsOneWidget);
    expect(source.eventDetails.keys, ['latest']);
    source.eventDetails['latest']!.add(
      HomeEvent(id: 'latest', name: 'Kuching Weekend Market', startDate: today),
    );
    await tester.pump();
    await tester.pump();
    return source;
  }

  const eventSummary = HomeEventFinance(
    salesRevenueCents: 92000,
    additionalIncomeCents: 1000,
    operatingExpenseCents: 20000,
    cogsCents: 40000,
    receiptCount: 20,
  );

  testWidgets(
    'Actual Home route opens selected event finance, streams updates and returns Home',
    (tester) async {
      final source = await openEventFinance(tester);
      source.summaries['latest']!.add(eventSummary);
      await tester.pumpAndSettle();
      expect(find.text('RM 330.00'), findsOneWidget);
      expect(find.text('RM 930.00'), findsOneWidget);
      expect(find.text('RM 600.00'), findsOneWidget);
      expect(find.text('Receipts: 20'), findsOneWidget);
      source.summaries['latest']!.add(
        const HomeEventFinance(
          salesRevenueCents: 100000,
          additionalIncomeCents: 1000,
          operatingExpenseCents: 20000,
          cogsCents: 40000,
          receiptCount: 21,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('RM 410.00'), findsOneWidget);
      expect(find.text('Receipts: 21'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(source.eventDetails['latest']!.hasListener, isFalse);
      expect(source.summaries['latest']!.hasListener, isFalse);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'A deleted finance event never switches to another latest event',
    (tester) async {
      final source = await openEventFinance(tester);
      source.summaries['latest']!.add(eventSummary);
      await tester.pumpAndSettle();
      source.events.add(
        HomeEvent(id: 'other', name: 'Other market', startDate: today),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kuching Weekend Market'), findsOneWidget);
      expect(source.summaries.keys, ['latest']);
      source.eventDetails['latest']!.add(null);
      await tester.pumpAndSettle();
      expect(find.text('This event no longer exists.'), findsOneWidget);
      expect(find.text('RM 330.00'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Missing summary and permission errors are visible; summary retry recovers',
    (tester) async {
      final source = await openEventFinance(tester);
      source.summaries['latest']!.add(null);
      await tester.pumpAndSettle();
      expect(
        find.text('No financial summary has been saved for this event yet.'),
        findsOneWidget,
      );
      expect(find.text('RM 0.00'), findsNothing);
      source.summaries['latest']!.addError(Exception('permission-denied'));
      await tester.pumpAndSettle();
      expect(find.text('Unable to load financial summary.'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      source.summaries['latest']!.add(eventSummary);
      await tester.pumpAndSettle();
      expect(find.text('RM 330.00'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('An event with the saved default summary displays zero totals', (
    tester,
  ) async {
    final source = await openEventFinance(tester);
    source.summaries['latest']!.add(
      const HomeEventFinance(
        salesRevenueCents: 0,
        additionalIncomeCents: 0,
        operatingExpenseCents: 0,
        cogsCents: 0,
        receiptCount: 0,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('RM 0.00'), findsNWidgets(7));
    expect(find.text('Receipts: 0'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Capture Home at the Figma mobile size', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetPadding();
    });
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    final source = await openHome(tester);
    final day = malaysiaDay(DateTime.now());
    source.showStock([
      ExpiringStock(
        batchId: 'B001',
        ingredientName: 'Fresh milk',
        expiryDay: day.add(const Duration(days: 1)),
        milliUnits: 1250000,
        unit: 'ml',
      ),
      ExpiringStock(
        batchId: 'B002',
        ingredientName: 'Burger buns',
        expiryDay: day.add(const Duration(days: 2)),
        milliUnits: 24000,
        unit: 'pcs',
      ),
    ]);
    await tester.pumpAndSettle();
    Future<void> capture(String name) async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('home-capture')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('build/home-reference/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await capture('home-collapsed');
    await tester.tap(find.text('Inventory'));
    await tester.pumpAndSettle();
    await capture('home-expanded');
    await tester.pumpWidget(const SizedBox());
  }, skip: !const bool.fromEnvironment('CAPTURE_HOME'));
}
