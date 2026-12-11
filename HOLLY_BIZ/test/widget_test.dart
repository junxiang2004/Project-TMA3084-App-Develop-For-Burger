import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:HOLLY_BIZ/main.dart';
import 'package:HOLLY_BIZ/providers/app_store.dart';

void main() {
  testWidgets('HollyBizApp renders ProductCostingPage smoke test',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>(
        create: (_) => AppStore(),
        child: const HollyBizApp(),
      ),
    );

    expect(find.text('Product costing'), findsOneWidget);
    expect(find.text('Holly Classic'), findsOneWidget);
    expect(find.text('Inventory'), findsOneWidget);
    expect(find.text('Brioche bun'), findsOneWidget);
  });
}
