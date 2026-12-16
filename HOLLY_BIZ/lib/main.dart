import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/app_store.dart';
import 'screens/inventory/inventory_page.dart';
import 'screens/product/product_costing_page.dart';
import 'shared/common_ui.dart';
import 'screens/finance/finance_pages.dart';
import 'screens/finance/financial_dashboard_pages.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

const _moreDestinations = [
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
  Widget build(BuildContext context) => ChangeNotifierProvider<AppStore>(
    create: (_) => AppStore(),
    child: MaterialApp(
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
        '/home': (_) =>
            const _NavigationPage(title: 'Home', navigationIndex: 0),
        '/sales': (_) =>
            const _NavigationPage(title: 'Sales', navigationIndex: 1),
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
        for (final destination in _moreDestinations)
          if (destination.$2 != '/product-costing' &&
              destination.$2 != '/event-finances' &&
              destination.$2 != '/performance')
            destination.$2: (_) => Scaffold(
              appBar: SecondaryAppBar(title: destination.$1),
              bottomNavigationBar: const MainNavigationBar(selectedIndex: 3),
              body: const SizedBox.expand(),
            ),
      },
    ),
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
