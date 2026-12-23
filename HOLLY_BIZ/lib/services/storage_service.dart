import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../core/app_error.dart';
import '../models/enums.dart';
import '../models/inventory_models.dart';
import '../models/product_models.dart';

class StorageService {
  final FirebaseFirestore? _firestoreOverride;
  final List<Ingredient> _ingredients = <Ingredient>[];
  final List<StockBatch> _stockBatches = <StockBatch>[];
  final List<Product> _products = <Product>[];
  final Map<String, StockBatch> _receivedRequestCache = <String, StockBatch>{};
  int _nextBatchNumber = 108;

  StorageService({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore {
    if (!isCloudEnabled) {
      _seedLocalInventory();
      _seedLocalProducts();
    }
  }

  bool get isCloudEnabled =>
      _firestoreOverride != null || Firebase.apps.isNotEmpty;

  FirebaseFirestore get _db => _firestoreOverride ?? FirebaseFirestore.instance;

  List<Ingredient> get ingredients =>
      List<Ingredient>.unmodifiable(_ingredients);
  List<StockBatch> get stockBatches =>
      List<StockBatch>.unmodifiable(_stockBatches);
  List<Product> get products => List<Product>.unmodifiable(_products);

  Future<void> initialize() async {
    if (!isCloudEnabled) return;

    try {
      final QuerySnapshot ingredientsSnap = await _db
          .collection('ingredients')
          .get();
      final QuerySnapshot batchesSnap = await _db
          .collection('stock_batches')
          .get();
      final QuerySnapshot productsSnap = await _db.collection('products').get();

      bool didSeed = false;
      if (ingredientsSnap.docs.isEmpty && batchesSnap.docs.isEmpty) {
        await _seedInventoryFirestore();
        didSeed = true;
      }
      if (productsSnap.docs.isEmpty) {
        await _seedProductsFirestore();
        didSeed = true;
      }

      if (didSeed) {
        await _loadFromFirestore();
      } else {
        _applySnapshots(
          ingredientsSnap: ingredientsSnap,
          batchesSnap: batchesSnap,
          productsSnap: productsSnap,
        );
      }
    } on FirebaseException catch (e) {
      throw AppError(
        code: e.code,
        message: e.message ?? 'Failed to load data from Firebase.',
        retryable: true,
      );
    }
  }

  Future<void> _loadFromFirestore() async {
    final QuerySnapshot ingredientsSnap = await _db
        .collection('ingredients')
        .get();
    final QuerySnapshot batchesSnap = await _db
        .collection('stock_batches')
        .get();
    final QuerySnapshot productsSnap = await _db.collection('products').get();

    _applySnapshots(
      ingredientsSnap: ingredientsSnap,
      batchesSnap: batchesSnap,
      productsSnap: productsSnap,
    );
  }

  void _applySnapshots({
    required QuerySnapshot ingredientsSnap,
    required QuerySnapshot batchesSnap,
    required QuerySnapshot productsSnap,
  }) {
    _ingredients
      ..clear()
      ..addAll(
        ingredientsSnap.docs.map((QueryDocumentSnapshot doc) {
          final Map<String, dynamic> data = Map<String, dynamic>.from(
            (doc.data() as Map?) ?? const <String, dynamic>{},
          );
          data['id'] ??= doc.id;
          return Ingredient.fromJson(data);
        }),
      );

    int maxBatchNum = 107;
    final RegExp batchPattern = RegExp(r'^B-(\d+)$');

    _stockBatches
      ..clear()
      ..addAll(
        batchesSnap.docs.map((QueryDocumentSnapshot doc) {
          final Map<String, dynamic> data = Map<String, dynamic>.from(
            (doc.data() as Map?) ?? const <String, dynamic>{},
          );
          data['id'] ??= doc.id;
          final StockBatch batch = StockBatch.fromJson(data);
          final RegExpMatch? match = batchPattern.firstMatch(batch.id ?? '');
          if (match != null) {
            final int parsed = int.parse(match.group(1)!);
            if (parsed > maxBatchNum) {
              maxBatchNum = parsed;
            }
          }
          return batch;
        }),
      );

    _nextBatchNumber = maxBatchNum + 1;

    _products
      ..clear()
      ..addAll(
        productsSnap.docs.map((QueryDocumentSnapshot doc) {
          final Map<String, dynamic> data = Map<String, dynamic>.from(
            (doc.data() as Map?) ?? const <String, dynamic>{},
          );
          data['id'] ??= doc.id;
          return Product.fromJson(data);
        }),
      );
  }

  Future<void> _seedInventoryFirestore() async {
    _seedLocalInventory();
    final WriteBatch batch = _db.batch();

    for (final Ingredient ing in _ingredients) {
      final DocumentReference ref = _db.collection('ingredients').doc(ing.id);
      batch.set(ref, ing.toJson());
    }

    for (int i = 0; i < _stockBatches.length; i++) {
      final StockBatch stock = _stockBatches[i];
      final String docId = stock.id == 'B-101' && i > 0
          ? 'B-102'
          : (stock.id ?? 'B-${101 + i}');
      final StockBatch normalized = StockBatch(
        id: docId,
        ingredientId: stock.ingredientId,
        receivedQuantity: stock.receivedQuantity,
        remainingQuantity: stock.remainingQuantity,
        purchaseCostCents: stock.purchaseCostCents,
        remainingCostCents: stock.remainingCostCents,
        receivedAt: stock.receivedAt,
        expiryDate: stock.expiryDate,
        version: stock.version,
      );
      final DocumentReference ref = _db.collection('stock_batches').doc(docId);
      batch.set(ref, normalized.toJson());
    }

    await batch.commit();
  }

  Future<void> _seedProductsFirestore() async {
    _seedLocalProducts();
    final WriteBatch batch = _db.batch();

    for (final Product product in _products) {
      final DocumentReference ref = _db.collection('products').doc(product.id);
      batch.set(ref, product.toJson());
    }

    await batch.commit();
  }

  void _seedLocalInventory() {
    final DateTime now = DateTime.now();

    _ingredients
      ..clear()
      ..addAll(const <Ingredient>[
        Ingredient(
          id: 'ing_bun',
          name: 'Brioche bun',
          unit: MeasurementUnit.pcs,
          lowStockThreshold: Quantity(
            milliUnits: 30000,
            unit: MeasurementUnit.pcs,
          ),
          isActive: true,
        ),
        Ingredient(
          id: 'ing_beef',
          name: 'Beef patty',
          unit: MeasurementUnit.pcs,
          lowStockThreshold: Quantity(
            milliUnits: 25000,
            unit: MeasurementUnit.pcs,
          ),
          isActive: true,
        ),
        Ingredient(
          id: 'ing_chicken',
          name: 'Chicken patty',
          unit: MeasurementUnit.pcs,
          lowStockThreshold: Quantity(
            milliUnits: 30000,
            unit: MeasurementUnit.pcs,
          ),
          isActive: true,
        ),
        Ingredient(
          id: 'ing_cheese',
          name: 'Cheddar cheese',
          unit: MeasurementUnit.pcs,
          lowStockThreshold: Quantity(
            milliUnits: 40000,
            unit: MeasurementUnit.pcs,
          ),
          isActive: true,
        ),
        Ingredient(
          id: 'ing_sauce',
          name: 'Signature sauce',
          unit: MeasurementUnit.ml,
          lowStockThreshold: Quantity(
            milliUnits: 1000000,
            unit: MeasurementUnit.ml,
          ),
          isActive: true,
        ),
        Ingredient(
          id: 'ing_lettuce',
          name: 'Fresh lettuce',
          unit: MeasurementUnit.g,
          lowStockThreshold: Quantity(
            milliUnits: 500000,
            unit: MeasurementUnit.g,
          ),
          isActive: true,
        ),
      ]);

    _stockBatches
      ..clear()
      ..addAll(<StockBatch>[
        StockBatch(
          id: 'B-101',
          ingredientId: 'ing_bun',
          receivedQuantity: const Quantity(
            milliUnits: 24000,
            unit: MeasurementUnit.pcs,
          ),
          remainingQuantity: const Quantity(
            milliUnits: 24000,
            unit: MeasurementUnit.pcs,
          ),
          purchaseCostCents: 2880,
          remainingCostCents: 2880,
          receivedAt: now.subtract(const Duration(days: 2)),
          expiryDate: now.add(const Duration(days: 5)),
          version: 1,
        ),
        StockBatch(
          id: 'B-104',
          ingredientId: 'ing_beef',
          receivedQuantity: const Quantity(
            milliUnits: 18000,
            unit: MeasurementUnit.pcs,
          ),
          remainingQuantity: const Quantity(
            milliUnits: 18000,
            unit: MeasurementUnit.pcs,
          ),
          purchaseCostCents: 5040,
          remainingCostCents: 5040,
          receivedAt: now.subtract(const Duration(days: 1)),
          expiryDate: now.add(const Duration(days: 12)),
          version: 1,
        ),
        StockBatch(
          id: 'B-105',
          ingredientId: 'ing_chicken',
          receivedQuantity: const Quantity(
            milliUnits: 70000,
            unit: MeasurementUnit.pcs,
          ),
          remainingQuantity: const Quantity(
            milliUnits: 70000,
            unit: MeasurementUnit.pcs,
          ),
          purchaseCostCents: 15400,
          remainingCostCents: 15400,
          receivedAt: now.subtract(const Duration(days: 1)),
          expiryDate: now.add(const Duration(days: 12)),
          version: 1,
        ),
        StockBatch(
          id: 'B-106',
          ingredientId: 'ing_cheese',
          receivedQuantity: const Quantity(
            milliUnits: 120000,
            unit: MeasurementUnit.pcs,
          ),
          remainingQuantity: const Quantity(
            milliUnits: 120000,
            unit: MeasurementUnit.pcs,
          ),
          purchaseCostCents: 7800,
          remainingCostCents: 7800,
          receivedAt: now.subtract(const Duration(days: 3)),
          expiryDate: now.add(const Duration(days: 20)),
          version: 1,
        ),
        StockBatch(
          id: 'B-107',
          ingredientId: 'ing_sauce',
          receivedQuantity: const Quantity(
            milliUnits: 4500000,
            unit: MeasurementUnit.ml,
          ),
          remainingQuantity: const Quantity(
            milliUnits: 4500000,
            unit: MeasurementUnit.ml,
          ),
          purchaseCostCents: 6750,
          remainingCostCents: 6750,
          receivedAt: now.subtract(const Duration(days: 4)),
          expiryDate: now.add(const Duration(days: 29)),
          version: 1,
        ),
        StockBatch(
          id: 'B-102',
          ingredientId: 'ing_lettuce',
          receivedQuantity: const Quantity(
            milliUnits: 2000000,
            unit: MeasurementUnit.g,
          ),
          remainingQuantity: const Quantity(
            milliUnits: 2000000,
            unit: MeasurementUnit.g,
          ),
          purchaseCostCents: 1600,
          remainingCostCents: 1600,
          receivedAt: now.subtract(const Duration(days: 1)),
          expiryDate: now.add(const Duration(days: 2)),
          version: 1,
        ),
        StockBatch(
          id: 'B-099',
          ingredientId: 'ing_lettuce',
          receivedQuantity: const Quantity(
            milliUnits: 120000,
            unit: MeasurementUnit.g,
          ),
          remainingQuantity: const Quantity(
            milliUnits: 120000,
            unit: MeasurementUnit.g,
          ),
          purchaseCostCents: 96,
          remainingCostCents: 96,
          receivedAt: now.subtract(const Duration(days: 6)),
          expiryDate: now.subtract(const Duration(days: 1)),
          version: 1,
        ),
      ]);
  }

  void _seedLocalProducts() {
    _products
      ..clear()
      ..addAll(const <Product>[
        Product(
          id: 'prod_holly_classic',
          name: 'Holly Classic',
          sellingPriceCents: 1200,
          isActive: true,
          version: 1,
          recipe: <RecipeItem>[
            RecipeItem(
              ingredientId: 'ing_bun',
              quantityPerProduct: Quantity(
                milliUnits: 1000,
                unit: MeasurementUnit.pcs,
              ),
            ),
            RecipeItem(
              ingredientId: 'ing_beef',
              quantityPerProduct: Quantity(
                milliUnits: 1000,
                unit: MeasurementUnit.pcs,
              ),
            ),
            RecipeItem(
              ingredientId: 'ing_sauce',
              quantityPerProduct: Quantity(
                milliUnits: 20000,
                unit: MeasurementUnit.ml,
              ),
            ),
            RecipeItem(
              ingredientId: 'ing_lettuce',
              quantityPerProduct: Quantity(
                milliUnits: 25000,
                unit: MeasurementUnit.g,
              ),
            ),
          ],
        ),
        Product(
          id: 'prod_cheesy_holly',
          name: 'Cheesy Holly',
          sellingPriceCents: 1450,
          isActive: true,
          version: 1,
          recipe: <RecipeItem>[
            RecipeItem(
              ingredientId: 'ing_bun',
              quantityPerProduct: Quantity(
                milliUnits: 1000,
                unit: MeasurementUnit.pcs,
              ),
            ),
            RecipeItem(
              ingredientId: 'ing_beef',
              quantityPerProduct: Quantity(
                milliUnits: 1000,
                unit: MeasurementUnit.pcs,
              ),
            ),
            RecipeItem(
              ingredientId: 'ing_cheese',
              quantityPerProduct: Quantity(
                milliUnits: 2000,
                unit: MeasurementUnit.pcs,
              ),
            ),
            RecipeItem(
              ingredientId: 'ing_sauce',
              quantityPerProduct: Quantity(
                milliUnits: 20000,
                unit: MeasurementUnit.ml,
              ),
            ),
            RecipeItem(
              ingredientId: 'ing_lettuce',
              quantityPerProduct: Quantity(
                milliUnits: 25000,
                unit: MeasurementUnit.g,
              ),
            ),
          ],
        ),
        Product(
          id: 'prod_crispy_chicken',
          name: 'Crispy Chicken',
          sellingPriceCents: 1100,
          isActive: true,
          version: 1,
          recipe: <RecipeItem>[
            RecipeItem(
              ingredientId: 'ing_bun',
              quantityPerProduct: Quantity(
                milliUnits: 1000,
                unit: MeasurementUnit.pcs,
              ),
            ),
            RecipeItem(
              ingredientId: 'ing_chicken',
              quantityPerProduct: Quantity(
                milliUnits: 1000,
                unit: MeasurementUnit.pcs,
              ),
            ),
            RecipeItem(
              ingredientId: 'ing_sauce',
              quantityPerProduct: Quantity(
                milliUnits: 20000,
                unit: MeasurementUnit.ml,
              ),
            ),
            RecipeItem(
              ingredientId: 'ing_lettuce',
              quantityPerProduct: Quantity(
                milliUnits: 25000,
                unit: MeasurementUnit.g,
              ),
            ),
          ],
        ),
        Product(
          id: 'prod_double_trouble',
          name: 'Double Trouble',
          sellingPriceCents: 1900,
          isActive: true,
          version: 1,
          recipe: <RecipeItem>[
            RecipeItem(
              ingredientId: 'ing_bun',
              quantityPerProduct: Quantity(
                milliUnits: 1000,
                unit: MeasurementUnit.pcs,
              ),
            ),
            RecipeItem(
              ingredientId: 'ing_beef',
              quantityPerProduct: Quantity(
                milliUnits: 2000,
                unit: MeasurementUnit.pcs,
              ),
            ),
            RecipeItem(
              ingredientId: 'ing_cheese',
              quantityPerProduct: Quantity(
                milliUnits: 2000,
                unit: MeasurementUnit.pcs,
              ),
            ),
            RecipeItem(
              ingredientId: 'ing_sauce',
              quantityPerProduct: Quantity(
                milliUnits: 25000,
                unit: MeasurementUnit.ml,
              ),
            ),
            RecipeItem(
              ingredientId: 'ing_lettuce',
              quantityPerProduct: Quantity(
                milliUnits: 25000,
                unit: MeasurementUnit.g,
              ),
            ),
          ],
        ),
      ]);
  }

  String _buildIngredientIdFromName(String name) {
    final String normalized = name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');

    if (normalized.isEmpty) {
      return 'ing_item';
    }
    return normalized.startsWith('ing_') ? normalized : 'ing_$normalized';
  }

  Future<Ingredient> upsertIngredient(Ingredient value) async {
    final String savedId = (value.id != null && value.id!.trim().isNotEmpty)
        ? value.id!.trim()
        : _buildIngredientIdFromName(value.name);

    final Ingredient saved = Ingredient(
      id: savedId,
      name: value.name,
      unit: value.unit,
      lowStockThreshold: value.lowStockThreshold,
      isActive: value.isActive,
    );

    if (isCloudEnabled) {
      try {
        await _db.collection('ingredients').doc(savedId).set(saved.toJson());
      } on FirebaseException catch (e) {
        throw AppError(
          code: e.code,
          message: e.message ?? 'Failed to save ingredient to Firebase.',
          retryable: true,
        );
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 160));
    }

    final int idx = _ingredients.indexWhere((Ingredient i) => i.id == savedId);
    if (idx >= 0) {
      _ingredients[idx] = saved;
    } else {
      _ingredients.insert(0, saved);
    }
    return saved;
  }

  Future<void> deleteIngredient(String targetIngredientId) async {
    final String id = targetIngredientId.trim();
    if (id.isEmpty) {
      throw const AppError(
        code: 'missing-id',
        message: 'Ingredient ID is required for delete.',
      );
    }

    if (isCloudEnabled) {
      try {
        final QuerySnapshot batchSnap = await _db
            .collection('stock_batches')
            .where('ingredientId', isEqualTo: id)
            .get();

        final WriteBatch writeBatch = _db.batch();
        writeBatch.delete(_db.collection('ingredients').doc(id));
        for (final QueryDocumentSnapshot doc in batchSnap.docs) {
          writeBatch.delete(doc.reference);
        }
        await writeBatch.commit();
      } on FirebaseException catch (e) {
        throw AppError(
          code: e.code,
          message: e.message ?? 'Failed to delete ingredient from Firebase.',
          retryable: true,
        );
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 160));
    }

    _ingredients.removeWhere((Ingredient i) => i.id == id);
    _stockBatches.removeWhere((StockBatch b) => b.ingredientId == id);
  }

