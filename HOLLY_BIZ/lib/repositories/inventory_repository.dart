import '../models/inventory_models.dart';
import '../services/storage_service.dart';

class InventoryRepository {
  final StorageService _storage;

  InventoryRepository(this._storage);

  List<Ingredient> fetchIngredients() => _storage.ingredients;

  List<StockBatch> fetchStockBatches() => _storage.stockBatches;

  Future<Ingredient> saveIngredient(Ingredient value) {
    return _storage.upsertIngredient(value);
  }

  Future<StockBatch> receiveStock(StockBatch value, String requestId) {
    return _storage.insertStockBatch(value, requestId);
  }

  Future<StockBatch> updateStock(StockBatch value) {
    return _storage.updateStockBatch(value);
  }
}
