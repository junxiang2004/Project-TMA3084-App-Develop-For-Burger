import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/product.dart';
import '../models/receipt.dart';
import '../models/sale_item.dart';
import '../../models/enums.dart';

class SalesService {
  SalesService({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;
  CollectionReference<Map<String, dynamic>> get products =>
      _db.collection('products');
  CollectionReference<Map<String, dynamic>> get receipts =>
      _db.collection('receipts');
  String newRequestId() => receipts.doc().id;

  Stream<List<Product>> getProducts() => products.snapshots().map(
    (snapshot) => snapshot.docs.map((doc) {
      final data = doc.data();
      return Product(
        id: doc.id,
        name: data['name'] as String? ?? '',
        sellingPriceCents: (data['sellingPriceCents'] as num?)?.toInt() ?? 0,
        isActive: data['isActive'] as bool? ?? true,
      );
    }).toList(),
  );

  Stream<Map<String, int>> getProductCosts() => products.snapshots().map(
    (snapshot) => {
      for (final doc in snapshot.docs)
        if (doc.data()['costPriceCents'] is int &&
            (doc.data()['costPriceCents'] as int) >= 0)
          doc.id: doc.data()['costPriceCents'] as int,
    },
  );

  Stream<List<Receipt>> getReceipts() => receipts.snapshots().map((snapshot) {
    final result = snapshot.docs
        .map((doc) => receiptFromMap(doc.id, doc.data()))
        .toList();
    result.sort((a, b) => b.soldAt.compareTo(a.soldAt));
    return result;
  });

  DateTime readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    throw const FormatException('Receipt date is missing or invalid.');
  }

  Receipt receiptFromMap(String id, Map<String, dynamic> data) {
    final status = (data['status'] ?? 'active').toString().toLowerCase();
    if (status != 'active' && status != 'voided') {
      throw FormatException('Invalid status on receipt $id.');
    }
    final items = (data['items'] as List<dynamic>? ?? []).map((saved) {
      final item = Map<String, dynamic>.from(saved as Map);
      return ReceiptLine(
        productId: item['productId'] ?? '',
        productNameSnapshot: item['productNameSnapshot'] ?? '',
        quantity: (item['quantity'] as num?)?.toInt() ?? 0,
        unitSellingPriceCents:
            (item['unitSellingPriceCents'] as num?)?.toInt() ?? 0,
        lineCostCents: (item['lineCostCents'] as num?)?.toInt() ?? 0,
      );
    }).toList();
    return Receipt(
      id: id,
      eventId: data['eventId'] ?? '',
      requestId: data['requestId'] ?? '',
      soldAt: readDate(data['soldAt']),
      items: items,
      status: status == 'voided' ? ReceiptStatus.voided : ReceiptStatus.active,
      voidedAt: data['voidedAt'] == null ? null : readDate(data['voidedAt']),
    );
  }

  Map<String, dynamic> receiptToMap(Receipt receipt) => {
    'eventId': receipt.eventId,
    'requestId': receipt.requestId,
    'soldAt': Timestamp.fromDate(receipt.soldAt),
    'status': receipt.status == ReceiptStatus.voided ? 'voided' : 'active',
    'voidedAt': receipt.voidedAt == null
        ? null
        : Timestamp.fromDate(receipt.voidedAt!),
    'items': receipt.items
        .map(
          (item) => {
            'productId': item.productId,
            'productNameSnapshot': item.productNameSnapshot,
            'quantity': item.quantity,
            'unitSellingPriceCents': item.unitSellingPriceCents,
            'lineCostCents': item.lineCostCents,
          },
        )
        .toList(),
  };

  Future<Receipt?> findReceiptByRequestId(String requestId) async {
    final snapshot = await receipts
        .where('requestId', isEqualTo: requestId)
        .limit(1)
        .get();
    return snapshot.docs.isEmpty
        ? null
        : receiptFromMap(snapshot.docs.first.id, snapshot.docs.first.data());
  }

  Future<Receipt?> getReceipt(String receiptId) async {
    final doc = await receipts.doc(receiptId).get();
    return doc.exists ? receiptFromMap(doc.id, doc.data()!) : null;
  }

  Future<Receipt> recordSale(
    String eventId,
    List<SaleItem> items,
    String requestId, {
    Map<String, int>? expectedPrices,
  }) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(requestId)) {
      throw Exception('Invalid sale request ID.');
    }
    if (items.isEmpty ||
        items.any((item) => item.quantity <= 0) ||
        items.map((item) => item.productId).toSet().length != items.length) {
      throw Exception('Select valid products and quantities.');
    }
    Receipt checkExisting(Receipt receipt) {
      if (receipt.status == ReceiptStatus.voided) {
        throw Exception('This sale has already been undone.');
      }
      if (receipt.eventId != eventId ||
          receipt.items.length != items.length ||
          items.any(
            (item) => !receipt.items.any(
              (saved) =>
                  saved.productId == item.productId &&
                  saved.quantity == item.quantity,
            ),
          )) {
        throw Exception(
          'This request already belongs to another sale. Start a new sale.',
        );
      }
      return receipt;
    }

