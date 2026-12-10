import 'package:cloud_firestore/cloud_firestore.dart';
import '../shares/models.dart';

class SalesService {
  SalesService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get products {
    return _db.collection('products');
  }

  CollectionReference<Map<String, dynamic>> get receipts {
    return _db.collection('receipts');
  }

  Future<void> addDefaultProductsIfMissing(
      List<Product> defaultProducts,
      Map<String, int> productCosts,
      ) async {
    for (Product product in defaultProducts) {
      final doc = await products.doc(product.id).get();

      if (!doc.exists) {
        await products.doc(product.id).set({
          'name': product.name,
          'sellingPriceCents': product.sellingPriceCents,
          'costPriceCents': productCosts[product.id] ?? 0,
          'isActive': product.isActive,
        });
      }
    }
  }

  Stream<List<Product>> getProducts() {
    return products.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();

        return Product(
          id: doc.id,
          name: data['name'] ?? '',
          sellingPriceCents:
          (data['sellingPriceCents'] as num?)?.toInt() ?? 0,
          isActive: data['isActive'] ?? true,
        );
      }).toList();
    });
  }

  Stream<Map<String, int>> getProductCosts() {
    return products.snapshots().map((snapshot) {
      final costs = <String, int>{};

      for (final doc in snapshot.docs) {
        costs[doc.id] =
            (doc.data()['costPriceCents'] as num?)?.toInt() ?? 0;
      }

      return costs;
    });
  }

  Stream<List<Receipt>> getReceipts() {
    return receipts.snapshots().map((snapshot) {
      final result = snapshot.docs.map((doc) {
        return receiptFromMap(doc.id, doc.data());
      }).toList();

      result.sort(
            (a, b) => b.soldAt.compareTo(a.soldAt),
      );

      return result;
    });
  }

  Receipt receiptFromMap(
      String id,
      Map<String, dynamic> data,
      ) {
    final savedItems = data['items'] as List<dynamic>? ?? [];

    final items = savedItems.map((savedItem) {
      final item = Map<String, dynamic>.from(savedItem as Map);

      return ReceiptLine(
        productId: item['productId'] ?? '',
        productNameSnapshot:
        item['productNameSnapshot'] ?? '',
        quantity: (item['quantity'] as num?)?.toInt() ?? 0,
        unitSellingPriceCents:
        (item['unitSellingPriceCents'] as num?)?.toInt() ?? 0,
        lineCostCents:
        (item['lineCostCents'] as num?)?.toInt() ?? 0,
      );
    }).toList();

    return Receipt(
      id: id,
      eventId: data['eventId'] ?? '',
      requestId: data['requestId'] ?? '',
      soldAt: readDate(data['soldAt']),
      status: (data['status'] ?? 'active')
          .toString()
          .toLowerCase() == 'voided'
          ? ReceiptStatus.voided
          : ReceiptStatus.active,
      voidedAt: data['voidedAt'] == null
          ? null
          : readDate(data['voidedAt']),
      items: items,
    );
  }

  DateTime readDate(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return DateTime.now();
  }

  Map<String, dynamic> receiptToMap(Receipt receipt) {
    return {
      'eventId': receipt.eventId,
      'requestId': receipt.requestId,
      'soldAt': Timestamp.fromDate(receipt.soldAt),
      'status': receipt.status == ReceiptStatus.voided
          ? 'voided'
          : 'active',
      'voidedAt': receipt.voidedAt == null
          ? null
          : Timestamp.fromDate(receipt.voidedAt!),
      'items': receipt.items.map((item) {
        return {
          'productId': item.productId,
          'productNameSnapshot': item.productNameSnapshot,
          'quantity': item.quantity,
          'unitSellingPriceCents':
          item.unitSellingPriceCents,
          'lineCostCents': item.lineCostCents,
        };
      }).toList(),
    };
  }

  Future<Receipt?> findReceiptByRequestId(
      String requestId,
      ) async {
    final snapshot = await receipts
        .where('requestId', isEqualTo: requestId)
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) {
      return null;
    }

    final doc = snapshot.docs.first;

    return receiptFromMap(doc.id, doc.data());
  }

  Future<Receipt?> getReceipt(String receiptId) async {
    final doc = await receipts.doc(receiptId).get();

    if (!doc.exists) {
      return null;
    }

    return receiptFromMap(doc.id, doc.data()!);
  }

  Future<void> addReceipt(Receipt receipt) async {
    await receipts.doc(receipt.id).set(
      receiptToMap(receipt),
    );
  }

  Future<void> undoReceipt(
      String receiptId,
      DateTime voidedAt,
      ) async {
    await receipts.doc(receiptId).update({
      'status': 'voided',
      'voidedAt': Timestamp.fromDate(voidedAt),
    });
  }
}