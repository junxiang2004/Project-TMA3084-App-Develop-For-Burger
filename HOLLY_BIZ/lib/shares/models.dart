enum EventStatus { open, closed }

enum ReceiptStatus { active, voided }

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

class SaleItem {
  final String productId;
  final int quantity;

  SaleItem({
    required this.productId,
    required this.quantity,
  });
}

class ReceiptLine {
  final String productId;
  final String productNameSnapshot;
  final int quantity;
  final int unitSellingPriceCents;
  final int lineCostCents;

  ReceiptLine({
    required this.productId,
    required this.productNameSnapshot,
    required this.quantity,
    required this.unitSellingPriceCents,
    required this.lineCostCents,
  });

  int lineRevenueCents() {
    return quantity * unitSellingPriceCents;
  }
}

class Receipt {
  final String id;
  final String eventId;
  final String requestId;
  final DateTime soldAt;
  final List<ReceiptLine> items;
  ReceiptStatus status;
  DateTime? voidedAt;

  Receipt({
    required this.id,
    required this.eventId,
    required this.requestId,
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

class BusinessEvent {
  String? id;
  String name;
  String? location;
  DateTime startDate;
  DateTime endDate;
  EventStatus status;
  DateTime? closedAt;

  BusinessEvent({
    this.id,
    required this.name,
    this.location,
    required this.startDate,
    required this.endDate,
    this.status = EventStatus.open,
    this.closedAt,
  });
}
