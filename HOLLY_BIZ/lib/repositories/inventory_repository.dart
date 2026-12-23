import '../models/inventory_models.dart';
import '../services/storage_service.dart';

class InventoryRepository {
  final StorageService _storage;

  InventoryRepository(this._storage);

  List<Ingredient> fetchIngredients() => _storage.ingredients;

  List<StockBatch> fetchStockBatches() => _storage.stockBatches;

  Future<Ingredient> saveIngredient(Ingredient value) {
    final Quantity? rawThreshold = value.lowStockThreshold;
    final Quantity normalizedThreshold = rawThreshold == null
        ? Quantity(milliUnits: 0, unit: value.unit)
        : Quantity(
            milliUnits: rawThreshold.milliUnits < 0
                ? 0
                : rawThreshold.milliUnits,
            unit: rawThreshold.unit,
          );

    final Ingredient normalized = Ingredient(
      id: value.id,
      name: value.name,
      unit: value.unit,
      lowStockThreshold: normalizedThreshold,
      isActive: value.isActive,
    );
    return _storage.upsertIngredient(normalized);
  }

  Future<StockBatch> receiveStock(StockBatch value, String requestId) {
    final int? purchaseCost = value.purchaseCostCents;
    final int? remainingCost = value.remainingCostCents;
    if ((purchaseCost != null && purchaseCost < 0) ||
        (remainingCost != null && remainingCost < 0)) {
      throw ArgumentError('Stock batch cost cannot be negative.');
    }
    return _storage.insertStockBatch(value, requestId);
  }

  Future<StockBatch> updateStock(StockBatch value) {
    return _storage.updateStockBatch(value);
  }
}
