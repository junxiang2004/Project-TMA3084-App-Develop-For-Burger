import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'shared/common_ui.dart';
import 'screens/inventory/inventory_page.dart';
import 'screens/product/product_costing_page.dart';
import 'screens/finance/finance_pages.dart';
import 'screens/finance/financial_dashboard_pages.dart';
import 'screens/finance/report_pages.dart' show FinancialRecordsPage;
import 'models/business_event.dart';
import 'services/business_event_service.dart';
import 'providers/app_store.dart' as inventory;
import 'services/app_store.dart' as sales;
import 'screens/SALES/sales_pages.dart';
import 'screens/EVENT/event_pages.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<inventory.AppStore>(
          create: (_) => inventory.AppStore(),
        ),
        ChangeNotifierProvider<sales.AppStore>(create: (_) => sales.AppStore()),
      ],
      child: const MyApp(),
    ),
  );
}

const _moreDestinations = [
  ('Events', '/events', Icons.event_note_outlined),
  ('Product costing', '/product-costing', Icons.inventory_2_outlined),
  ('Event finances', '/event-finances', Icons.event_outlined),
  (
    'Financial records',
    '/financial-records',
    Icons.account_balance_wallet_outlined,
  ),
  ('Performance', '/performance', Icons.bar_chart_outlined),
  ('Compare events', '/compare-events', Icons.compare_arrows),
  ('AI insights', '/ai-insights', Icons.auto_awesome_outlined),
  ('Settings', '/settings', Icons.settings_outlined),
];

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'HOLLYBIZ',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: hollyBackground,
      colorScheme: ColorScheme.fromSeed(seedColor: hollyPrimary),
    ),
    home: const _NavigationPage(title: 'Home', navigationIndex: 0),
    // Replace each empty destination with its owner's screen when integrating.
    routes: {
      '/home': (_) => const _NavigationPage(title: 'Home', navigationIndex: 0),
      '/sales': (_) => const Scaffold(
        body: SalesPage(),
        bottomNavigationBar: MainNavigationBar(selectedIndex: 1),
      ),
      '/events': (_) => const Scaffold(
        body: EventPage(),
        bottomNavigationBar: MainNavigationBar(selectedIndex: 3),
      ),
      '/inventory': (_) => const InventoryPage(),
      '/product-costing': (_) => const ProductCostingPage(),
      '/more': (_) => const _NavigationPage(
        title: 'More',
        navigationIndex: 3,
        child: _MoreMenu(),
      ),
      '/event-finances': (_) => const _NavigationPage(
        title: 'Event finances',
        navigationIndex: 3,
        showBackButton: true,
        child: EventFinancesPage(),
      ),
      '/performance': (_) => const _NavigationPage(
        title: 'Performance',
        navigationIndex: 3,
        showBackButton: true,
        child: FinancialDashboardPages(),
      ),
      '/financial-records': (_) => const _NavigationPage(
        title: 'Financial records',
        navigationIndex: 3,
        showBackButton: true,
        child: _FinanceEventPicker(compare: false),
      ),
      '/compare-events': (_) => const _NavigationPage(
        title: 'Compare events',
        navigationIndex: 3,
        showBackButton: true,
        child: _FinanceEventPicker(compare: true),
      ),
      for (final destination in _moreDestinations)
        if (destination.$2 != '/product-costing' &&
            destination.$2 != '/events' &&
            destination.$2 != '/event-finances' &&
            destination.$2 != '/financial-records' &&
            destination.$2 != '/compare-events' &&
            destination.$2 != '/performance')
          destination.$2: (_) => Scaffold(
            appBar: SecondaryAppBar(title: destination.$1),
            bottomNavigationBar: const MainNavigationBar(selectedIndex: 3),
            body: const SizedBox.expand(),
          ),
    },
  );
}

class _FinanceEventPicker extends StatefulWidget {
  const _FinanceEventPicker({required this.compare});

  final bool compare;

  @override
  State<_FinanceEventPicker> createState() => _FinanceEventPickerState();
}

class _FinanceEventPickerState extends State<_FinanceEventPicker> {
  late final _events = BusinessEventService().getEvents();
  String? _eventId;
  String? _compareEventId;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<BusinessEvent>>(
    stream: _events,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(child: Text('Unable to load events: ${snapshot.error}'));
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final events = snapshot.data!;
      if (events.isEmpty) {
        return const Center(
          child: Text('No events available. Create an event first.'),
        );
      }
      if (widget.compare && events.length < 2) {
        return const Center(
          child: Text('At least two events are needed to compare.'),
        );
      }
      final event = events.firstWhere(
        (item) => item.id == _eventId,
        orElse: () => events.first,
      );
      final otherEvents = events.where((item) => item.id != event.id).toList();
      final compareEvent = otherEvents.isEmpty
          ? null
          : otherEvents.firstWhere(
              (item) => item.id == _compareEventId,
              orElse: () => otherEvents.first,
            );

      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Select event'),
          DropdownButton<String>(
            isExpanded: true,
            value: event.id,
            items: [
              for (final item in events)
                DropdownMenuItem(value: item.id, child: Text(item.name)),
            ],
            onChanged: (value) => setState(() => _eventId = value),
          ),
          if (widget.compare) ...[
            const SizedBox(height: 16),
            const Text('Compare with'),
            DropdownButton<String>(
              isExpanded: true,
              value: compareEvent!.id,
              items: [
                for (final item in otherEvents)
                  DropdownMenuItem(value: item.id, child: Text(item.name)),
              ],
              onChanged: (value) => setState(() => _compareEventId = value),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => widget.compare
                    ? FinancialRecordsPage(
                        eventId: event.id,
                        compareEventId: compareEvent!.id,
                      )
                    : EventEntriesPage(eventId: event.id),
              ),
            ),
            child: Text(widget.compare ? 'Compare events' : 'View entries'),
          ),
        ],
      );
    },
  );
}

class _NavigationPage extends StatelessWidget {
  const _NavigationPage({
    required this.title,
    required this.navigationIndex,
    this.showBackButton = false,
    this.child = const SizedBox.expand(),
  });

  final String title;
  final int navigationIndex;
  final bool showBackButton;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: SecondaryAppBar(title: title, showBackButton: showBackButton),
    bottomNavigationBar: MainNavigationBar(selectedIndex: navigationIndex),
    body: child,
  );
}

class _MoreMenu extends StatelessWidget {
  const _MoreMenu();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    children: [
      for (final destination in _moreDestinations)
        ListTile(
          leading: Icon(destination.$3, color: hollyPrimary),
          title: Text(destination.$1),
          trailing: const Icon(Icons.chevron_right),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          onTap: () => Navigator.pushNamed(context, destination.$2),
        ),
    ],
  );
}
