import 'enums.dart';
import 'inventory_models.dart';

class StockAllocation {
  final String batchId;
  final String ingredientId;
  final Quantity quantityUsed;
  final int allocatedCostCents;

  const StockAllocation({
    required this.batchId,
    required this.ingredientId,
    required this.quantityUsed,
    required this.allocatedCostCents,
  });

  factory StockAllocation.fromJson(Map<String, dynamic> json) =>
      StockAllocation(
        batchId: json['batchId'] as String,
        ingredientId: json['ingredientId'] as String,
        quantityUsed: Quantity.fromJson(
          Map<String, dynamic>.from(json['quantityUsed'] as Map),
        ),
        allocatedCostCents: json['allocatedCostCents'] as int,
      );

  Map<String, dynamic> toJson() => {
    'batchId': batchId,
    'ingredientId': ingredientId,
    'quantityUsed': quantityUsed.toJson(),
    'allocatedCostCents': allocatedCostCents,
  };
}

class ReceiptLine {
  final String productId;
  final String productNameSnapshot;
  final int quantity;
  final int unitSellingPriceCents;
  final int lineCostCents;
  final List<StockAllocation> allocations;

  ReceiptLine({
    required this.productId,
    required this.productNameSnapshot,
    required this.quantity,
    required this.unitSellingPriceCents,
    required this.lineCostCents,
    this.allocations = const [],
  });

  int lineRevenueCents() {
    return quantity * unitSellingPriceCents;
  }
}

class Receipt {
  final String id;
  final String eventId;
  final String requestId;
  final String requestHash;
  final DateTime soldAt;
  final List<ReceiptLine> items;
  ReceiptStatus status;
  DateTime? voidedAt;

  Receipt({
    required this.id,
    required this.eventId,
    required this.requestId,
    this.requestHash = '',
    required this.soldAt,
    required this.items,
    this.status = ReceiptStatus.active,
    this.voidedAt,
  });

  int totalRevenueCents() {
    int total = 0;
    for (ReceiptLine item in items) {
      total += item.lineRevenueCents();
    }
    return total;
  }

  int totalCostCents() {
    int total = 0;
    for (ReceiptLine item in items) {
      total += item.lineCostCents;
    }
    return total;
  }
}
