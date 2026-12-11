import 'enums.dart';

class Quantity {
  final int milliUnits;
  final MeasurementUnit unit;

  const Quantity({
    required this.milliUnits,
    required this.unit,
  });

  factory Quantity.fromJson(Map<String, dynamic> json) {
    return Quantity(
      milliUnits: (json['milliUnits'] as num).toInt(),
      unit: MeasurementUnit.values.byName(json['unit'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'milliUnits': milliUnits,
      'unit': unit.name,
    };
  }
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

  factory Ingredient.fromJson(Map<String, dynamic> json) {
    return Ingredient(
      id: json['id'] as String?,
      name: json['name'] as String,
      unit: MeasurementUnit.values.byName(json['unit'] as String),
      lowStockThreshold: json['lowStockThreshold'] != null
          ? Quantity.fromJson(json['lowStockThreshold'] as Map<String, dynamic>)
          : null,
      isActive: (json['isActive'] as bool?) ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'unit': unit.name,
      'lowStockThreshold': lowStockThreshold?.toJson(),
      'isActive': isActive,
    };
  }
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

  factory StockBatch.fromJson(Map<String, dynamic> json) {
    return StockBatch(
      id: json['id'] as String?,
      ingredientId: json['ingredientId'] as String,
      receivedQuantity: Quantity.fromJson(
        json['receivedQuantity'] as Map<String, dynamic>,
      ),
      remainingQuantity: Quantity.fromJson(
        json['remainingQuantity'] as Map<String, dynamic>,
      ),
      purchaseCostCents: (json['purchaseCostCents'] as num?)?.toInt(),
      remainingCostCents: (json['remainingCostCents'] as num?)?.toInt(),
      receivedAt: DateTime.parse(json['receivedAt'] as String),
      expiryDate: DateTime.parse(json['expiryDate'] as String),
      version: (json['version'] as num?)?.toInt() ?? 1,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'ingredientId': ingredientId,
      'receivedQuantity': receivedQuantity.toJson(),
      'remainingQuantity': remainingQuantity.toJson(),
      'purchaseCostCents': purchaseCostCents,
      'remainingCostCents': remainingCostCents,
      'receivedAt': receivedAt.toIso8601String(),
      'expiryDate': expiryDate.toIso8601String(),
      'version': version,
    };
  }
}

class StockSummary {
  final String ingredientId;
  final Quantity totalQuantity;
  final Quantity usableQuantity;
  final Quantity expiredQuantity;
  final Quantity expiringQuantity;
  final bool isLowStock;

  const StockSummary({
    required this.ingredientId,
    required this.totalQuantity,
    required this.usableQuantity,
    required this.expiredQuantity,
    required this.expiringQuantity,
    required this.isLowStock,
  });
}