import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/BusinessEvent.dart';

class BusinessEventService {
  BusinessEventService({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference get _events => _db.collection("events");

  Stream<List<BusinessEvent>> getEvents() {
    return _events.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return BusinessEvent.fromMap(
          doc.id,
          doc.data() as Map<String, dynamic>,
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
}
