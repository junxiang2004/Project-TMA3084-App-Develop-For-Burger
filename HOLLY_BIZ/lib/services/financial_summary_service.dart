import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/enums.dart';
import '../models/financial_summary.dart';
import '../models/receipt.dart';

class FinancialSummaryService {
  FinancialSummaryService({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _summaries =>
      _db.collection('financialSummaries');

  static const initialValues = {
    'salesRevenueCents': 0,
    'additionalIncomeCents': 0,
    'operatingExpenseCents': 0,
    'cogsCents': 0,
    'receiptCount': 0,
  };

  void createSummary(Transaction transaction, String eventId) {
    transaction.set(_summaries.doc(eventId), initialValues);
  }

  // Older events may already have receipts but no saved summary.
  Future<void> ensureSummary(String eventId) async {
    final ref = _summaries.doc(eventId);
    if ((await ref.get()).exists) return;
    final receipts = await _db
        .collection('receipts')
        .where('eventId', isEqualTo: eventId)
        .get();
    await _db.runTransaction((transaction) async {
      final event = await transaction.get(
        _db.collection('events').doc(eventId),
      );
      if (!event.exists) throw Exception('Event not found.');
      if ((await transaction.get(ref)).exists) return;
      var revenue = 0;
      var cost = 0;
      var count = 0;
      for (final candidate in receipts.docs) {
        final receipt = (await transaction.get(candidate.reference)).data();
        if (receipt == null) continue;
        final status = (receipt['status'] ?? 'active').toString().toLowerCase();
        if (status == 'voided') continue;
        if (status != 'active') {
          throw const FormatException('Invalid receipt status.');
        }
        for (final item in receipt['items'] as List<dynamic>) {
          revenue +=
              (item['quantity'] as int) *
              (item['unitSellingPriceCents'] as int);
          cost += item['lineCostCents'] as int;
        }
        count++;
      }
      transaction.set(ref, {
        ...initialValues,
        'salesRevenueCents': revenue,
        'cogsCents': cost,
        'receiptCount': count,
      });
    });
  }

  // Call after all other transaction reads, before writing the receipt.
  Future<void> updateSales(
    Transaction transaction,
    Receipt receipt, {
    bool undo = false,
  }) async {
    final ref = _summaries.doc(receipt.eventId);
    final saved = await transaction.get(ref);
    if (!saved.exists) throw Exception('Financial summary not found. Retry.');
    final summary = FinancialSummary.fromMap(receipt.eventId, saved.data()!);
    final direction = undo ? -1 : 1;
    final revenue =
        summary.salesRevenueCents + direction * receipt.totalRevenueCents();
    final cost = summary.cogsCents + direction * receipt.totalCostCents();
    final count = summary.receiptCount + direction;
    if (revenue < 0 || cost < 0 || count < 0) {
      throw Exception('Financial summary does not match the receipts.');
    }
    // Finance owns the other two fields; a sale must not overwrite them.
    transaction.update(ref, {
      'salesRevenueCents': revenue,
      'cogsCents': cost,
      'receiptCount': count,
    });
  }

  Stream<FinancialSummary?> getSummary(String eventId) {
    return _summaries.doc(eventId).snapshots().map((doc) {
      if (!doc.exists) return null;

      return FinancialSummary.fromMap(eventId, doc.data()!);
    });
  }

  Future<void> saveSummary(FinancialSummary summary) async {
    if (summary.eventId == null) {
      throw Exception('Event ID is required');
    }

    await _summaries
        .doc(summary.eventId)
        .set(summary.toMap(), SetOptions(merge: true));
  }

  Future<void> applyEntryToSummary({
    required String eventId,
    required EntryType type,
    required int amountCents,
  }) async {
    final String field = switch (type) {
      EntryType.additionalIncome => 'additionalIncomeCents',
      EntryType.operatingExpense => 'operatingExpenseCents',
    };

    // Older events may not have a complete summary yet.
    await ensureSummary(eventId);
    await _summaries.doc(eventId).set({
      field: FieldValue.increment(amountCents),
    }, SetOptions(merge: true));
  }

  Future<void> revertEntryFromSummary({
    required String eventId,
    required EntryType type,
    required int amountCents,
  }) async {
    final String field = switch (type) {
      EntryType.additionalIncome => 'additionalIncomeCents',
      EntryType.operatingExpense => 'operatingExpenseCents',
    };

    // Older events may not have a complete summary yet.
    await ensureSummary(eventId);
    await _summaries.doc(eventId).set({
      field: FieldValue.increment(-amountCents),
    }, SetOptions(merge: true));
  }
}
