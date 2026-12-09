
enum EventStatus {
  open,
  closed
}

enum EntryType {
  additionalIncome,
  operatingExpense
}

enum ReceiptStatus {
  active,
  voided
}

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
  final int expectedProductVersion;

  SaleItem({
    required this.productId,
    required this.quantity,
    this.expectedProductVersion = 1,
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

  ReceiptStatus status;
  DateTime? voidedAt;

  final List<ReceiptLine> items;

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

    for (var item in items) {
      total += item.lineRevenueCents();
    }

    return total;
  }

  int totalCostCents() {
    int total = 0;

    for (var item in items) {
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

class FinancialEntry {
  String? id;
  final String eventId;
  final String? requestId;
  final EntryType type;
  final String label;
  final String category;
  final int amountCents;
  final DateTime occurredAt;

  FinancialEntry({
    this.id,
    required this.eventId,
    this.requestId,
    required this.type,
    required this.label,
    this.category = 'Other',
    required this.amountCents,
    required this.occurredAt,
  });
}

class FinancialSummary {
  final int salesRevenueCents;
  final int additionalIncomeCents;
  final int operatingExpenseCents;
  final int cogsCents;
  final int receiptCount;

  FinancialSummary({
    required this.salesRevenueCents,
    required this.additionalIncomeCents,
    required this.operatingExpenseCents,
    required this.cogsCents,
    required this.receiptCount,
  });

  int totalIncomeCents() {
    return salesRevenueCents + additionalIncomeCents;
  }

  int profitCents() {
    return totalIncomeCents() -
        operatingExpenseCents -
        cogsCents;
  }
}

class EventComparison {
  final FinancialSummary first;
  final FinancialSummary second;

  EventComparison({
    required this.first,
    required this.second,
  });

  int incomeDifferenceCents() {
    return first.totalIncomeCents() -
        second.totalIncomeCents();
  }

  int profitDifferenceCents() {
    return first.profitCents() -
        second.profitCents();
  }
}
