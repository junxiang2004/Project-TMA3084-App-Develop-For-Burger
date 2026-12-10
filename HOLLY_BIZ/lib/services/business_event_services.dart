import 'package:cloud_firestore/cloud_firestore.dart';

import '../shares/models.dart';

class BusinessEventService {
  BusinessEventService({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get events {
    return _db.collection('events');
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

  Stream<List<BusinessEvent>> getEvents() {
    return events.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();

        return BusinessEvent(
          id: doc.id,
          name: data['name'] ?? '',
          location: data['location'],
          startDate: readDate(data['startDate']),
          endDate: readDate(data['endDate']),
          status:
              (data['status'] ?? 'Open').toString().toLowerCase() == 'closed'
              ? EventStatus.closed
              : EventStatus.open,
          closedAt: data['closedAt'] == null
              ? null
              : readDate(data['closedAt']),
        );
      }).toList();
    });
  }

  Map<String, dynamic> eventToMap(BusinessEvent event) {
    return {
      'name': event.name,
      'location': event.location,
      'startDate': Timestamp.fromDate(event.startDate),
      'endDate': Timestamp.fromDate(event.endDate),
      'status': event.status == EventStatus.closed ? 'Closed' : 'Open',
      'closedAt': event.closedAt == null
          ? null
          : Timestamp.fromDate(event.closedAt!),
    };
  }

  Future<void> addEvent(BusinessEvent event) async {
    final doc = event.id == null || event.id!.isEmpty
        ? events.doc()
        : events.doc(event.id);

    event.id = doc.id;

    await doc.set(eventToMap(event));
  }

  Future<void> updateEvent(BusinessEvent event) async {
    if (event.id == null || event.id!.isEmpty) {
      throw Exception('Event ID is missing.');
    }

    await events.doc(event.id).update(eventToMap(event));
  }

  Future<void> deleteEvent(String eventId) async {
    final entries = await events
        .doc(eventId)
        .collection('entries')
        .limit(1)
        .get();

    if (entries.docs.isNotEmpty) {
      throw Exception('This event has Finance entries and cannot be deleted.');
    }

    await events.doc(eventId).delete();
  }
}
