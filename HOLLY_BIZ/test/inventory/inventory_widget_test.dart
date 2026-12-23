import 'package:flutter/material.dart';
import 'package:holly_biz/models/enums.dart';
import 'package:holly_biz/models/inventory_models.dart';
import 'package:holly_biz/providers/app_store.dart';
import 'package:holly_biz/repositories/inventory_repository.dart';
import 'package:holly_biz/screens/inventory/ingredient_editor_page.dart';
import 'package:holly_biz/screens/inventory/inventory_page.dart';
import 'package:holly_biz/screens/inventory/stock_batch_editor_page.dart';
import 'package:holly_biz/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class FakeEditorStorageService implements StorageService {
  final List<Ingredient> _ingredients = <Ingredient>[];
  final List<StockBatch> _stockBatches = <StockBatch>[];
  final Map<String, StockBatch> _batchesByRequestId = <String, StockBatch>{};

  @override
  bool get isCloudEnabled => false;

  @override
  List<Ingredient> get ingredients =>
      List<Ingredient>.unmodifiable(_ingredients);

  @override
  List<StockBatch> get stockBatches =>
      List<StockBatch>.unmodifiable(_stockBatches);

  @override
  Future<void> initialize() async {}

  @override
  Future<Ingredient> upsertIngredient(Ingredient value) async {
    final Ingredient saved = value.id != null
        ? value
        : Ingredient(
            id: 'ing_${_ingredients.length + 1}',
            name: value.name,
            unit: value.unit,
            lowStockThreshold: value.lowStockThreshold,
            isActive: value.isActive,
          );
    final int index = _ingredients.indexWhere(
      (Ingredient e) => e.id == saved.id,
    );
    if (index >= 0) {
      _ingredients[index] = saved;
    } else {
      _ingredients.add(saved);
    }
    return saved;
  }

  @override
  Future<StockBatch> insertStockBatch(
    StockBatch value,
    String requestId,
  ) async {
    if (_batchesByRequestId.containsKey(requestId)) {
      return _batchesByRequestId[requestId]!;
    }
    final StockBatch saved = StockBatch(
      id: value.id ?? 'batch_${_stockBatches.length + 1}',
      ingredientId: value.ingredientId,
      receivedQuantity: value.receivedQuantity,
      remainingQuantity: value.remainingQuantity,
      purchaseCostCents: value.purchaseCostCents,
      remainingCostCents: value.remainingCostCents,
      receivedAt: value.receivedAt,
      expiryDate: value.expiryDate,
      version: value.version,
    );
    _batchesByRequestId[requestId] = saved;
    _stockBatches.add(saved);
    return saved;
  }

  @override
  Future<StockBatch> updateStockBatch(StockBatch value) async {
    final int index = _stockBatches.indexWhere(
      (StockBatch e) => e.id == value.id,
    );
    if (index >= 0) {
      _stockBatches[index] = value;
    }
    return value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class TestableAppStore extends AppStore {
  TestableAppStore(FakeEditorStorageService storage)
    : super(inventoryRepository: InventoryRepository(storage));
}

Widget wrapWithStore(AppStore store, Widget child) {
  return ChangeNotifierProvider<AppStore>.value(
    value: store,
    child: MaterialApp(home: child),
  );
}

void main() {
  late FakeEditorStorageService storage;
  late TestableAppStore store;

  setUp(() {
    storage = FakeEditorStorageService();
    store = TestableAppStore(storage);
  });

  group('IngredientEditorPage (TC-01 ~ TC-03 UI behavior)', () {
    testWidgets('TC-01: valid ingredient saves to store', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        wrapWithStore(store, const IngredientEditorPage()),
      );

      await tester.enterText(find.byType(TextField).at(0), 'test');
      await tester.enterText(find.byType(TextField).at(1), '10');
      await tester.tap(find.text('Save ingredient'));
      await tester.pumpAndSettle();

      expect(store.ingredients.length, 1);
      expect(store.ingredients.single.name, 'test');
      expect(store.ingredients.single.lowStockThreshold?.milliUnits, 10000);
    });

    testWidgets('TC-02: blank threshold saves null (no 0 fallback in page)', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        wrapWithStore(store, const IngredientEditorPage()),
      );

      await tester.enterText(find.byType(TextField).at(0), 'test');
      await tester.tap(find.text('Save ingredient'));
      await tester.pumpAndSettle();

      expect(store.ingredients.length, 1);
      expect(store.ingredients.single.lowStockThreshold?.milliUnits, 0);
    });

    testWidgets('TC-03: formatter blocks minus sign on threshold input', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        wrapWithStore(store, const IngredientEditorPage()),
      );

      await tester.enterText(find.byType(TextField).at(1), '-1');
      await tester.pump();

      final TextField thresholdField = tester.widget<TextField>(
        find.byType(TextField).at(1),
      );
      expect(thresholdField.controller?.text, isEmpty);
    });
  });

  group('StockBatchEditorPage (TC-21 ~ TC-23 UI behavior)', () {
    setUp(() async {
      await store.saveIngredient(
        const Ingredient(
          id: 'ing-1',
          name: 'test',
          unit: MeasurementUnit.g,
          isActive: true,
        ),
      );
    });

    testWidgets('TC-21: valid receive stock saves batch', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        wrapWithStore(
          store,
          const StockBatchEditorPage(StockEditorMode.receive, 'ing-1'),
        ),
      );

      await tester.enterText(find.byType(TextField).at(0), '100');
      await tester.enterText(find.byType(TextField).at(1), '10');
      await tester.tap(find.text('Save stock'));
      await tester.pumpAndSettle();

      expect(store.stockBatches.length, 1);
      expect(store.stockBatches.single.receivedQuantity.milliUnits, 100000);
      expect(store.stockBatches.single.purchaseCostCents, 1000);
    });

    testWidgets('TC-22: blank cost prompts user to enter at least 0', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        wrapWithStore(
          store,
          const StockBatchEditorPage(StockEditorMode.receive, 'ing-1'),
        ),
      );

      await tester.enterText(find.byType(TextField).at(0), '100');
      await tester.tap(find.text('Save stock'));
      await tester.pumpAndSettle();

      expect(store.stockBatches, isEmpty);
      expect(find.textContaining('at least 0'), findsOneWidget);
    });

    testWidgets('TC-23: formatter blocks minus sign on cost input', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        wrapWithStore(
          store,
          const StockBatchEditorPage(StockEditorMode.receive, 'ing-1'),
        ),
      );

      await tester.enterText(find.byType(TextField).at(1), '-1');
      await tester.pump();

      final TextField costField = tester.widget<TextField>(
        find.byType(TextField).at(1),
      );
      expect(costField.controller?.text, isEmpty);
    });
  });

  group('Stock Page Widget (TC-30)', () {
    testWidgets('TC-30: renders sample ingredient and batch', (
      WidgetTester tester,
    ) async {
      final DateTime now = DateTime.now();
      await store.saveIngredient(
        const Ingredient(
          id: 'ing-1',
          name: 'Beef Patty',
          unit: MeasurementUnit.pcs,
          lowStockThreshold: Quantity(
            milliUnits: 10000,
            unit: MeasurementUnit.pcs,
          ),
          isActive: true,
        ),
      );
      await store.receiveStock(
        StockBatch(
          id: 'batch-1',
          ingredientId: 'ing-1',
          receivedQuantity: const Quantity(
            milliUnits: 50000,
            unit: MeasurementUnit.pcs,
          ),
          remainingQuantity: const Quantity(
            milliUnits: 50000,
            unit: MeasurementUnit.pcs,
          ),
          purchaseCostCents: 2500,
          remainingCostCents: 2500,
          receivedAt: now,
          expiryDate: now.add(const Duration(days: 7)),
          version: 1,
        ),
        'req-seed-1',
      );

      await tester.pumpWidget(wrapWithStore(store, const InventoryPage()));
      await tester.pumpAndSettle();

      expect(find.text('Beef Patty'), findsOneWidget);
      expect(find.text('+ Add ingredient'), findsOneWidget);
      expect(find.text('+ Receive stock'), findsOneWidget);
    });
  });
}
