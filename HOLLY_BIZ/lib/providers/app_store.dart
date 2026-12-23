import 'package:flutter/foundation.dart';

import '../core/app_error.dart';
import '../models/inventory_models.dart';
import '../models/product_models.dart';
import '../repositories/inventory_repository.dart';
import '../repositories/product_repository.dart';
import '../services/storage_service.dart';

class AppStore extends ChangeNotifier {
  final StorageService _storage;
  final ProductRepository _productRepo;
  final InventoryRepository _inventoryRepo;

  List<Product> products = <Product>[];
  List<Ingredient> ingredients = <Ingredient>[];
  List<StockBatch> stockBatches = <StockBatch>[];
  String? selectedEventId = 'evt_01';
  bool isLoading = false;
  bool isSaving = false;
  AppError? error;

  AppStore({
    ProductRepository? productRepository,
    InventoryRepository? inventoryRepository,
  }) : this._withStorage(
         StorageService(),
         productRepository: productRepository,
         inventoryRepository: inventoryRepository,
       );

  AppStore._withStorage(
    StorageService defaultStorage, {
    ProductRepository? productRepository,
    InventoryRepository? inventoryRepository,
  }) : _storage = defaultStorage,
       _productRepo = productRepository ?? ProductRepository(defaultStorage),
       _inventoryRepo =
           inventoryRepository ?? InventoryRepository(defaultStorage) {
    _syncFromRepositories();
    if (_storage.isCloudEnabled) {
      _initCloudData();
    }
  }

  void _syncFromRepositories() {
    products = _productRepo.fetchProducts();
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

  Product? productById(String id) {
    for (final Product p in products) {
      if (p.id == id) return p;
    }
    return null;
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

  ProductCostResult costFor(String productId) {
    final Product? product = productById(productId);
    if (product == null) {
      return ProductCostResult(
        productId: productId,
        costCents: null,
        unitProfitCents: null,
        marginPercent: null,
        missingIngredientIds: const <String>[],
      );
    }

    final DateTime now = DateTime.now();
    int totalCost = 0;
    final List<String> missing = <String>[];

    for (final RecipeItem item in product.recipe) {
      final List<StockBatch> batches = batchesFor(item.ingredientId);
      final List<StockBatch> usable = batches
          .where(
            (StockBatch b) =>
                b.remainingQuantity.milliUnits > 0 &&
                !b.expiryDate.isBefore(now),
          )
          .toList();
      final List<StockBatch> positive = batches
          .where((StockBatch b) => b.remainingQuantity.milliUnits > 0)
          .toList();
      final List<StockBatch> pool = usable.isNotEmpty
          ? usable
          : (positive.isNotEmpty ? positive : batches);

      int? lineCents;
      for (final StockBatch batch in pool) {
        if (batch.remainingQuantity.milliUnits > 0 &&
            batch.remainingCostCents != null) {
          lineCents =
              ((item.quantityPerProduct.milliUnits *
                          batch.remainingCostCents!) /
                      batch.remainingQuantity.milliUnits)
                  .round();
          break;
        }
        if (batch.receivedQuantity.milliUnits > 0 &&
            batch.purchaseCostCents != null) {
          lineCents =
              ((item.quantityPerProduct.milliUnits * batch.purchaseCostCents!) /
                      batch.receivedQuantity.milliUnits)
                  .round();
          break;
        }
      }

      if (lineCents == null) {
        missing.add(item.ingredientId);
      } else {
        totalCost += lineCents;
      }
    }

    if (missing.isNotEmpty) {
      return ProductCostResult(
        productId: productId,
        costCents: null,
        unitProfitCents: null,
        marginPercent: null,
        missingIngredientIds: missing,
      );
    }

    final int unitProfit = product.sellingPriceCents - totalCost;
    final double margin = product.sellingPriceCents > 0
        ? (unitProfit / product.sellingPriceCents) * 100.0
        : 0.0;

    return ProductCostResult(
      productId: productId,
      costCents: totalCost,
      unitProfitCents: unitProfit,
      marginPercent: margin,
      missingIngredientIds: const <String>[],
    );
  }

  Future<Product> saveProduct(Product value) async {
    isSaving = true;
    error = null;
    notifyListeners();
    try {
      final Product saved = await _productRepo.saveProduct(value);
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

  Future<void> deleteProduct(String id) async {
    isSaving = true;
    error = null;
    notifyListeners();
    try {
      await _productRepo.deleteProduct(id);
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
