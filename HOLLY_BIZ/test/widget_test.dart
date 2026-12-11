import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:holly_biz/main.dart';
import 'package:holly_biz/providers/app_store.dart';

void main() {
  testWidgets('HollyBizApp renders Inventory screen smoke test', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>(
        create: (_) => AppStore(),
        child: const HollyBizApp(),
      ),
    );

    expect(find.text('Inventory'), findsOneWidget);
    expect(find.text('Brioche bun'), findsOneWidget);
  });
}
