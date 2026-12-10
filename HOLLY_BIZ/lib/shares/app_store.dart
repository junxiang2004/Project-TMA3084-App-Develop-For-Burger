import 'dart:async';

import 'package:flutter/material.dart';

import '../services/business_event_services.dart';
import '../services/sales_service.dart';
import 'models.dart';

class AppStore extends ChangeNotifier {
  AppStore({BusinessEventService? eventService, SalesService? salesService})
    : eventService = eventService ?? BusinessEventService(),
      salesService = salesService ?? SalesService() {
    startFirebase();
  }

  final BusinessEventService eventService;
  final SalesService salesService;

  final List<Product> products = [];
  final Map<String, int> productCosts = {};
  final List<BusinessEvent> events = [];
  final List<Receipt> receipts = [];

  bool isLoading = true;
  String? loadError;

  StreamSubscription<List<BusinessEvent>>? eventSubscription;
  StreamSubscription<List<Product>>? productSubscription;
  StreamSubscription<Map<String, int>>? costSubscription;
  StreamSubscription<List<Receipt>>? receiptSubscription;

  final List<Product> defaultProducts = [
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

  final Map<String, int> defaultProductCosts = {
    'P001': 450,
    'P002': 600,
    'P003': 500,
    'P004': 800,
  };

  Future<void> startFirebase() async {
    try {
      await salesService.addDefaultProductsIfMissing(
        defaultProducts,
        defaultProductCosts,
      );

      eventSubscription = eventService.getEvents().listen((data) {
        events
          ..clear()
          ..addAll(data);

        finishLoading();
      }, onError: (error) => handleError(error));

      productSubscription = salesService.getProducts().listen((data) {
        products
          ..clear()
          ..addAll(data);

        finishLoading();
      }, onError: (error) => handleError(error));

      costSubscription = salesService.getProductCosts().listen((data) {
        productCosts
          ..clear()
          ..addAll(data);

        notifyListeners();
      }, onError: (error) => handleError(error));

      receiptSubscription = salesService.getReceipts().listen((data) {
        receipts
          ..clear()
          ..addAll(data);

        finishLoading();
      }, onError: (error) => handleError(error));
    } catch (e) {
      handleError(e);
    }
  }

  void finishLoading() {
    isLoading = false;
    loadError = null;
    notifyListeners();
  }

  void handleError(Object error) {
    isLoading = false;
    loadError = error.toString();

    debugPrint('Firebase error: $error');

    notifyListeners();
  }

  BusinessEvent? eventById(String id) {
    try {
      return events.firstWhere((event) => event.id == id);
    } catch (_) {
      return null;
    }
  }

  Product? productById(String id) {
    try {
      return products.firstWhere((product) => product.id == id);
    } catch (_) {
      return null;
    }
  }

  Receipt? receiptById(String id) {
    try {
      return receipts.firstWhere((receipt) => receipt.id == id);
    } catch (_) {
      return null;
    }
  }

  DateTime dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  bool isSameDay(DateTime first, DateTime second) {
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
      if (receipt.status == ReceiptStatus.active &&
          isSameDay(receipt.soldAt, today)) {
        total += receipt.totalRevenueCents();
      }
    }

    return total;
  }

  void addOrUpdateEvent(BusinessEvent event) {
    int index = events.indexWhere((item) => item.id == event.id);

    if (index == -1) {
      events.add(event);
    } else {
      events[index] = event;
    }
  }

  Future<void> createEvent(BusinessEvent event, String requestId) async {
    await eventService.addEvent(event);

    addOrUpdateEvent(event);

    notifyListeners();
  }

  Future<void> updateEvent(BusinessEvent value) async {
    await eventService.updateEvent(value);

    addOrUpdateEvent(value);

    notifyListeners();
  }

  Future<void> deleteEvent(String eventId) async {
    await eventService.deleteEvent(eventId);

    events.removeWhere((event) => event.id == eventId);

    notifyListeners();
  }

  Future<Receipt> recordSale(
    String eventId,
    List<SaleItem> items,
    String requestId,
  ) async {
    Receipt? existing = await salesService.findReceiptByRequestId(requestId);

    if (existing != null) {
      if (existing.status == ReceiptStatus.active) {
        addOrUpdateReceipt(existing);
        return existing;
      }

      throw Exception('This sale has already been undone.');
    }

    BusinessEvent? event = eventById(eventId);

    if (event == null) {
      throw Exception('Event not found.');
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

    String receiptId = 'HB-${DateTime.now().microsecondsSinceEpoch}';

    Receipt newReceipt = Receipt(
      id: receiptId,
      eventId: eventId,
      requestId: requestId,
      soldAt: DateTime.now(),
      status: ReceiptStatus.active,
      items: receiptLines,
    );

    await salesService.addReceipt(newReceipt);

    addOrUpdateReceipt(newReceipt);

    notifyListeners();

    return newReceipt;
  }

  void addOrUpdateReceipt(Receipt receipt) {
    int index = receipts.indexWhere((item) => item.id == receipt.id);

    if (index == -1) {
      receipts.add(receipt);
    } else {
      receipts[index] = receipt;
    }
  }

  Future<void> undoSale(String receiptId) async {
    Receipt? oldReceipt = receiptById(receiptId);

    oldReceipt ??= await salesService.getReceipt(receiptId);

    if (oldReceipt == null) {
      throw Exception('Receipt not found.');
    }

    if (oldReceipt.status == ReceiptStatus.voided) {
      throw Exception('Receipt has already been undone.');
    }

    DateTime undoTime = DateTime.now();

    await salesService.undoReceipt(receiptId, undoTime);

    Receipt updatedReceipt = Receipt(
      id: oldReceipt.id,
      eventId: oldReceipt.eventId,
      requestId: oldReceipt.requestId,
      soldAt: oldReceipt.soldAt,
      status: ReceiptStatus.voided,
      voidedAt: undoTime,
      items: oldReceipt.items,
    );

    addOrUpdateReceipt(updatedReceipt);

    notifyListeners();
  }

  @override
  void dispose() {
    eventSubscription?.cancel();
    productSubscription?.cancel();
    costSubscription?.cancel();
    receiptSubscription?.cancel();

    super.dispose();
  }
}
