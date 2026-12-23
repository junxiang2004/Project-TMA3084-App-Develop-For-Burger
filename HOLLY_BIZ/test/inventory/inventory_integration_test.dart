import 'package:flutter/material.dart';
import 'package:holly_biz/models/enums.dart';
import 'package:holly_biz/models/inventory_models.dart';
import 'package:holly_biz/providers/app_store.dart';
import 'package:holly_biz/repositories/inventory_repository.dart';
import 'package:holly_biz/screens/inventory/ingredient_batches_page.dart';
import 'package:holly_biz/screens/inventory/ingredient_editor_page.dart';
import 'package:holly_biz/screens/inventory/inventory_page.dart';
import 'package:holly_biz/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class FakeIntegrationStorageService implements StorageService {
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
    final int idx = _ingredients.indexWhere((Ingredient e) => e.id == saved.id);
    if (idx >= 0) {
      _ingredients[idx] = saved;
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
    final int idx = _stockBatches.indexWhere(
      (StockBatch e) => e.id == value.id,
    );
    if (idx >= 0) {
      _stockBatches[idx] = value;
    }
    return value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class TestableAppStore extends AppStore {
  TestableAppStore(FakeIntegrationStorageService storage)
    : super(inventoryRepository: InventoryRepository(storage));
}

void main() {
  late FakeIntegrationStorageService storage;
  late TestableAppStore store;

  setUp(() {
    storage = FakeIntegrationStorageService();
    store = TestableAppStore(storage);
  });

  Widget buildApp(Widget home) {
    return ChangeNotifierProvider<AppStore>.value(
      value: store,
      child: MaterialApp(
        home: home,
        routes: <String, WidgetBuilder>{
          '/add-ingredient': (_) => const IngredientEditorPage(),
        },
      ),
    );
  }

  testWidgets(
    'TC-32: add ingredient from stock page and retrieve updated list',
    (WidgetTester tester) async {
      await tester.pumpWidget(buildApp(const InventoryPage()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('+ Add ingredient'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), 'Mozzarella');
      await tester.enterText(find.byType(TextField).at(1), '50');
      await tester.tap(find.text('Save ingredient'));
      await tester.pumpAndSettle();

      expect(find.text('Mozzarella'), findsOneWidget);
      expect(
        store.ingredients.any((Ingredient item) => item.name == 'Mozzarella'),
        isTrue,
      );
    },
  );

  testWidgets(
    'TC-52: edit ingredient and verify list update without duplicates',
    (WidgetTester tester) async {
      const Ingredient existing = Ingredient(
        id: 'ing_edit_1',
        name: 'Mozzarella',
        unit: MeasurementUnit.g,
        lowStockThreshold: Quantity(milliUnits: 20000, unit: MeasurementUnit.g),
        isActive: true,
      );
      await store.saveIngredient(existing);

      await tester.pumpWidget(buildApp(const InventoryPage()));
      await tester.pumpAndSettle();

      const Ingredient updated = Ingredient(
        id: 'ing_edit_1',
        name: 'Mozzarella',
        unit: MeasurementUnit.pcs,
        lowStockThreshold: Quantity(
          milliUnits: 5000,
          unit: MeasurementUnit.pcs,
        ),
        isActive: true,
      );
      await store.saveIngredient(updated);
      await tester.pumpAndSettle();

      final List<Ingredient> matches = store.ingredients
          .where((Ingredient item) => item.id == 'ing_edit_1')
          .toList();
      expect(matches.length, 1);
      expect(matches.single.unit, MeasurementUnit.pcs);
      expect(matches.single.lowStockThreshold?.milliUnits, 5000);
      expect(find.text('Mozzarella'), findsOneWidget);
    },
  );

  testWidgets(
    'TC-53: open IngredientBatchesPage and verify persisted batches',
    (WidgetTester tester) async {
      const Ingredient ing = Ingredient(
        id: 'ing_batch_1',
        name: 'Beef Patty',
        unit: MeasurementUnit.pcs,
        lowStockThreshold: Quantity(
          milliUnits: 10000,
          unit: MeasurementUnit.pcs,
        ),
        isActive: true,
      );
      await store.saveIngredient(ing);

      final DateTime receivedAt = DateTime(2026, 12, 18);
      final DateTime expiryDate = DateTime(2026, 12, 30);
      await store.receiveStock(
        StockBatch(
          id: 'batch_1',
          ingredientId: 'ing_batch_1',
          receivedQuantity: const Quantity(
            milliUnits: 40000,
            unit: MeasurementUnit.pcs,
          ),
          remainingQuantity: const Quantity(
            milliUnits: 35000,
            unit: MeasurementUnit.pcs,
          ),
          purchaseCostCents: 8000,
          remainingCostCents: 7000,
          receivedAt: receivedAt,
          expiryDate: expiryDate,
          version: 1,
        ),
        'req-tc53',
      );

      await tester.pumpWidget(
        buildApp(const IngredientBatchesPage('ing_batch_1')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Beef Patty'), findsWidgets);
      expect(store.stockBatches.length, 1);
      expect(store.stockBatches.first.remainingQuantity.milliUnits, 35000);
      expect(store.stockBatches.first.remainingCostCents, 7000);
    },
  );
}
