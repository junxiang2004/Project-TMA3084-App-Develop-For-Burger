import 'dart:convert';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';

import '../models/app_error.dart';
import '../models/enums.dart';
import '../models/inventory_models.dart';
import '../models/product.dart';
import '../models/receipt.dart';
import '../models/sale_item.dart';
import 'financial_summary_service.dart';

class SalesService {
  SalesService({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;
  late final _summaryService = FinancialSummaryService(db: _db);
  CollectionReference<Map<String, dynamic>> get products =>
      _db.collection('products');
  CollectionReference<Map<String, dynamic>> get receipts =>
      _db.collection('receipts');
  CollectionReference<Map<String, dynamic>> get stockBatches =>
      _db.collection('stock_batches');
  String newRequestId() => receipts.doc().id;

  Stream<List<Product>> getProducts() => products.snapshots().map(
    (snapshot) => snapshot.docs
        .map((doc) => Product.fromJson({...doc.data(), 'id': doc.id}))
        .toList(),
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
    if (value is String) {
      // Inventory's ISO strings without an offset describe Malaysia local time.
      final hasOffset = RegExp(r'(Z|[+-]\d{2}:\d{2})$').hasMatch(value);
      final parsed = DateTime.tryParse(
        hasOffset ? value : '$value +08:00'.replaceAll(' ', ''),
      );
      if (parsed != null) return parsed;
    }
    throw const FormatException('Date is missing or invalid.');
  }

  DateTime _day(DateTime value) {
    final malaysia = value.toUtc().add(const Duration(hours: 8));
    return DateTime.utc(malaysia.year, malaysia.month, malaysia.day);
  }

  Receipt receiptFromMap(String id, Map<String, dynamic> data) {
    final status = (data['status'] ?? 'active').toString().toLowerCase();
    if (!['active', 'voided'].contains(status)) {
      throw FormatException('Invalid status on receipt $id.');
    }
    return Receipt(
      id: id,
      eventId: data['eventId'] as String,
      requestId: data['requestId'] as String? ?? '',
      requestHash: data['requestHash'] as String? ?? '',
      soldAt: readDate(data['soldAt']),
      status: status == 'voided' ? ReceiptStatus.voided : ReceiptStatus.active,
      voidedAt: data['voidedAt'] == null ? null : readDate(data['voidedAt']),
      items: (data['items'] as List? ?? []).map((raw) {
        final item = Map<String, dynamic>.from(raw as Map);
        return ReceiptLine(
          productId: item['productId'] as String,
          productNameSnapshot: item['productNameSnapshot'] as String,
          quantity: item['quantity'] as int,
          unitSellingPriceCents: item['unitSellingPriceCents'] as int,
          lineCostCents: item['lineCostCents'] as int? ?? 0,
          allocations: (item['allocations'] as List? ?? [])
              .map(
                (allocation) => StockAllocation.fromJson(
                  Map<String, dynamic>.from(allocation as Map),
                ),
              )
              .toList(),
        );
      }).toList(),
    );
  }

  Map<String, dynamic> receiptToMap(Receipt receipt) => {
    'eventId': receipt.eventId,
    'requestId': receipt.requestId,
    'requestHash': receipt.requestHash,
    'soldAt': Timestamp.fromDate(receipt.soldAt),
    'status': receipt.status.name,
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
            'allocations': item.allocations
                .map((allocation) => allocation.toJson())
                .toList(),
          },
        )
        .toList(),
  };

