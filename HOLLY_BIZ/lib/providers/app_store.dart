import 'package:flutter/foundation.dart';

import '../core/app_error.dart';
import '../models/inventory_models.dart';
import '../repositories/inventory_repository.dart';
import '../services/storage_service.dart';

class AppStore extends ChangeNotifier {
  final StorageService _storage;
  final InventoryRepository _inventoryRepo;

  List<Ingredient> ingredients = <Ingredient>[];
  List<StockBatch> stockBatches = <StockBatch>[];
  String? selectedEventId = 'evt_01';
  bool isLoading = false;
  bool isSaving = false;
  AppError? error;

  AppStore({InventoryRepository? inventoryRepository})
    : this._withStorage(
        StorageService(),
        inventoryRepository: inventoryRepository,
      );

  AppStore._withStorage(
    StorageService defaultStorage, {
    InventoryRepository? inventoryRepository,
  }) : _storage = defaultStorage,
       _inventoryRepo =
           inventoryRepository ?? InventoryRepository(defaultStorage) {
    _syncFromRepositories();
    if (_storage.isCloudEnabled) {
      _initCloudData();
    }
  }

  void _syncFromRepositories() {
    ingredients = _inventoryRepo.fetchIngredients();
    stockBatches = _inventoryRepo.fetchStockBatches();
  }

  Future<void> _initCloudData() async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      await _storage.initialize();
      _syncFromRepositories();
    } on AppError catch (e) {
      error = e;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Ingredient? ingredientById(String id) {
    for (final Ingredient ing in ingredients) {
      if (ing.id == id) return ing;
    }
    return null;
  }

  StockBatch? batchById(String id) {
    for (final StockBatch b in stockBatches) {
      if (b.id == id) return b;
    }
    return null;
  }

  List<StockBatch> batchesFor(String ingredientId) {
    return stockBatches
        .where((StockBatch b) => b.ingredientId == ingredientId)
        .toList();
  }

  List<StockSummary> stockSummary() {
    final DateTime now = DateTime.now();
    final DateTime expiringCutoff = now.add(const Duration(days: 3));

    return ingredients.where((Ingredient ing) => ing.id != null).map((
      Ingredient ing,
    ) {
      final String id = ing.id!;
      final List<StockBatch> batches = batchesFor(id);

      int totalMilli = 0;
      int usableMilli = 0;
      int expiredMilli = 0;
      int expiringMilli = 0;

      for (final StockBatch b in batches) {
        final int rem = b.remainingQuantity.milliUnits;
        if (rem <= 0) continue;
        totalMilli += rem;
        if (b.expiryDate.isBefore(now)) {
          expiredMilli += rem;
        } else {
          usableMilli += rem;
          if (!b.expiryDate.isAfter(expiringCutoff)) {
            expiringMilli += rem;
          }
        }
      }

      final bool isLow =
          ing.lowStockThreshold != null &&
          usableMilli > 0 &&
          usableMilli <= ing.lowStockThreshold!.milliUnits;

      return StockSummary(
        ingredientId: id,
        totalQuantity: Quantity(milliUnits: totalMilli, unit: ing.unit),
        usableQuantity: Quantity(milliUnits: usableMilli, unit: ing.unit),
        expiredQuantity: Quantity(milliUnits: expiredMilli, unit: ing.unit),
        expiringQuantity: Quantity(milliUnits: expiringMilli, unit: ing.unit),
        isLowStock: isLow,
      );
    }).toList();
  }

  Future<Ingredient> saveIngredient(Ingredient value) async {
    isSaving = true;
    error = null;
    notifyListeners();
    try {
      final Ingredient saved = await _inventoryRepo.saveIngredient(value);
      _syncFromRepositories();
      return saved;
    } on AppError catch (e) {
      error = e;
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<StockBatch> receiveStock(StockBatch value, String requestId) async {
    isSaving = true;
    error = null;
    notifyListeners();
    try {
      final StockBatch saved = await _inventoryRepo.receiveStock(
        value,
        requestId,
      );
      _syncFromRepositories();
      return saved;
    } on AppError catch (e) {
      error = e;
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<StockBatch> updateStock(StockBatch value) async {
    isSaving = true;
    error = null;
    notifyListeners();
    try {
      final StockBatch saved = await _inventoryRepo.updateStock(value);
      _syncFromRepositories();
      return saved;
    } on AppError catch (e) {
      error = e;
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<void> deleteStockBatch(String batchId) async {
    isSaving = true;
    error = null;
    notifyListeners();
    try {
      await _storage.deleteStockBatch(batchId);
      _syncFromRepositories();
    } on AppError catch (e) {
      error = e;
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<void> deleteIngredient(String targetIngredientId) async {
    isSaving = true;
    error = null;
    notifyListeners();
    try {
      await _storage.deleteIngredient(targetIngredientId);
      _syncFromRepositories();
    } on AppError catch (e) {
      error = e;
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }
}
