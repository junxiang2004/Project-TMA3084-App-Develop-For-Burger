import 'dart:async';

import 'package:flutter/foundation.dart';

import 'business_event_service.dart';
import 'sales_service.dart';
import 'financial_entry_service.dart';
import 'financial_summary_service.dart';
import '../models/business_event.dart';
import '../models/enums.dart';
import '../models/product.dart';
import '../models/receipt.dart';
import '../models/sale_item.dart';

class AppStore extends ChangeNotifier {
  AppStore({
    BusinessEventService? eventService,
    SalesService? salesService,
    FinancialEntryService? entryService,
    FinancialSummaryService? summaryService,
  }) : eventService = eventService ?? BusinessEventService(),
       salesService = salesService ?? SalesService(),
       entryService = entryService ?? FinancialEntryService(),
       summaryService = summaryService ?? FinancialSummaryService() {
    startFirebase();
  }

  final BusinessEventService eventService;
  final SalesService salesService;
  final FinancialEntryService entryService;
  final FinancialSummaryService summaryService;

  final List<Product> products = [];
  final List<BusinessEvent> events = [];
  final List<Receipt> receipts = [];

  bool isLoading = true;
  String? loadError;

  StreamSubscription<List<BusinessEvent>>? eventSubscription;
  StreamSubscription<List<Product>>? productSubscription;
  StreamSubscription<List<Receipt>>? receiptSubscription;

  final Set<String> _loaded = {};
  final Map<String, String> _loadErrors = {};
  bool _disposed = false;
  bool _starting = false;

  Future<void> startFirebase() async {
    if (_starting || _disposed) return;
    _starting = true;
    try {
      await Future.wait([
        if (eventSubscription != null) eventSubscription!.cancel(),
        if (productSubscription != null) productSubscription!.cancel(),
        if (receiptSubscription != null) receiptSubscription!.cancel(),
      ]);
      if (_disposed) return;
      _loaded.clear();
      _loadErrors.clear();
      isLoading = true;
      loadError = null;
      notifyListeners();
      eventSubscription = eventService.getEvents().listen((data) {
        events
          ..clear()
          ..addAll(data);
        finishLoading('events');
      }, onError: (Object error) => handleError('events', error));
      productSubscription = salesService.getProducts().listen((data) {
        products
          ..clear()
          ..addAll(data);
        finishLoading('products');
      }, onError: (Object error) => handleError('products', error));
      receiptSubscription = salesService.getReceipts().listen((data) {
        receipts
          ..clear()
          ..addAll(data);
        finishLoading('receipts');
      }, onError: (Object error) => handleError('receipts', error));
    } catch (error) {
      handleError('connection', error);
    } finally {
      _starting = false;
    }
  }

  void finishLoading(String source) {
    _loaded.add(source);
    _loadErrors.remove(source);
    updateLoading();
  }

  void handleError(String source, Object error) {
    _loadErrors[source] = 'Could not load $source: $error';
    updateLoading();
  }

  void updateLoading() {
    if (_disposed) return;
    loadError = _loadErrors.isEmpty ? null : _loadErrors.values.first;
    isLoading = _loaded.length < 3 && _loadErrors.isEmpty;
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

  Future<BusinessEvent> createEvent(
    BusinessEvent event,
    String requestId,
  ) async {
    final saved = await eventService.addEvent(event, requestId: requestId);

    addOrUpdateEvent(saved);

    notifyListeners();
    return saved;
  }

  Future<BusinessEvent> updateEvent(BusinessEvent value) async {
    final saved = await eventService.updateEvent(value);

    addOrUpdateEvent(saved);

    notifyListeners();
    return saved;
  }

  Future<void> deleteEvent(String eventId) async {
    await eventService.deleteEvent(eventId);

    events.removeWhere((event) => event.id == eventId);

    notifyListeners();
  }

  Future<BusinessEvent> closeEvent(String eventId) async {
    final saved = await eventService.closeEvent(eventId);
    addOrUpdateEvent(saved);
    if (!_disposed) notifyListeners();
    return saved;
  }

  Future<Receipt> recordSale(
    String eventId,
    List<SaleItem> items,
    String requestId,
  ) async {
    final saved = await salesService.recordSale(
      eventId,
      items,
      requestId,
      expectedPrices: {
        for (final product in products)
          if (product.id != null) product.id!: product.sellingPriceCents,
      },
    );
    addOrUpdateReceipt(saved);
    notifyListeners();
    return saved;
  }

  void addOrUpdateReceipt(Receipt receipt) {
    int index = receipts.indexWhere((item) => item.id == receipt.id);

    if (index == -1) {
      receipts.add(receipt);
    } else {
      receipts[index] = receipt;
    }
  }

  Future<Receipt> undoSale(String receiptId) async {
    final saved = await salesService.undoReceipt(receiptId, DateTime.now());
    addOrUpdateReceipt(saved);
    notifyListeners();
    return saved;
  }

  @override
  void dispose() {
    _disposed = true;
    eventSubscription?.cancel();
    productSubscription?.cancel();
    receiptSubscription?.cancel();

    super.dispose();
  }
}
