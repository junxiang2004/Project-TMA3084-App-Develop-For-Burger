import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holly_biz/main.dart';
import 'package:holly_biz/providers/app_store.dart';
import 'package:provider/provider.dart';

Widget buildTestApp([Widget? child]) => ChangeNotifierProvider<AppStore>(
  create: (_) => AppStore(),
  child: child ?? const MyApp(),
);

Future<void> selectTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

BuildContext pageContext(WidgetTester tester) =>
    tester.element(find.byType(Scaffold));

void main() {
  testWidgets('Tabs select empty module destinations without stacking routes', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();
    for (final destination in [
      ('Home', '/', 0, true),
      ('Sales', '/sales', 1, true),
      ('Stock', '/inventory', 2, false),
      ('Home', '/home', 0, true),
    ]) {
      await selectTab(tester, destination.$1);
      expect(ModalRoute.of(pageContext(tester))!.settings.name, destination.$2);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        destination.$3,
      );
      if (destination.$4) {
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold)).body,
          isA<SizedBox>(),
        );
      } else {
        expect(find.text('Inventory'), findsOneWidget);
      }
      expect(find.byTooltip('Back'), findsNothing);
      expect(Navigator.of(pageContext(tester)).canPop(), isFalse);
    }
    await selectTab(tester, 'Home');
    expect(Navigator.of(pageContext(tester)).canPop(), isFalse);
  });

  testWidgets('Every More destination opens and Back returns to its menu', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();
    await selectTab(tester, 'More');
    for (final destination in [
      ('Product costing', '/product-costing', false),
      ('Event finances', '/event-finances', true),
      ('Financial records', '/financial-records', true),
      ('Performance', '/performance', true),
      ('Compare events', '/compare-events', true),
      ('AI insights', '/ai-insights', true),
      ('Settings', '/settings', true),
    ]) {
      await tester.scrollUntilVisible(find.text(destination.$1), 120);
      await tester.tap(find.text(destination.$1));
      await tester.pumpAndSettle();
      expect(ModalRoute.of(pageContext(tester))!.settings.name, destination.$2);
      if (destination.$3) {
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold)).body,
          isA<SizedBox>(),
        );
      } else {
        expect(find.text('Product costing'), findsOneWidget);
      }
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        3,
      );
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(ModalRoute.of(pageContext(tester))!.settings.name, '/more');
    }
  });

  testWidgets('Subpage navigation can return to More or reset to Home', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();
    await selectTab(tester, 'More');
    await tester.tap(find.text('Product costing'));
    await tester.pumpAndSettle();
    await selectTab(tester, 'More');
    expect(ModalRoute.of(pageContext(tester))!.settings.name, '/more');
    expect(Navigator.of(pageContext(tester)).canPop(), isFalse);
    await tester.tap(find.text('Product costing'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Home'));
    await tester.pumpAndSettle();
    expect(ModalRoute.of(pageContext(tester))!.settings.name, '/home');
    expect(Navigator.of(pageContext(tester)).canPop(), isFalse);
  });

  testWidgets('Menu remains reachable on a narrow screen with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      buildTestApp(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2),
          ),
          child: const MyApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await selectTab(tester, 'More');
    await tester.scrollUntilVisible(find.text('Settings'), 150);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(ModalRoute.of(pageContext(tester))!.settings.name, '/settings');
    expect(tester.takeException(), isNull);
  });
}
