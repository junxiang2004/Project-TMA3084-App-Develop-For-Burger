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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthStore()..initialize()),
        Provider(create: (_) => const AiService()),
        Provider(create: (_) => HomeService()),
      ],
      child: const HollyBizApp(),
    ),
  );
}

class HollyBizApp extends StatelessWidget {
  const HollyBizApp({super.key});

  Route<dynamic> onGenerateRoute(RouteSettings settings) {
    const blankPages = {
      '/sales': 'Sales',
      '/inventory': 'Inventory',
      '/product-costing': 'Product costing',
      '/financial-records': 'Financial records',
      '/performance': 'Performance',
      '/compare-events': 'Compare events',
    };
    final page = switch (settings.name) {
      '/sign-in' => const SignInPage(),
      '/home' => const HomePage(),
      '/more' => const MorePage(),
      '/settings' => const SettingsPage(),
      '/event-finances' => HomeEventFinancesPage(
        eventId: settings.arguments is String
            ? settings.arguments as String
            : null,
      ),
      '/ai-insights' => AiInsightsPage(
        eventIds: settings.arguments is List<String>
            ? settings.arguments as List<String>
            : const [],
      ),
      _ => _BlankPage(
        title: blankPages[settings.name] ?? '',
        navigationIndex: switch (settings.name) {
          '/sales' => 1,
          '/inventory' => 2,
          _ => 3,
        },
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

// One empty destination for teammate modules; their code is not included here.
class _BlankPage extends StatelessWidget {
  const _BlankPage({required this.title, this.navigationIndex = 3});
  final String title;
  final int navigationIndex;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: SecondaryAppBar(title: title, showBackButton: navigationIndex == 3),
    bottomNavigationBar: MainNavigationBar(selectedIndex: navigationIndex),
    body: const SizedBox.expand(),
  );
}
