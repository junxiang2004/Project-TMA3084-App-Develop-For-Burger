import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/financial_summary.dart';
import '../models/financial_entry.dart';

class FinancialSummaryService {
  FinancialSummaryService({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference get _summaries => _db.collection("financialSummaries");

  Stream<FinancialSummary?> getSummary(String eventId) {
    return _summaries.doc(eventId).snapshots().map((doc) {
      if (!doc.exists) return null;

      return FinancialSummary.fromMap(
        eventId,
        doc.data() as Map<String, dynamic>,
      );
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

    await _summaries.doc(eventId).set({
      field: FieldValue.increment(-amountCents),
    }, SetOptions(merge: true));
  }
}
