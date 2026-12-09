
import 'package:flutter/material.dart';
import 'models.dart';

class AppStore extends ChangeNotifier {
  final List<Product> products = [
    Product(
      id: 'P001',
      name: 'Holly Classic',
      sellingPriceCents: 1200,
      isActive: true,
    ),
    Product(
      id: 'P002',
      name: 'Cheesy Holly',
      sellingPriceCents: 1450,
      isActive: true,
    ),
    Product(
      id: 'P003',
      name: 'Crispy Chicken',
      sellingPriceCents: 1100,
      isActive: true,
    ),
    Product(
      id: 'P004',
      name: 'Double Trouble',
      sellingPriceCents: 1900,
      isActive: true,
    ),
  ];

  final Map<String, int> productCosts = {
    'P001': 450,
    'P002': 600,
    'P003': 500,
    'P004': 800,
  };

  final List<BusinessEvent> events = [
    BusinessEvent(
      id: 'E001',
      name: 'Kuching Weekend Market',
      location: 'Kuching',
      startDate: DateTime(2026, 11, 14),
      endDate: DateTime(2026, 11, 16),
      status: EventStatus.open,
    ),
    BusinessEvent(
      id: 'E002',
      name: 'Samarahan Food Fair',
      location: 'Samarahan',
      startDate: DateTime(2026, 11, 7),
      endDate: DateTime(2026, 11, 9),
      status: EventStatus.closed,
    ),
  ];

  final List<Receipt> receipts = [];

  int _nextReceiptNumber = 175;

  AppStore() {
    _addDemoReceipts();
  }

  void _addDemoReceipts() {
    receipts.addAll([
      Receipt(
        id: 'HB-0174',
        eventId: 'E001',
        requestId: 'DEMO-0174',
        soldAt: DateTime(2026, 11, 15, 12, 30),
        status: ReceiptStatus.active,
        items: [
          ReceiptLine(
            productId: 'P001',
            productNameSnapshot: 'Holly Classic',
            quantity: 2,
            unitSellingPriceCents: 1200,
            lineCostCents: 900,
          ),
          ReceiptLine(
            productId: 'P002',
            productNameSnapshot: 'Cheesy Holly',
            quantity: 1,
            unitSellingPriceCents: 1450,
            lineCostCents: 600,
          ),
          ReceiptLine(
            productId: 'P003',
            productNameSnapshot: 'Crispy Chicken',
            quantity: 1,
            unitSellingPriceCents: 1100,
            lineCostCents: 500,
          ),
        ],
      ),
      Receipt(
        id: 'HB-0173',
        eventId: 'E002',
        requestId: 'DEMO-0173',
        soldAt: DateTime(2026, 11, 8, 14, 20),
        status: ReceiptStatus.active,
        items: [
          ReceiptLine(
            productId: 'P002',
            productNameSnapshot: 'Cheesy Holly',
            quantity: 2,
            unitSellingPriceCents: 1450,
            lineCostCents: 1200,
          ),
        ],
      ),
    ]);
  }

  BusinessEvent? eventById(String id) {
    try {
      return events.firstWhere(
            (event) => event.id == id,
      );
    } catch (_) {
      return null;
    }
  }

  Product? productById(String id) {
    try {
      return products.firstWhere(
            (product) => product.id == id,
      );
    } catch (_) {
      return null;
    }
  }

  Receipt? receiptById(String id) {
    try {
      return receipts.firstWhere(
            (receipt) => receipt.id == id,
      );
    } catch (_) {
      return null;
    }
  }

  DateTime dateOnly(DateTime date) {
    return DateTime(
      date.year,
      date.month,
      date.day,
    );
  }

  bool _isSameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  List<BusinessEvent> eventsForDate(DateTime date) {
    DateTime selectedDate = dateOnly(date);

    return events.where((event) {
      return event.status == EventStatus.open &&
          !selectedDate.isBefore(dateOnly(event.startDate)) &&
          !selectedDate.isAfter(dateOnly(event.endDate));
    }).toList();
  }

