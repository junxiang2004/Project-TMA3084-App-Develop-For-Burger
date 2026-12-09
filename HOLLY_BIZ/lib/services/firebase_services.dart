import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/FinancialEntry.dart';
import '../../models/BusinessEvent.dart';
import '../../models/FinancialSummary.dart';

class FirebaseServices {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference get _events => _db.collection("events");

  Stream<List<BusinessEvent>> getEvents() {
    return _events.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return BusinessEvent.fromMap(
          doc.id,
          doc.data() as Map<String, dynamic>
        );
      }).toList();
    });
  }

  Future<void> addEvent(BusinessEvent event) async {
    final doc = event.id == null ? _events.doc() : _events.doc(event.id);
    await doc.set(event.toMap());
  }

  Future<void> updateEvent(BusinessEvent event) async {
    await _events.doc(event.id).update(event.toMap());
  }

  Future<void> deleteEvent(String eventId) async {
    await _events.doc(eventId).delete();
  }

  CollectionReference _entries(String eventId) {
    return _events.doc(eventId).collection("entries");
  }

  Stream<List<FinancialEntry>> getEntries(String eventId) {
    return _entries(eventId).snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return FinancialEntry.fromMap(
          doc.id,
          eventId,
          doc.data() as Map<String, dynamic>
        );
      }).toList();
    });
  }

  Future<void> addEntry(FinancialEntry entry) async {
    final eventId = entry.eventId;

    if (eventId == null) {
      throw Exception("Event ID is required!");
    }

    final doc = entry.id == null ? _entries(eventId).doc() : _entries(eventId).doc(entry.id);

    await doc.set(entry.toMap());
  }

  Future<void> updateEntry(FinancialEntry entry) async {
    if (entry.eventId == null || entry.id == null) {
      throw Exception('Entry ID and Event ID are required');
    }

    await _entries(entry.eventId!).doc(entry.id!).update(entry.toMap());
  }

  Future<void> deleteEntry(String eventId, String entryId) async {
    await _entries(eventId).doc(entryId).delete();
  }

  CollectionReference get _summaries => _db.collection('financialSummaries');

  Stream<FinancialSummary?> getSummary(String eventId) {
    return _summaries.doc(eventId).snapshots().map((doc) {
      if (!doc.exists) return null;

      return FinancialSummary.fromMap(
        eventId,
        doc.data() as Map<String, dynamic>
      );
    });
  }

  Future<void> saveSummary(FinancialSummary summary) async {
    if (summary.eventId == null) {
      throw Exception('Event ID is required');
    }

    await _summaries.doc(summary.eventId).set(
      summary.toMap(),
      SetOptions(merge: true),
    );
  }

  Future<void> createDefaultEvents() async {

    final defaultEvents = [
      BusinessEvent(
        id: "Event-001",
        name: "Kuching Festival",
        location: "Kuching",
        startDate: DateTime(2026, 8, 1),
        endDate: DateTime(2026, 8, 31),
        status: EventStatus.Open,
        closedAt: null
      ),

      BusinessEvent(
        id: "Event-002",
        name: "Food Carnival",
        location: "Kota Samarahan",
        startDate: DateTime(2026, 9, 1),
        endDate: DateTime(2026, 9, 7),
        status: EventStatus.Closed,
        closedAt: null
      ),
    ];

    for (final event in defaultEvents) {

      final doc = _events.doc(event.id);

      // Check whether the event already exists
      final snapshot = await doc.get();

      if (!snapshot.exists) {
        await doc.set(event.toMap());
      }
    }
  }
}