  StockBatch _batch(String id, Map<String, dynamic> data) => StockBatch(
    id: id,
    ingredientId: data['ingredientId'] as String,
    receivedQuantity: Quantity.fromJson(
      Map<String, dynamic>.from(data['receivedQuantity'] as Map),
    ),
    remainingQuantity: Quantity.fromJson(
      Map<String, dynamic>.from(data['remainingQuantity'] as Map),
    ),
    purchaseCostCents: data['purchaseCostCents'] as int?,
    remainingCostCents: data['remainingCostCents'] as int?,
    receivedAt: readDate(data['receivedAt']),
    expiryDate: readDate(data['expiryDate']),
    version: data['version'] as int? ?? 1,
  );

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
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(requestId) ||
        eventId.isEmpty ||
        eventId.contains('/')) {
      throw const AppError(
        code: 'invalid-request',
        message: 'Invalid sale request ID or event.',
      );
    }
    if (items.isEmpty ||
        items.any(
          (item) =>
              item.productId.isEmpty ||
              item.productId.contains('/') ||
              item.quantity <= 0 ||
              item.expectedProductVersion < 1,
        ) ||
        items.map((item) => item.productId).toSet().length != items.length) {
      throw const AppError(
        code: 'invalid-items',
        message: 'Select valid products and quantities.',
      );
    }
    final ordered = [...items]
      ..sort((a, b) => a.productId.compareTo(b.productId));
    final requestHash = sha256
        .convert(
          utf8.encode(
            jsonEncode({
              'eventId': eventId,
              'items': ordered
                  .map(
                    (item) => {
                      'productId': item.productId,
                      'quantity': item.quantity,
                      'expectedProductVersion': item.expectedProductVersion,
                      if (expectedPrices != null)
                        'unitSellingPriceCents': expectedPrices[item.productId],
                    },
                  )
                  .toList(),
            }),
          ),
        )
        .toString();

    await _summaryService.ensureSummary(eventId);
    // Old releases used timestamp receipt IDs. Re-read that document in the transaction.
    final legacy = await findReceiptByRequestId(requestId);
    final receiptRef = receipts.doc(legacy?.id ?? 'HB-$requestId');
    return _db.runTransaction((transaction) async {
      final existing = await transaction.get(receiptRef);
      if (existing.exists) {
        final saved = receiptFromMap(existing.id, existing.data()!);
        if (saved.status == ReceiptStatus.voided) {
          throw const AppError(
            code: 'already-voided',
            message: 'This sale has already been undone.',
          );
        }
        if (saved.eventId != eventId ||
            saved.requestId != requestId ||
            (saved.requestHash.isNotEmpty &&
                saved.requestHash != requestHash) ||
            saved.items.length != items.length ||
            items.any(
              (item) => !saved.items.any(
                (line) =>
                    line.productId == item.productId &&
                    line.quantity == item.quantity,
              ),
            )) {
          throw const AppError(
            code: 'request-conflict',
            message: 'This request already belongs to another sale. Start a new sale.',
          );
        }
        return saved;
      }
      if (legacy != null) {
        throw const AppError(
          code: 'missing-receipt',
          message: 'The original receipt no longer exists.',
        );
      }
      final eventRef = _db.collection('events').doc(eventId);
      final event = (await transaction.get(eventRef)).data();
      if (event == null) {
        throw const AppError(
          code: 'missing-event',
          message: 'Event not found.',
        );
      }
      final now = DateTime.now();
      if (event['status']?.toString().toLowerCase() != 'open' ||
          _day(now).isBefore(_day(readDate(event['startDate']))) ||
          _day(now).isAfter(_day(readDate(event['endDate'])))) {
        throw const AppError(
          code: 'inactive-event',
          message: 'Event is not active today.',
        );
      }

      final selectedProducts = <String, Product>{};
      final ingredientIds = <String>{};
      for (final item in items) {
        final data = (await transaction.get(products.doc(item.productId)))
            .data();
        if (data == null || data['isActive'] == false) {
          throw const AppError(
            code: 'inactive-product',
            message: 'Product is unavailable.',
          );
        }
        final product = Product.fromJson({...data, 'id': item.productId});
        if (product.version != item.expectedProductVersion ||
            (expectedPrices != null &&
                expectedPrices[item.productId] != product.sellingPriceCents)) {
          throw const AppError(
            code: 'product-changed',
            message: 'A product changed. Review its price and recipe before saving again.',
          );
        }
        if (product.name.trim().isEmpty ||
            product.sellingPriceCents <= 0 ||
            product.recipe.isEmpty ||
            product.recipe.any(
              (recipe) =>
                  recipe.ingredientId.isEmpty ||
                  recipe.ingredientId.contains('/') ||
                  recipe.quantityPerProduct.milliUnits <= 0,
            ) ||
            product.recipe
                    .map((recipe) => recipe.ingredientId)
                    .toSet()
                    .length !=
                product.recipe.length) {
          throw const AppError(
            code: 'invalid-product',
            message:
                'Complete the product name, price and recipe before selling.',
          );
        }
        selectedProducts[item.productId] = product;
        ingredientIds.addAll(
          product.recipe.map((recipe) => recipe.ingredientId),
        );
      }

      final ingredients = <String, Ingredient>{};
      final batches = <String, StockBatch>{};
      for (final id in ingredientIds) {
        final data = (await transaction.get(
          _db.collection('ingredients').doc(id),
        )).data();
        if (data == null || data['isActive'] == false) {
          throw const AppError(
            code: 'missing-ingredient',
            message: 'A recipe ingredient is missing or inactive.',
          );
        }
        ingredients[id] = Ingredient.fromJson({...data, 'id': id});
        // Query discovers IDs; each candidate's current contents are read transactionally.
        final candidates = await stockBatches
            .where('ingredientId', isEqualTo: id)
            .get();
        for (final candidate in candidates.docs) {
          final saved = await transaction.get(candidate.reference);
          if (saved.exists) {
            final batch = _batch(saved.id, saved.data()!);
            if (batch.ingredientId == id) batches[saved.id] = batch;
          }
        }
      }
      final available =
          batches.values
              .where(
                (batch) =>
                    batch.remainingQuantity.milliUnits > 0 &&
                    !_day(batch.expiryDate).isBefore(_day(now)) &&
                    !batch.receivedAt.isAfter(now),
              )
              .toList()
            ..sort((a, b) {
              final expiry = a.expiryDate.compareTo(b.expiryDate);
              if (expiry != 0) return expiry;
              final received = a.receivedAt.compareTo(b.receivedAt);
              return received != 0 ? received : a.id!.compareTo(b.id!);
            });
      final quantities = {
        for (final batch in available)
          batch.id!: batch.remainingQuantity.milliUnits,
      };
      final costs = {
        for (final batch in available) batch.id!: batch.remainingCostCents,
      };
      final touched = <String>{};
      final lines = <ReceiptLine>[];
      for (final item in items) {
        final product = selectedProducts[item.productId]!;
        final allocations = <StockAllocation>[];
        for (final recipe in product.recipe) {
          final ingredient = ingredients[recipe.ingredientId]!;
          if (recipe.quantityPerProduct.unit != ingredient.unit) {
            throw const AppError(
              code: 'unit-mismatch',
              message: 'Recipe and inventory units do not match.',
            );
          }
          var needed = recipe.quantityPerProduct.milliUnits * item.quantity;
          for (final batch in available.where(
            (batch) => batch.ingredientId == recipe.ingredientId,
          )) {
            if (needed == 0) break;
            final id = batch.id!;
            final remaining = quantities[id]!;
            if (remaining == 0) continue;
            if (batch.remainingQuantity.unit != ingredient.unit ||
                batch.receivedQuantity.unit != ingredient.unit) {
              throw const AppError(
                code: 'unit-mismatch',
                message: 'Batch and ingredient units do not match.',
              );
            }
            final cost = costs[id];
            if (cost == null || cost < 0 || batch.version < 1) {
              throw const AppError(
                code: 'missing-cost',
                message: 'A used batch has missing or invalid cost. Complete batch costing before selling.',
              );
            }
            final used = math.min(needed, remaining);
            // Integer cents; consuming the last quantity consumes every remaining cent.
            final allocated = used == remaining
                ? cost
                : (cost * used + remaining ~/ 2) ~/ remaining;
            quantities[id] = remaining - used;
            costs[id] = cost - allocated;
            touched.add(id);
            allocations.add(
              StockAllocation(
                batchId: id,
                ingredientId: recipe.ingredientId,
                quantityUsed: Quantity(milliUnits: used, unit: ingredient.unit),
                allocatedCostCents: allocated,
              ),
            );
            needed -= used;
          }
          if (needed > 0) {
            throw AppError(
              code: 'insufficient-stock',
              message: 'Not enough usable stock for ${ingredient.name}.',
            );
          }
        }
        lines.add(
          ReceiptLine(
            productId: item.productId,
            productNameSnapshot: product.name,
            quantity: item.quantity,
            unitSellingPriceCents: product.sellingPriceCents,
            lineCostCents: allocations.fold(
              0,
              (total, allocation) => total + allocation.allocatedCostCents,
            ),
            allocations: allocations,
          ),
        );
      }
      final receipt = Receipt(
        id: receiptRef.id,
        eventId: eventId,
        requestId: requestId,
        requestHash: requestHash,
        soldAt: now,
        items: lines,
      );
      // Summary, stock and receipt commit together after all validation reads.
      await _summaryService.updateSales(transaction, receipt);
      for (final id in touched) {
        final batch = batches[id]!;
        transaction.update(stockBatches.doc(id), {
          'remainingQuantity': Quantity(
            milliUnits: quantities[id]!,
            unit: batch.remainingQuantity.unit,
          ).toJson(),
          'remainingCostCents': costs[id],
          'version': batch.version + 1,
        });
      }
      transaction.set(receiptRef, receiptToMap(receipt));
      if (event['hasReceipts'] != true) {
        transaction.update(eventRef, {'hasReceipts': true});
      }
      return receipt;
    });
  }

  Future<Receipt> undoReceipt(String receiptId, DateTime voidedAt) async {
    final receipt = await getReceipt(receiptId);
    if (receipt == null) {
      throw const AppError(
        code: 'missing-receipt',
        message: 'Receipt not found.',
      );
    }
    if (receipt.status == ReceiptStatus.voided) return receipt;
    await _summaryService.ensureSummary(receipt.eventId);
    return _db.runTransaction((transaction) async {
      final ref = receipts.doc(receiptId);
      final saved = await transaction.get(ref);
      if (!saved.exists) {
        throw const AppError(
          code: 'missing-receipt',
          message: 'Receipt not found.',
        );
      }
      final old = receiptFromMap(saved.id, saved.data()!);
      if (old.status == ReceiptStatus.voided) return old;
      final event = (await transaction.get(
        _db.collection('events').doc(old.eventId),
      )).data();
      if (event == null) {
        throw const AppError(
          code: 'missing-event',
          message: 'Event not found.',
        );
      }
      if (event['status']?.toString().toLowerCase() != 'open') {
        throw const AppError(
          code: 'closed-event',
          message: 'This event is closed. Its receipts cannot be undone.',
        );
      }
      if (old.items.isEmpty ||
          old.items.any(
            (line) =>
                line.allocations.isEmpty ||
                line.allocations.fold<int>(
                      0,
                      (total, allocation) =>
                          total + allocation.allocatedCostCents,
                    ) !=
                    line.lineCostCents,
          )) {
        throw const AppError(
          code: 'missing-allocations',
          message: 'This old receipt has no valid stock allocations. Automatic stock restoration is unavailable.',
        );
      }
      final batches = <String, StockBatch>{};
      final restoredQuantities = <String, int>{};
      final restoredCosts = <String, int>{};
      for (final allocation in old.items.expand((line) => line.allocations)) {
        if (allocation.batchId.isEmpty ||
            allocation.batchId.contains('/') ||
            allocation.quantityUsed.milliUnits <= 0 ||
            allocation.allocatedCostCents < 0) {
          throw const AppError(
            code: 'invalid-allocation',
            message: 'The receipt has an invalid stock allocation.',
          );
        }
        if (!batches.containsKey(allocation.batchId)) {
          final snapshot = await transaction.get(
            stockBatches.doc(allocation.batchId),
          );
          if (!snapshot.exists) {
            throw const AppError(
              code: 'missing-batch',
              message:
                  'An original stock batch is missing. No stock was restored.',
            );
          }
          batches[allocation.batchId] = _batch(snapshot.id, snapshot.data()!);
        }
        final batch = batches[allocation.batchId]!;
        if (batch.ingredientId != allocation.ingredientId ||
            batch.remainingQuantity.unit != allocation.quantityUsed.unit ||
            batch.receivedQuantity.unit != allocation.quantityUsed.unit ||
            batch.remainingQuantity.milliUnits < 0 ||
            batch.remainingCostCents == null ||
            batch.remainingCostCents! < 0 ||
            batch.version < 1) {
          throw const AppError(
            code: 'invalid-batch',
            message: 'The original batch has changed or is incomplete. No stock was restored.',
          );
        }
        restoredQuantities.update(
          allocation.batchId,
          (value) => value + allocation.quantityUsed.milliUnits,
          ifAbsent: () => allocation.quantityUsed.milliUnits,
        );
        restoredCosts.update(
          allocation.batchId,
          (value) => value + allocation.allocatedCostCents,
          ifAbsent: () => allocation.allocatedCostCents,
        );
      }
      await _summaryService.updateSales(transaction, old, undo: true);
      for (final id in batches.keys) {
        final batch = batches[id]!;
        transaction.update(stockBatches.doc(id), {
          'remainingQuantity': Quantity(
            milliUnits:
                batch.remainingQuantity.milliUnits + restoredQuantities[id]!,
            unit: batch.remainingQuantity.unit,
          ).toJson(),
          'remainingCostCents': batch.remainingCostCents! + restoredCosts[id]!,
          'version': batch.version + 1,
        });
      }
      transaction.update(ref, {
        'status': 'voided',
        'voidedAt': Timestamp.fromDate(voidedAt),
      });
      return Receipt(
        id: old.id,
        eventId: old.eventId,
        requestId: old.requestId,
        requestHash: old.requestHash,
        soldAt: old.soldAt,
        items: old.items,
        status: ReceiptStatus.voided,
        voidedAt: voidedAt,
      );
    });
  }
}