  List<BusinessEvent> get todaysEvents {
    return eventsForDate(DateTime.now());
  }

  List<Receipt> get activeReceipts {
    List<Receipt> result = receipts.where((receipt) {
      return receipt.status == ReceiptStatus.active;
    }).toList();

    result.sort(
          (a, b) => b.soldAt.compareTo(a.soldAt),
    );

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
      if (receipt.status == ReceiptStatus.active &&
          _isSameDay(receipt.soldAt, today)) {
        total += receipt.totalRevenueCents();
      }
    }

    return total;
  }

  Future<void> createEvent(
      BusinessEvent event,
      String requestId,
      ) async {
    String eventId = 'E$requestId';

    BusinessEvent newEvent = BusinessEvent(
      id: eventId,
      name: event.name,
      location: event.location,
      startDate: event.startDate,
      endDate: event.endDate,
      status: EventStatus.open,
    );

    events.add(newEvent);

    notifyListeners();
  }

  Future<void> updateEvent(BusinessEvent value) async {
    int index = events.indexWhere(
          (event) => event.id == value.id,
    );

    if (index == -1) {
      throw Exception('Event not found');
    }

    events[index] = value;

    notifyListeners();
  }

  Future<void> deleteEvent(String eventId) async {
    int oldLength = events.length;

    events.removeWhere(
          (event) => event.id == eventId,
    );

    if (events.length == oldLength) {
      throw Exception('Event not found');
    }

    notifyListeners();
  }

  Future<Receipt> recordSale(
      String eventId,
      List<SaleItem> items,
      String requestId,
      ) async {
    for (Receipt receipt in receipts) {
      if (receipt.requestId == requestId) {
        if (receipt.status == ReceiptStatus.active) {
          return receipt;
        }

        throw Exception('This sale has already been undone.');
      }
    }

    BusinessEvent? event = eventById(eventId);

    if (event == null) {
      throw Exception('Event not found');
    }

    if (!todaysEvents.any((item) => item.id == eventId)) {
      throw Exception('Event is not active today.');
    }

    if (items.isEmpty) {
      throw Exception('Please select products.');
    }

    List<ReceiptLine> receiptLines = [];

    for (SaleItem item in items) {
      if (item.quantity <= 0) {
        throw Exception('Invalid product quantity.');
      }

      Product? product = productById(item.productId);

      if (product == null || !product.isActive) {
        throw Exception('Product is unavailable.');
      }

      int unitCost = productCosts[product.id] ?? 0;

      receiptLines.add(
        ReceiptLine(
          productId: product.id,
          productNameSnapshot: product.name,
          quantity: item.quantity,
          unitSellingPriceCents: product.sellingPriceCents,
          lineCostCents: unitCost * item.quantity,
        ),
      );
    }

    String receiptId =
        'HB-${_nextReceiptNumber.toString().padLeft(4, '0')}';

    _nextReceiptNumber++;

    Receipt newReceipt = Receipt(
      id: receiptId,
      eventId: eventId,
      requestId: requestId,
      soldAt: DateTime.now(),
      status: ReceiptStatus.active,
      items: receiptLines,
    );

    receipts.add(newReceipt);

    notifyListeners();

    return newReceipt;
  }

  Future<void> undoSale(String receiptId) async {
    int index = receipts.indexWhere(
          (receipt) => receipt.id == receiptId,
    );

    if (index == -1) {
      throw Exception('Receipt not found.');
    }

    Receipt oldReceipt = receipts[index];

    if (oldReceipt.status == ReceiptStatus.voided) {
      throw Exception('Receipt has already been undone.');
    }

    Receipt updatedReceipt = Receipt(
      id: oldReceipt.id,
      eventId: oldReceipt.eventId,
      requestId: oldReceipt.requestId,
      soldAt: oldReceipt.soldAt,
      status: ReceiptStatus.voided,
      voidedAt: DateTime.now(),
      items: oldReceipt.items,
    );

    receipts[index] = updatedReceipt;

    notifyListeners();
  }
}
