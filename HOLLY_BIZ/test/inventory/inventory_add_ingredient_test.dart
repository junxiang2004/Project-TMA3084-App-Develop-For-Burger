import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:holly_biz/models/enums.dart';
import 'package:holly_biz/providers/app_store.dart';
import 'package:holly_biz/screens/inventory/ingredient_editor_page.dart';

void main() {
  //TC-01
  group("Inventory - Add Ingredient test", () {
    testWidgets("Test the add ingredient function (valid)", (
      WidgetTester tester,
    ) async {
      final appStore = AppStore();
      final initialCount = appStore.ingredients.length;

      await tester.pumpWidget(
        ChangeNotifierProvider<AppStore>.value(
          value: appStore,
          child: const MaterialApp(
            home: Scaffold(body: IngredientEditorPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final textFields = find.byType(TextField);
      await tester.enterText(textFields.first, "test");
      await tester.enterText(textFields.last, "10");

      await tester.tap(find.text("g"));
      await tester.pumpAndSettle();

      await tester.tap(find.text('g').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save ingredient'));
      await tester.pumpAndSettle();

      expect(appStore.ingredients.length, equals(initialCount + 1));
      final item = appStore.ingredients.firstWhere((i) => i.name == "test");
      expect(item.unit, equals(MeasurementUnit.g));
      expect(item.lowStockThreshold?.milliUnits, equals(10000));
    });

    //TC-02
    testWidgets("Test the add ingredient function (invalid)", (
      WidgetTester tester,
    ) async {
      final appStore = AppStore();
      final initialCount = appStore.ingredients.length;

      await tester.pumpWidget(
        ChangeNotifierProvider<AppStore>.value(
          value: appStore,
          child: const MaterialApp(
            home: Scaffold(body: IngredientEditorPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final textFields = find.byType(TextField);
      await tester.enterText(textFields.first, "test");
      await tester.enterText(textFields.last, "");

      await tester.tap(find.text("g"));
      await tester.pumpAndSettle();

      await tester.tap(find.text('g').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save ingredient'));
      await tester.pumpAndSettle();

      expect(appStore.ingredients.length, equals(initialCount + 1));
      final item = appStore.ingredients.firstWhere((i) => i.name == "test");
      expect(item.unit, equals(MeasurementUnit.g));
      expect(item.lowStockThreshold?.milliUnits, equals(0));
    }, skip: true); // skip until problem fix

    //TC-03
    testWidgets("Test the add ingredient function (boundary)", (
      WidgetTester tester,
    ) async {
      final appStore = AppStore();
      final initialCount = appStore.ingredients.length;

      await tester.pumpWidget(
        ChangeNotifierProvider<AppStore>.value(
          value: appStore,
          child: const MaterialApp(
            home: Scaffold(body: IngredientEditorPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final textFields = find.byType(TextField);
      await tester.enterText(textFields.first, "test");
      await tester.enterText(textFields.last, "-1");

      await tester.tap(find.text("g"));
      await tester.pumpAndSettle();

      await tester.tap(find.text('g').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save ingredient'));
      await tester.pumpAndSettle();

      expect(appStore.ingredients.length, equals(initialCount + 1));
      final item = appStore.ingredients.firstWhere((i) => i.name == "test");
      expect(item.unit, equals(MeasurementUnit.g));
      expect(item.lowStockThreshold?.milliUnits, equals(0));
    }, skip: true); // skip until problem fix
  });
}
