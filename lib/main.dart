import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/app_router.dart';
import 'firebase_options.dart';
import 'providers/app_store.dart';
import 'screens/inventory/inventory_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(
    ChangeNotifierProvider<AppStore>(
      create: (_) => AppStore(),
      child: const HollyBizApp(),
    ),
  );
}

class HollyBizApp extends StatelessWidget {
  const HollyBizApp({super.key});

  Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    return AppRouter.onGenerateRoute(settings);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'HOLLYBIZ',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFFFFFFF),
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF23533A),
          onPrimary: Color(0xFFFFFFFF),
          surface: Color(0xFFFFFFFF),
          onSurface: Color(0xFF111827),
        ),
      ),
      routes: AppRouter.routes,
      onGenerateRoute: onGenerateRoute,
      home: const InventoryPage(),
    );
  }
}