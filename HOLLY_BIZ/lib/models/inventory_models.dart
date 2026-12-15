import 'enums.dart';

// Same names, units and JSON fields as the team's inventory module.
class Quantity {
  final int milliUnits;
  final MeasurementUnit unit;

  const Quantity({required this.milliUnits, required this.unit});

  factory Quantity.fromJson(Map<String, dynamic> json) => Quantity(
    milliUnits: json['milliUnits'] as int,
    unit: MeasurementUnit.values.byName(json['unit'] as String),
  );

  Map<String, dynamic> toJson() => {
    'milliUnits': milliUnits,
    'unit': unit.name,
  };
}

class Ingredient {
  final String? id;
  final String name;
  final MeasurementUnit unit;
  final Quantity? lowStockThreshold;
  final bool isActive;

  const Ingredient({
    this.id,
    required this.name,
    required this.unit,
    this.lowStockThreshold,
    required this.isActive,
  });

  factory Ingredient.fromJson(Map<String, dynamic> json) => Ingredient(
    id: json['id'] as String?,
    name: json['name'] as String,
    unit: MeasurementUnit.values.byName(json['unit'] as String),
    lowStockThreshold: json['lowStockThreshold'] == null
        ? null
        : Quantity.fromJson(
            Map<String, dynamic>.from(json['lowStockThreshold'] as Map),
          ),
    isActive: json['isActive'] as bool? ?? true,
  );
}

class StockBatch {
  final String? id;
  final String ingredientId;
  final Quantity receivedQuantity;
  final Quantity remainingQuantity;
  final int? purchaseCostCents;
  final int? remainingCostCents;
  final DateTime receivedAt;
  final DateTime expiryDate;
  final int version;

  const StockBatch({
    this.id,
    required this.ingredientId,
    required this.receivedQuantity,
    required this.remainingQuantity,
    this.purchaseCostCents,
    this.remainingCostCents,
    required this.receivedAt,
    required this.expiryDate,
    required this.version,
  });
}
