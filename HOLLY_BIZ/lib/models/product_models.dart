import 'inventory_models.dart';

class RecipeItem {
  final String ingredientId;
  final Quantity quantityPerProduct;

  const RecipeItem({
    required this.ingredientId,
    required this.quantityPerProduct,
  });

  factory RecipeItem.fromJson(Map<String, dynamic> json) {
    return RecipeItem(
      ingredientId: json['ingredientId'] as String,
      quantityPerProduct: Quantity.fromJson(
        json['quantityPerProduct'] as Map<String, dynamic>,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'ingredientId': ingredientId,
      'quantityPerProduct': quantityPerProduct.toJson(),
    };
  }
}

class Product {
  final String? id;
  final String name;
  final int sellingPriceCents;
  final List<RecipeItem> recipe;
  final bool isActive;
  final int version;

  const Product({
    this.id,
    required this.name,
    required this.sellingPriceCents,
    required this.recipe,
    required this.isActive,
    required this.version,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawRecipe =
        (json['recipe'] as List<dynamic>?) ?? <dynamic>[];
    return Product(
      id: json['id'] as String?,
      name: json['name'] as String,
      sellingPriceCents: (json['sellingPriceCents'] as num).toInt(),
      recipe: rawRecipe
          .map((dynamic e) => RecipeItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      isActive: (json['isActive'] as bool?) ?? true,
      version: (json['version'] as num?)?.toInt() ?? 1,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'sellingPriceCents': sellingPriceCents,
      'recipe': recipe.map((RecipeItem e) => e.toJson()).toList(),
      'isActive': isActive,
      'version': version,
    };
  }
}

class ProductCostResult {
  final String productId;
  final int? costCents;
  final int? unitProfitCents;
  final double? marginPercent;
  final List<String> missingIngredientIds;

  const ProductCostResult({
    required this.productId,
    required this.costCents,
    required this.unitProfitCents,
    required this.marginPercent,
    required this.missingIngredientIds,
  });
}
