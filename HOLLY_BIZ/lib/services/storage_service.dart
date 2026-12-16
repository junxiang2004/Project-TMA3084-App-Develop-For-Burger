import '../models/enums.dart';
import '../models/inventory_models.dart';
import '../models/product_models.dart';

class StorageService {
  final List<Ingredient> _ingredients = <Ingredient>[];
  final List<StockBatch> _stockBatches = <StockBatch>[];
  final List<Product> _products = <Product>[];
  final Map<String, StockBatch> _receivedRequestCache = <String, StockBatch>{};
  int _nextBatchNumber = 102;

  StorageService() {
    _seedInitialData();
  }

  List<Ingredient> get ingredients =>
      List<Ingredient>.unmodifiable(_ingredients);
  List<StockBatch> get stockBatches =>
      List<StockBatch>.unmodifiable(_stockBatches);
  List<Product> get products => List<Product>.unmodifiable(_products);

  void _seedInitialData() {
    final DateTime now = DateTime.now();

    _ingredients.addAll(const <Ingredient>[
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

    _stockBatches.addAll(<StockBatch>[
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
        id: 'B-101',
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

    _products.addAll(const <Product>[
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

  Future<Ingredient> upsertIngredient(Ingredient value) async {
    await Future<void>.delayed(const Duration(milliseconds: 160));
    final String savedId =
        value.id ?? 'ing_${DateTime.now().millisecondsSinceEpoch}';
    final Ingredient saved = Ingredient(
      id: savedId,
      name: value.name,
      unit: value.unit,
      lowStockThreshold: value.lowStockThreshold,
      isActive: value.isActive,
    );
    final int idx = _ingredients.indexWhere((Ingredient i) => i.id == savedId);
    if (idx >= 0) {
      _ingredients[idx] = saved;
    } else {
      _ingredients.insert(0, saved);
    }
    return saved;
  }

  Future<StockBatch> insertStockBatch(
    StockBatch value,
    String requestId,
  ) async {
    if (_receivedRequestCache.containsKey(requestId)) {
      return _receivedRequestCache[requestId]!;
    }
    await Future<void>.delayed(const Duration(milliseconds: 160));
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
    _stockBatches.insert(0, saved);
    _receivedRequestCache[requestId] = saved;
    return saved;
  }

  Future<StockBatch> updateStockBatch(StockBatch value) async {
    await Future<void>.delayed(const Duration(milliseconds: 160));
    final StockBatch saved = StockBatch(
      id: value.id,
      ingredientId: value.ingredientId,
      receivedQuantity: value.receivedQuantity,
      remainingQuantity: value.remainingQuantity,
      purchaseCostCents: value.purchaseCostCents,
      remainingCostCents: value.remainingCostCents,
      receivedAt: value.receivedAt,
      expiryDate: value.expiryDate,
      version: value.version + 1,
    );
    final int idx = _stockBatches.indexWhere(
      (StockBatch b) => b.id == value.id,
    );
    if (idx >= 0) {
      _stockBatches[idx] = saved;
    }
    return saved;
  }

  Future<Product> upsertProduct(Product value) async {
    await Future<void>.delayed(const Duration(milliseconds: 160));
    final String savedId =
        value.id ?? 'prod_${DateTime.now().millisecondsSinceEpoch}';
    final Product saved = Product(
      id: savedId,
      name: value.name,
      sellingPriceCents: value.sellingPriceCents,
      recipe: value.recipe,
      isActive: value.isActive,
      version: value.version + 1,
    );
    final int idx = _products.indexWhere((Product p) => p.id == savedId);
    if (idx >= 0) {
      _products[idx] = saved;
    } else {
      _products.add(saved);
    }
    return saved;
  }
}
