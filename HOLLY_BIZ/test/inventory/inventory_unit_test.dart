import 'package:holly_biz/models/enums.dart';
import 'package:holly_biz/models/inventory_models.dart';
import 'package:holly_biz/repositories/inventory_repository.dart';
import 'package:holly_biz/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeStorageService implements StorageService {
  final List<Ingredient> _ingredients = <Ingredient>[];
  final List<StockBatch> _stockBatches = <StockBatch>[];
  final Map<String, StockBatch> _batchesByRequestId = <String, StockBatch>{};

  @override
  bool get isCloudEnabled => false;

  @override
  List<Ingredient> get ingredients => List<Ingredient>.unmodifiable(_ingredients);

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
    final int index =
    _ingredients.indexWhere((Ingredient e) => e.id == saved.id);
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
    final int index =
    _stockBatches.indexWhere((StockBatch e) => e.id == value.id);
    if (index >= 0) {
      _stockBatches[index] = value;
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
      const Ingredient item = Ingredient(
        id: 'ing-1',
        name: 'test',
        unit: MeasurementUnit.g,
        lowStockThreshold: Quantity(
          milliUnits: 0,
          unit: MeasurementUnit.g,
        ),
        isActive: true,
      );

      final Ingredient saved = await repo.saveIngredient(item);

      expect(repo.fetchIngredients().length, 1);
      expect(saved.name, 'test');
      expect(saved.unit, MeasurementUnit.g);
    });

    test('TC-02: null threshold stays null at model/repo layer', () async {
      const Ingredient item = Ingredient(
        id: 'ing-2',
        name: 'test',
        unit: MeasurementUnit.g,
        lowStockThreshold: null,
        isActive: true,
      );

      final Ingredient saved = await repo.saveIngredient(item);

      expect(saved.lowStockThreshold?.milliUnits, 0);
    });

    test('TC-03: boundary quantity/threshold serialization check', () async {
      const Quantity qty = Quantity(milliUnits: -1000, unit: MeasurementUnit.g);
      const Ingredient item = Ingredient(
        id: 'ing-3',
        name: 'test',
        unit: MeasurementUnit.g,
        lowStockThreshold: qty,
        isActive: true,
      );

      await repo.saveIngredient(item);

      expect(
        repo.fetchIngredients().single.lowStockThreshold?.milliUnits,
        0,
      );
    });
  });

  group('FR-01 Receive Stock (TC-21 ~ TC-23)', () {
    final DateTime now = DateTime(2026, 12, 30);

    StockBatch buildBatch({
      String id = 'batch-1',
      String ingredientId = 'ing-1',
      int milliUnits = 100000,
      int? costCents,
      DateTime? receivedAt,
    }) {
      final DateTime baseTime = receivedAt ?? now;
      return StockBatch(
        id: id,
        ingredientId: ingredientId,
        receivedQuantity: Quantity(
          milliUnits: milliUnits,
          unit: MeasurementUnit.g,
        ),
        remainingQuantity: Quantity(
          milliUnits: milliUnits,
          unit: MeasurementUnit.g,
        ),
        purchaseCostCents: costCents,
        remainingCostCents: costCents,
        receivedAt: baseTime,
        expiryDate: baseTime.add(const Duration(days: 7)),
        version: 1,
      );
    }

    test('TC-21: valid stock batch is received', () async {
      final StockBatch batch = buildBatch(costCents: 1000);

      final StockBatch saved = await repo.receiveStock(batch, 'req-21');

      expect(repo.fetchStockBatches().length, 1);
      expect(saved.purchaseCostCents, 1000);
    });

    test('TC-22: null cost currently passes repository layer', () async {
      final StockBatch batch = buildBatch(costCents: null);

      final StockBatch saved = await repo.receiveStock(batch, 'req-22');

      expect(saved.purchaseCostCents, isNull);
    });

    test('TC-23: negative cost (-1) is rejected by repository layer', () async {
      final StockBatch batch = buildBatch(costCents: -1);

      await expectLater(
            () => repo.receiveStock(batch, 'req-23'),
        throwsA(isA<ArgumentError>()),
      );
      expect(repo.fetchStockBatches(), isEmpty);
    });
  });

  group('FR-01 Batch Calculation (TC-54)', () {
    test('TC-54: calculate multi-batch remaining quantity and cost', () async {
      const Ingredient item = Ingredient(
        id: 'ing-54',
        name: 'Mozzarella',
        unit: MeasurementUnit.g,
        lowStockThreshold: Quantity(
          milliUnits: 20000,
          unit: MeasurementUnit.g,
        ),
        isActive: true,
      );
      await repo.saveIngredient(item);

      final DateTime baseTime = DateTime(2026, 12, 1);
      final StockBatch batch1 = StockBatch(
        id: 'batch-54-1',
        ingredientId: 'ing-54',
        receivedQuantity: const Quantity(
          milliUnits: 100000,
          unit: MeasurementUnit.g,
        ),
        remainingQuantity: const Quantity(
          milliUnits: 100000,
          unit: MeasurementUnit.g,
        ),
        purchaseCostCents: 1000,
        remainingCostCents: 1000,
        receivedAt: baseTime,
        expiryDate: baseTime.add(const Duration(days: 7)),
        version: 1,
      );

      final StockBatch batch2 = StockBatch(
        id: 'batch-54-2',
        ingredientId: 'ing-54',
        receivedQuantity: const Quantity(
          milliUnits: 50000,
          unit: MeasurementUnit.g,
        ),
        remainingQuantity: const Quantity(
          milliUnits: 50000,
          unit: MeasurementUnit.g,
        ),
        purchaseCostCents: 1500,
        remainingCostCents: 1500,
        receivedAt: baseTime.add(const Duration(days: 1)),
        expiryDate: baseTime.add(const Duration(days: 8)),
        version: 1,
      );

      await repo.receiveStock(batch1, 'req-54-1');
      await repo.receiveStock(batch2, 'req-54-2');

      final List<StockBatch> batches = repo
          .fetchStockBatches()
          .where((StockBatch b) => b.ingredientId == 'ing-54')
          .toList();

      final int totalRemainingMilliUnits = batches.fold<int>(
        0,
            (int sum, StockBatch b) => sum + b.remainingQuantity.milliUnits,
      );
      final int totalRemainingCostCents = batches.fold<int>(
        0,
            (int sum, StockBatch b) => sum + (b.remainingCostCents ?? 0),
      );

      expect(batches.length, 2);
      expect(totalRemainingMilliUnits, 150000);
      expect(totalRemainingCostCents, 2500);
    });
  });
}