import 'inventory_models.dart';

class RecipeItem {
  final String ingredientId;
  final Quantity quantityPerProduct;

  const RecipeItem({
    required this.ingredientId,
    required this.quantityPerProduct,
  });

  factory RecipeItem.fromJson(Map<String, dynamic> json) => RecipeItem(
    ingredientId: json['ingredientId'] as String,
    quantityPerProduct: Quantity.fromJson(
      Map<String, dynamic>.from(json['quantityPerProduct'] as Map),
    ),
  );

  Map<String, dynamic> toJson() => {
    'ingredientId': ingredientId,
    'quantityPerProduct': quantityPerProduct.toJson(),
  };
}

class Product {
  final String? id;
  final String name;
  final int sellingPriceCents;
  final List<RecipeItem> recipe;
  final bool isActive;
  final int version;

  Product({
    this.id,
    required this.name,
    required this.sellingPriceCents,
    required this.recipe,
    required this.isActive,
    required this.version,
  });

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: json['id'] as String?,
    name: json['name'] as String,
    sellingPriceCents: json['sellingPriceCents'] as int,
    recipe: (json['recipe'] as List? ?? [])
        .map(
          (item) => RecipeItem.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList(),
    isActive: json['isActive'] as bool? ?? true,
    version: json['version'] as int? ?? 1,
  );
}