  Future<StockBatch> insertStockBatch(
      StockBatch value,
      String requestId,
      ) async {
    if (_receivedRequestCache.containsKey(requestId)) {
      return _receivedRequestCache[requestId]!;
    }

    final String savedId = value.id ?? 'B-${_nextBatchNumber++}';
    final StockBatch saved = StockBatch(
      id: savedId,
      ingredientId: value.ingredientId,
      receivedQuantity: value.receivedQuantity,
      remainingQuantity: value.remainingQuantity,
      purchaseCostCents: value.purchaseCostCents,
      remainingCostCents: value.remainingCostCents,
      receivedAt: value.receivedAt,
      expiryDate: value.expiryDate,
      version: 1,
    );

    if (isCloudEnabled) {
      try {
        await _db.collection('stock_batches').doc(savedId).set(saved.toJson());
      } on FirebaseException catch (e) {
        throw AppError(
          code: e.code,
          message: e.message ?? 'Failed to save stock batch to Firebase.',
          retryable: true,
        );
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 160));
    }

    _stockBatches.insert(0, saved);
    _receivedRequestCache[requestId] = saved;
    return saved;
  }

  Future<StockBatch> updateStockBatch(StockBatch value) async {
    final String? targetId = value.id;
    if (targetId == null) {
      throw const AppError(
        code: 'missing-id',
        message: 'Batch ID is required for update.',
      );
    }

    final StockBatch saved = StockBatch(
      id: targetId,
      ingredientId: value.ingredientId,
      receivedQuantity: value.receivedQuantity,
      remainingQuantity: value.remainingQuantity,
      purchaseCostCents: value.purchaseCostCents,
      remainingCostCents: value.remainingCostCents,
      receivedAt: value.receivedAt,
      expiryDate: value.expiryDate,
      version: value.version + 1,
    );

    if (isCloudEnabled) {
      try {
        await _db.collection('stock_batches').doc(targetId).set(saved.toJson());
      } on FirebaseException catch (e) {
        throw AppError(
          code: e.code,
          message: e.message ?? 'Failed to update stock batch in Firebase.',
          retryable: true,
        );
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 160));
    }

    final int idx = _stockBatches.indexWhere(
          (StockBatch b) => b.id == targetId,
    );
    if (idx >= 0) {
      _stockBatches[idx] = saved;
    }
    return saved;
  }

  Future<void> deleteStockBatch(String batchId) async {
    final String id = batchId.trim();
    if (id.isEmpty) {
      throw const AppError(
        code: 'missing-id',
        message: 'Batch ID is required for delete.',
      );
    }

    if (isCloudEnabled) {
      try {
        await _db.collection('stock_batches').doc(id).delete();
      } on FirebaseException catch (e) {
        throw AppError(
          code: e.code,
          message: e.message ?? 'Failed to delete stock batch from Firebase.',
          retryable: true,
        );
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 160));
    }

    _stockBatches.removeWhere((StockBatch b) => b.id == id);
    _receivedRequestCache.removeWhere((_, StockBatch b) => b.id == id);
  }

  Future<Product> upsertProduct(Product value) async {
    final String savedId = (value.id != null && value.id!.trim().isNotEmpty)
        ? value.id!.trim()
        : (isCloudEnabled
        ? _db.collection('products').doc().id
        : 'prod_${DateTime.now().millisecondsSinceEpoch}');

    final Product saved = Product(
      id: savedId,
      name: value.name,
      sellingPriceCents: value.sellingPriceCents,
      recipe: value.recipe,
      isActive: value.isActive,
      version: value.version + 1,
    );

    if (isCloudEnabled) {
      try {
        await _db.collection('products').doc(savedId).set(saved.toJson());
      } on FirebaseException catch (e) {
        throw AppError(
          code: e.code,
          message: e.message ?? 'Failed to save product to Firebase.',
          retryable: true,
        );
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 160));
    }

    final int idx = _products.indexWhere((Product p) => p.id == savedId);
    if (idx >= 0) {
      _products[idx] = saved;
    } else {
      _products.add(saved);
    }
    return saved;
  }

  Future<void> deleteProduct(String id) async {
    final String targetId = id.trim();
    if (targetId.isEmpty) {
      throw const AppError(
        code: 'missing-id',
        message: 'Product ID is required for delete.',
      );
    }

    if (isCloudEnabled) {
      try {
        await _db.collection('products').doc(targetId).delete();
      } on FirebaseException catch (e) {
        throw AppError(
          code: e.code,
          message: e.message ?? 'Failed to delete product from Firebase.',
          retryable: true,
        );
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 160));
    }

    _products.removeWhere((Product p) => p.id == targetId);
  }
}