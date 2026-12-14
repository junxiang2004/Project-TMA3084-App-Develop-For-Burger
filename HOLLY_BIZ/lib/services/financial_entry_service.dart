import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/financial_entry.dart';

class FinancialEntryService {
  FinancialEntryService({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference _entries(String eventId) {
    return _db.collection("events").doc(eventId).collection("entries");
  }

  Stream<List<FinancialEntry>> getEntries(String eventId) {
    return _entries(eventId).snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return FinancialEntry.fromMap(
          doc.id,
          eventId,
          doc.data() as Map<String, dynamic>,
        );
      }).toList();
    });
  }

  Future<void> addEntry(FinancialEntry entry) async {
    final eventId = entry.eventId;
    final doc = _entries(eventId).doc(entry.id);
    await doc.set(entry.toMap());
  }

  Future<void> updateEntry(FinancialEntry entry) async {
    await _entries(entry.eventId).doc(entry.id).update(entry.toMap());
  }

  Future<void> deleteEntry(String eventId, String entryId) async {
    await _entries(eventId).doc(entryId).delete();
  }
}
