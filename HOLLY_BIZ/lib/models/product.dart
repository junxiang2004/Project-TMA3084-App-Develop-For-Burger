class Product {
  final String id;
  final String name;
  final int sellingPriceCents;
  bool isActive;

  Product({
    required this.id,
    required this.name,
    required this.sellingPriceCents,
    this.isActive = true,
  });
}