    // Compatibility with receipts saved before deterministic IDs were introduced.
    final legacy = await findReceiptByRequestId(requestId);
    if (legacy != null) return checkExisting(legacy);
    final receiptRef = receipts.doc('HB-$requestId');
    final eventRef = _db.collection('events').doc(eventId);
    return _db.runTransaction((transaction) async {
      final existing = await transaction.get(receiptRef);
      if (existing.exists) {
        return checkExisting(receiptFromMap(existing.id, existing.data()!));
      }
      final event = await transaction.get(eventRef);
      final data = event.data();
      if (data == null) throw Exception('Event not found.');
      final now = DateTime.now();
      DateTime day(DateTime date) => DateTime(date.year, date.month, date.day);
      if ((data['status'] ?? 'Open').toString().toLowerCase() != 'open' ||
          day(now).isBefore(day(readDate(data['startDate']))) ||
          day(now).isAfter(day(readDate(data['endDate'])))) {
        throw Exception('Event is not active today.');
      }
      final lines = <ReceiptLine>[];
      for (final item in items) {
        final product = (await transaction.get(products.doc(item.productId)))
            .data();
        if (product == null || product['isActive'] == false) {
          throw Exception('Product is unavailable.');
        }
        final price = product['sellingPriceCents'];
        final cost = product['costPriceCents'];
        if (price is! int || price <= 0) {
          throw Exception('Product price is missing or invalid.');
        }
        if (cost is! int || cost < 0) {
          throw Exception(
            'Product cost is missing. Complete product costing before selling.',
          );
        }
        if (expectedPrices != null && expectedPrices[item.productId] != price) {
          throw Exception(
            'A product price changed. Review the updated total before saving again.',
          );
        }
        final name = product['name'];
        if (name is! String || name.trim().isEmpty) {
          throw Exception('Product name is missing.');
        }
        lines.add(
          ReceiptLine(
            productId: item.productId,
            productNameSnapshot: name,
            quantity: item.quantity,
            unitSellingPriceCents: price,
            lineCostCents: cost * item.quantity,
          ),
        );
      }
      final receipt = Receipt(
        id: receiptRef.id,
        eventId: eventId,
        requestId: requestId,
        soldAt: now,
        items: lines,
      );
      transaction.set(receiptRef, receiptToMap(receipt));
      // Deletion checks this marker in a transaction to avoid racing a new sale.
      if (data['hasReceipts'] != true) {
        transaction.update(eventRef, {'hasReceipts': true});
      }
      return receipt;
    });
  }

  Future<Receipt> undoReceipt(String receiptId, DateTime voidedAt) =>
      _db.runTransaction((transaction) async {
        final ref = receipts.doc(receiptId);
        final saved = await transaction.get(ref);
        if (!saved.exists) throw Exception('Receipt not found.');
        final old = receiptFromMap(saved.id, saved.data()!);
        if (old.status == ReceiptStatus.voided) return old;
        final event = await transaction.get(
          _db.collection('events').doc(old.eventId),
        );
        final eventData = event.data();
        if (eventData == null) throw Exception('Event not found.');
        if (eventData['status']?.toString().toLowerCase() != 'open') {
          throw Exception(
            'This event is closed. Its receipts cannot be undone.',
          );
        }
        transaction.update(ref, {
          'status': 'voided',
          'voidedAt': Timestamp.fromDate(voidedAt),
        });
        return Receipt(
          id: old.id,
          eventId: old.eventId,
          requestId: old.requestId,
          soldAt: old.soldAt,
          items: old.items,
          status: ReceiptStatus.voided,
          voidedAt: voidedAt,
        );
      });
}
