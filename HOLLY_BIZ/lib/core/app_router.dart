import 'package:flutter/material.dart';

import '../screens/inventory/inventory_page.dart';
import '../screens/product/product_costing_page.dart';
import '../widgets/secondary_app_bar.dart';

void goHome(BuildContext context) {
  Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
}

void goBack(BuildContext context) {
  Navigator.of(context).maybePop();
}

Future<String?> showEventPicker(BuildContext context, bool openOnly) async {
  return 'evt_01';
}

class AppRouter {
  AppRouter._();

  static const String inventory = '/inventory';
  static const String productCosting = '/product-costing';
  static const String eventFinances = '/event-finances';

  static Map<String, WidgetBuilder> get routes => <String, WidgetBuilder>{
        inventory: (_) => const InventoryPage(),
        productCosting: (_) => const ProductCostingPage(),
      };

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    if (settings.name == eventFinances) {
      return MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: const SecondaryAppBar(title: 'Event finances'),
          body: Center(
            child: Text('Event Finances (${settings.arguments})'),
          ),
        ),
      );
    }
    return null;
  }
}