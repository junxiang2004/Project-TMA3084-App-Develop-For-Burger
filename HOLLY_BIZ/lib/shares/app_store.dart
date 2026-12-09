import 'package:flutter/material.dart';
import 'models.dart';

class AppStore extends ChangeNotifier {
  final List<Product> products = [
    Product(
      id: 'P001',
      name: 'Holly Classic',
      sellingPriceCents: 1200,
    ),
    Product(
      id: 'P002',
      name: 'Cheesy Holly',
      sellingPriceCents: 1450,
    ),
    Product(
      id: 'P003',
      name: 'Crispy Chicken',
      sellingPriceCents: 1100,
    ),
    Product(
      id: 'P004',
      name: 'Double Trouble',
      sellingPriceCents: 1900,
    ),
  ];

  final List<BusinessEvent> events = [];
  final List<Receipt> receipts = [];

  final Map<String, int> productCosts = {
    'P001': 450,
    'P002': 600,
    'P003': 500,
    'P004': 800,
  };

  int nextReceiptNumber = 1;

  BusinessEvent? eventById(String id) {
    for (BusinessEvent event in events) {
      if (event.id == id) return event;
    }
    return null;
  }

  Product? productById(String id) {
    for (Product product in products) {
      if (product.id == id) return product;
    }
    return null;
  }

  Receipt? receiptById(String id) {
    for (Receipt receipt in receipts) {
      if (receipt.id == id) return receipt;
    }
    return null;
  }

  DateTime dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  List<BusinessEvent> get todaysEvents {
    DateTime today = dateOnly(DateTime.now());
    List<BusinessEvent> result = [];

    for (BusinessEvent event in events) {
      DateTime start = dateOnly(event.startDate);
      DateTime end = dateOnly(event.endDate);

      if (event.status == EventStatus.open &&
          !today.isBefore(start) &&
          !today.isAfter(end)) {
        result.add(event);
      }
    }

    return result;
  }

  List<Receipt> get activeReceipts {
    List<Receipt> result = [];

    for (Receipt receipt in receipts) {
      if (receipt.status == ReceiptStatus.active) {
        result.add(receipt);
      }
    }

    result.sort((a, b) => b.soldAt.compareTo(a.soldAt));
    return result;
  }

  Receipt? get latestActiveReceipt {
    List<Receipt> result = activeReceipts;
    if (result.isEmpty) return null;
    return result.first;
  }

  int get salesTodayCents {
    int total = 0;
    DateTime today = DateTime.now();

    for (Receipt receipt in receipts) {
      bool sameDay = receipt.soldAt.year == today.year &&
          receipt.soldAt.month == today.month &&
          receipt.soldAt.day == today.day;

      if (receipt.status == ReceiptStatus.active && sameDay) {
        total += receipt.totalRevenueCents();
      }
    }

    return total;
  }

  Future<void> createEvent(
      BusinessEvent event,
      String requestId,
      ) async {
    BusinessEvent newEvent = BusinessEvent(
      id: 'E$requestId',
      name: event.name,
      location: event.location,
      startDate: event.startDate,
      endDate: event.endDate,
      status: EventStatus.open,
    );

    events.add(newEvent);
    notifyListeners();
  }

  Future<void> updateEvent(BusinessEvent updatedEvent) async {
    int index = events.indexWhere(
          (event) => event.id == updatedEvent.id,
    );

    if (index == -1) {
      throw Exception('Event not found');
    }

    events[index] = updatedEvent;
    notifyListeners();
  }

  Future<void> deleteEvent(String eventId) async {
    int oldLength = events.length;

    events.removeWhere((event) => event.id == eventId);

    if (events.length == oldLength) {
      throw Exception('Event not found');
    }

    notifyListeners();
  }

  Future<Receipt> recordSale(
      String eventId,
      List<SaleItem> saleItems,
      String requestId,
      ) async {
    for (Receipt receipt in receipts) {
      if (receipt.requestId == requestId) {
        if (receipt.status == ReceiptStatus.active) {
          return receipt;
        }
        throw Exception('This sale has already been undone');
      }
    }

    BusinessEvent? event = eventById(eventId);

    if (event == null) {
      throw Exception('Event not found');
    }

    if (event.status != EventStatus.open ||
        !todaysEvents.any((item) => item.id == eventId)) {
      throw Exception('This event is not active today');
    }

    if (saleItems.isEmpty) {
      throw Exception('Please select products');
    }

    List<ReceiptLine> receiptLines = [];

    for (SaleItem saleItem in saleItems) {
      if (saleItem.quantity <= 0) {
        throw Exception('Invalid product quantity');
      }

      Product? product = productById(saleItem.productId);

      if (product == null || !product.isActive) {
        throw Exception('Product is not available');
      }

      int unitCost = productCosts[product.id] ?? 0;

      receiptLines.add(
        ReceiptLine(
          productId: product.id,
          productNameSnapshot: product.name,
          quantity: saleItem.quantity,
          unitSellingPriceCents: product.sellingPriceCents,
          lineCostCents: unitCost * saleItem.quantity,
        ),
      );
    }

    String receiptId =
        'HB-${nextReceiptNumber.toString().padLeft(4, '0')}';
    nextReceiptNumber++;

    Receipt receipt = Receipt(
      id: receiptId,
      eventId: eventId,
      requestId: requestId,
      soldAt: DateTime.now(),
      items: receiptLines,
    );

    receipts.add(receipt);
    notifyListeners();
    return receipt;
  }

  Future<void> undoSale(String receiptId) async {
    Receipt? receipt = receiptById(receiptId);

    if (receipt == null) {
      throw Exception('Receipt not found');
    }

    if (receipt.status == ReceiptStatus.voided) {
      throw Exception('Receipt has already been undone');
    }

    receipt.status = ReceiptStatus.voided;
    receipt.voidedAt = DateTime.now();

    notifyListeners();
  }
}
