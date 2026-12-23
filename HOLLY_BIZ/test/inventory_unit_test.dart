import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/models/enums.dart';
import 'package:flutter_application_1/models/inventory_models.dart';
import 'package:flutter_application_1/repositories/inventory_repository.dart';
import 'package:flutter_application_1/services/storage_service.dart';

class FakeStorageService implements StorageService {
  final List<Ingredient> ingredients = [];
  final List<StockBatch> stockBatches = [];
  final Map<String, StockBatch> batchesByRequestId = {};

  @override
  Future<Ingredient> upsertIngredient(Ingredient value) async {
    final index = ingredients.indexWhere((e) => e.id == value.id);
    if (index >= 0 && value.id != null) {
      ingredients[index] = value;
    } else {
      ingredients.add(value);
    }
    return value;
  }

  @override
  Future<StockBatch> insertStockBatch(
      StockBatch value,
      String requestId,
      ) async {
    batchesByRequestId[requestId] = value;
    stockBatches.add(value);
    return value;
  }

  @override
  Future<StockBatch> updateStockBatch(StockBatch value) async {
    final index = stockBatches.indexWhere((e) => e.id == value.id);
    if (index >= 0) {
      stockBatches[index] = value;
    }
    return value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeStorageService storage;
  late InventoryRepository repo;

  setUp(() {
    storage = FakeStorageService();
    repo = InventoryRepository(storage);
  });

  group('FR-01 Add Ingredient (TC-01 ~ TC-03)', () {
    test('TC-01: valid ingredient is saved', () async {
      final item = Ingredient(
        id: 'ing-1',
        name: 'test',
        unit: MeasurementUnit.g,
        lowStockThreshold: const Quantity(
          milliUnits: 0,
          unit: MeasurementUnit.g,
        ),
        isActive: true,
      );

      final saved = await repo.saveIngredient(item);

      expect(repo.fetchIngredients().length, 1);
      expect(saved.name, 'test');
      expect(saved.unit, MeasurementUnit.g);
    });

    test('TC-02: null threshold stays null at model/repo layer', () async {
      final item = Ingredient(
        id: 'ing-2',
        name: 'test',
        unit: MeasurementUnit.g,
        lowStockThreshold: null,
        isActive: true,
      );

      final saved = await repo.saveIngredient(item);

      expect(saved.lowStockThreshold, isNull);
    });

    test('TC-03: boundary quantity/threshold serialization check', () async {
      const qty = Quantity(milliUnits: -1000, unit: MeasurementUnit.g);
      final item = Ingredient(
        id: 'ing-3',
        name: 'test',
        unit: MeasurementUnit.g,
        lowStockThreshold: qty,
        isActive: true,
      );

      await repo.saveIngredient(item);

      expect(
        repo.fetchIngredients().single.toJson()['lowStockThreshold']['milliUnits'],
        -1000,
      );
    });
  });

  group('FR-01 Receive Stock (TC-21 ~ TC-23)', () {
    final now = DateTime(2026, 12, 30);

    StockBatch buildBatch({int? costCents}) => StockBatch(
      id: 'batch-1',
      ingredientId: 'ing-1',
      receivedQuantity: const Quantity(
        milliUnits: 100000,
        unit: MeasurementUnit.g,
      ),
      remainingQuantity: const Quantity(
        milliUnits: 100000,
        unit: MeasurementUnit.g,
      ),
      purchaseCostCents: costCents,
      remainingCostCents: costCents,
      receivedAt: now,
      expiryDate: now.add(const Duration(days: 7)),
      version: 1,
    );

    test('TC-21: valid stock batch is received', () async {
      final batch = buildBatch(costCents: 1000);

      final saved = await repo.receiveStock(batch, 'req-21');

      expect(repo.fetchStockBatches().length, 1);
      expect(saved.purchaseCostCents, 1000);
    });

    test('TC-22: null cost currently passes repository layer', () async {
      final batch = buildBatch(costCents: null);

      final saved = await repo.receiveStock(batch, 'req-22');

      expect(saved.purchaseCostCents, isNull);
    });

    test('TC-23: negative cost (-1) currently passes repository layer', () async {
      final batch = buildBatch(costCents: -1);

      final saved = await repo.receiveStock(batch, 'req-23');

      expect(saved.purchaseCostCents, -1);
    });
  });
}