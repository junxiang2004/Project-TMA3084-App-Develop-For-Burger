import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/home_overview.dart';

// Home only reads the team's collections. It never changes their data.
class HomeService {
  HomeService({FirebaseFirestore? db}) : _firestore = db;
  final FirebaseFirestore? _firestore;
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  Stream<List<Map<String, dynamic>>> _readRecords(
    Query<Map<String, dynamic>> query,
  ) {
    return query.snapshots().map((snapshot) {
      final records = <Map<String, dynamic>>[];
      for (final document in snapshot.docs) {
        final data = document.data();
        data['id'] = document.id;
        records.add(data);
      }
      return records;
    });
  }

  Stream<HomeEvent?> watchLatestEvent() {
    return _readRecords(_db.collection('events')).map(HomeEvent.latest);
  }

  Stream<List<HomeEvent>> watchEvents() {
    return _readRecords(_db.collection('events')).map((records) {
      return records
          .map((data) => HomeEvent.fromMap(data['id'] as String, data))
          .toList();
    });
  }

  Stream<HomeEvent?> watchEvent(String eventId) {
    return _db.collection('events').doc(eventId).snapshots().map((document) {
      if (!document.exists) return null;
      return HomeEvent.fromMap(document.id, document.data()!);
    });
  }

  Stream<HomeEventFinance?> watchFinancialSummary(String eventId) {
    return _db.collection('financialSummaries').doc(eventId).snapshots().map((
      document,
    ) {
      if (!document.exists) return null;
      return HomeEventFinance.fromMap(document.data()!);
    });
  }

  Stream<List<Map<String, dynamic>>> watchReceipts(String eventId) {
    return _readRecords(
      _db.collection('receipts').where('eventId', isEqualTo: eventId),
    );
  }

  Stream<List<Map<String, dynamic>>> watchEntries(String eventId) {
    return _readRecords(
      _db.collection('events').doc(eventId).collection('entries'),
    );
  }

  Stream<List<Map<String, dynamic>>> watchIngredients() {
    return _readRecords(_db.collection('ingredients'));
  }

  Stream<List<Map<String, dynamic>>> watchStockBatches() {
    return _readRecords(_db.collection('stock_batches'));
  }
}
