import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/business_event.dart';
import 'financial_summary_service.dart';
import '../models/enums.dart';
import '../models/app_error.dart';

class BusinessEventService {
  BusinessEventService({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;
  late final _summaryService = FinancialSummaryService(db: _db);
  CollectionReference<Map<String, dynamic>> get events =>
      _db.collection('events');
  String newRequestId() => events.doc().id;
  DateTime day(DateTime value) => DateTime(value.year, value.month, value.day);
  DateTime readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    throw const FormatException('Event date is missing or invalid.');
  }

  BusinessEvent fromMap(String id, Map<String, dynamic> data) => BusinessEvent(
    id: id,
    name: data['name'] ?? '',
    location: data['location'],
    startDate: readDate(data['startDate']),
    endDate: readDate(data['endDate']),
    status: (data['status'] ?? 'Open').toString().toLowerCase() == 'closed'
        ? EventStatus.closed
        : EventStatus.open,
    closedAt: data['closedAt'] == null ? null : readDate(data['closedAt']),
  );
  Stream<List<BusinessEvent>> getEvents() => events.snapshots().map(
    (snapshot) =>
        snapshot.docs.map((doc) => fromMap(doc.id, doc.data())).toList(),
  );
  Map<String, dynamic> eventToMap(BusinessEvent event) {
    if (event.name.trim().isEmpty) throw Exception('Enter an event name.');
    if (day(event.endDate).isBefore(day(event.startDate))) {
      throw Exception('End date cannot be before start date.');
    }
    return {
      'name': event.name.trim(),
      'location': event.location,
      'startDate': Timestamp.fromDate(day(event.startDate)),
      'endDate': Timestamp.fromDate(day(event.endDate)),
      'status': event.status == EventStatus.closed ? 'Closed' : 'Open',
      'closedAt': event.closedAt == null
          ? null
          : Timestamp.fromDate(event.closedAt!),
    };
  }

  Future<BusinessEvent> addEvent(
    BusinessEvent event, {
    String? requestId,
  }) async {
    final ref = events.doc(event.id?.isNotEmpty == true ? event.id : requestId);
    final values = eventToMap(event);
    final saved = await _db.runTransaction((transaction) async {
      final existing = await transaction.get(ref);
      if (existing.exists) {
        if (requestId != null && existing.data()?['requestId'] == requestId) {
          return existing.data()!;
        }
        throw Exception('This event already exists.');
      }
      final data = {...values, 'requestId': ?requestId};
      transaction.set(ref, data);
      _summaryService.createSummary(transaction, ref.id);
      return data;
    });
    event.id = ref.id;
    return fromMap(ref.id, saved);
  }

  Future<BusinessEvent> updateEvent(BusinessEvent event) async {
    if (event.id == null || event.id!.isEmpty) {
      throw Exception('Event ID is missing.');
    }
    final changes = eventToMap(event)
      ..remove('status')
      ..remove('closedAt');
    return _db.runTransaction((transaction) async {
      final ref = events.doc(event.id);
      final existing = await transaction.get(ref);
      if (!existing.exists) throw Exception('Event no longer exists.');
      transaction.update(ref, changes);
      return fromMap(ref.id, {...existing.data()!, ...changes});
    });
  }

  Future<BusinessEvent> closeEvent(String eventId) => _db.runTransaction((
    transaction,
  ) async {
    final ref = events.doc(eventId);
    final saved = await transaction.get(ref);
    if (!saved.exists) {
      throw const AppError(code: 'missing-event', message: 'Event not found.');
    }
    final data = saved.data()!;
    if (data['status']?.toString().toLowerCase() == 'closed') {
      return fromMap(ref.id, data);
    }
    if (data['status']?.toString().toLowerCase() != 'open') {
      throw const AppError(
        code: 'invalid-event',
        message: 'Event status is invalid.',
      );
    }
    final changes = {
      'status': 'Closed',
      'closedAt': Timestamp.fromDate(DateTime.now()),
    };
    transaction.update(ref, changes);
    return fromMap(ref.id, {...data, ...changes});
  });

  Future<void> deleteEvent(String eventId) async {
    final links = await Future.wait([
      events.doc(eventId).collection('entries').limit(1).get(),
      _db
          .collection('receipts')
          .where('eventId', isEqualTo: eventId)
          .limit(1)
          .get(),
    ]);
    if (links.any((snapshot) => snapshot.docs.isNotEmpty)) {
      throw Exception(
        'This event has sales or Finance entries and cannot be deleted.',
      );
    }
    await _db.runTransaction((transaction) async {
      final ref = events.doc(eventId);
      final saved = await transaction.get(ref);
      if (!saved.exists) return;
      final summary = await transaction.get(
        _db.collection('financialSummaries').doc(eventId),
      );
      if (summary.exists &&
          !FinancialSummaryService.initialValues.keys.every(
            (field) => summary.data()?[field] == 0,
          )) {
        throw Exception(
          'This event has a financial summary and cannot be deleted.',
        );
      }
      if (saved.data()?['hasReceipts'] == true) {
        throw Exception('This event has sales and cannot be deleted.');
      }
      transaction.delete(ref);
      if (summary.exists) transaction.delete(summary.reference);
    });
  }
}
