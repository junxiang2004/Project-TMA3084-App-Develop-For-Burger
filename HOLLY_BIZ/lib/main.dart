import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'screens/main/account_pages.dart';
import 'screens/main/home_page.dart';
import 'screens/finance/home_event_finances_page.dart';
import 'screens/ai/ai_page.dart';
import 'services/ai_service.dart';
import 'services/home_service.dart';
import 'providers/auth_store.dart';
import 'shared/common_ui.dart';
import 'models/home_overview.dart';
import 'screens/inventory/inventory_page.dart';
import 'screens/product/product_costing_page.dart';
import 'screens/finance/finance_pages.dart';
import 'screens/finance/financial_dashboard_pages.dart';
import 'screens/finance/report_pages.dart' show FinancialRecordsPage;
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
        ChangeNotifierProvider(create: (_) => AuthStore()..initialize()),
        Provider(create: (_) => const AiService()),
        Provider(create: (_) => HomeService()),
      ],
      child: const MyApp(),
    ),
  );
}

class HollyBizApp extends StatelessWidget {
  const HollyBizApp({super.key});

  Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final page = switch (settings.name) {
      '/sign-in' => const SignInPage(),
      '/home' => const HomePage(),
      '/more' => const MorePage(),
      '/settings' => const SettingsPage(),
      '/home-event-finances' => HomeEventFinancesPage(
        eventId: settings.arguments is String
            ? settings.arguments as String
            : null,
      ),
      '/ai-insights' => AiInsightsPage(
        eventIds: settings.arguments is List<String>
            ? settings.arguments as List<String>
            : const [],
      ),
      '/sales' => const Scaffold(
        body: SalesPage(),
        bottomNavigationBar: MainNavigationBar(selectedIndex: 1),
      ),
      '/events' => const Scaffold(
        body: EventPage(),
        bottomNavigationBar: MainNavigationBar(selectedIndex: 3),
      ),
      '/inventory' => const InventoryPage(),
      '/product-costing' => const ProductCostingPage(),
      '/event-finances' => const _NavigationPage(
        title: 'Event finances',
        navigationIndex: 3,
        showBackButton: true,
        child: EventFinancesPage(),
      ),
      '/performance' => const _NavigationPage(
        title: 'Performance',
        navigationIndex: 3,
        showBackButton: true,
        child: FinancialDashboardPages(),
      ),
      '/financial-records' => const _NavigationPage(
        title: 'Financial records',
        navigationIndex: 3,
        showBackButton: true,
        child: _FinanceEventPicker(compare: false),
      ),
      '/compare-events' => const _NavigationPage(
        title: 'Compare events',
        navigationIndex: 3,
        showBackButton: true,
        child: _FinanceEventPicker(compare: true),
      ),
      _ => const _NavigationPage(
        title: 'Page not found',
        navigationIndex: 3,
        showBackButton: true,
        child: Center(child: Text('Page not found.')),
      ),
    };
    return MaterialPageRoute(settings: settings, builder: (_) => page);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AuthStore>();
    return MaterialApp(
      key: ValueKey(store.isSignedIn),
      title: 'HOLLYBIZ',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: hollyBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: hollyPrimary,
          primary: hollyPrimary,
        ),
      ),
      home: store.isLoading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : store.isSignedIn
          ? const HomePage()
          : const SignInPage(),
      onGenerateRoute: (settings) => store.isSignedIn
          ? onGenerateRoute(settings)
          : MaterialPageRoute(builder: (_) => const SignInPage()),
    );
  }
}

// Keep Ling's existing MyApp calls compatible with the authenticated app.
class MyApp extends HollyBizApp {
  const MyApp({super.key});
}

class _FinanceEventPicker extends StatefulWidget {
  const _FinanceEventPicker({required this.compare});

  final bool compare;

  @override
  State<_FinanceEventPicker> createState() => _FinanceEventPickerState();
}

class _FinanceEventPickerState extends State<_FinanceEventPicker> {
  late final _events = context.read<HomeService>().watchEvents();
  String? _eventId;
  String? _compareEventId;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<HomeEvent>>(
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
