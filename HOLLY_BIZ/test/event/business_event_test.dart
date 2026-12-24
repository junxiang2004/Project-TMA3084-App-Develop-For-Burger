import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holly_biz/models/app_error.dart';
import 'package:holly_biz/models/business_event.dart';
import 'package:holly_biz/models/enums.dart';
import 'package:holly_biz/services/business_event_service.dart';
import 'package:mocktail/mocktail.dart';

class MockFirestore extends Mock implements FirebaseFirestore {}

void main() {
  group('BusinessEvent Model Tests', () {
    test('Constructor assigns default values correctly', () {
      final start = DateTime(2026, 5, 1);
      final end = DateTime(2026, 5, 5);

      final event = BusinessEvent(
        name: 'Burger Fest',
        startDate: start,
        endDate: end,
      );

      expect(event.id, isNull);
      expect(event.name, equals('Burger Fest'));
      expect(event.location, isNull);
      expect(event.startDate, equals(start));
      expect(event.endDate, equals(end));
      expect(event.status, equals(EventStatus.open));
      expect(event.closedAt, isNull);
    });

    test('Constructor assigns optional parameters correctly', () {
      final start = DateTime(2026, 5, 1);
      final end = DateTime(2026, 5, 5);
      final closed = DateTime(2026, 5, 5, 23, 59);

      final event = BusinessEvent(
        id: 'evt-001',
        name: 'Burger Fest',
        location: 'Stadium',
        startDate: start,
        endDate: end,
        status: EventStatus.closed,
        closedAt: closed,
      );

      expect(event.id, equals('evt-001'));
      expect(event.name, equals('Burger Fest'));
      expect(event.location, equals('Stadium'));
      expect(event.startDate, equals(start));
      expect(event.endDate, equals(end));
      expect(event.status, equals(EventStatus.closed));
      expect(event.closedAt, equals(closed));
    });
  });

  group('BusinessEventService Serialization & Validation', () {
    late BusinessEventService service;

    setUp(() {
      service = BusinessEventService(db: MockFirestore());
    });

    test('eventToMap converts fields and normalizes dates', () {
      final event = BusinessEvent(
        id: 'evt-1',
        name: '  Summer Pop-up  ',
        location: 'Park Street',
        startDate: DateTime(2026, 6, 10, 14, 30),
        endDate: DateTime(2026, 6, 12, 20, 00),
      );

      final map = service.eventToMap(event);

      expect(map['name'], equals('Summer Pop-up'));
      expect(map['location'], equals('Park Street'));
      expect(map['status'], equals('Open'));
      expect(map['closedAt'], isNull);
      expect(
        (map['startDate'] as Timestamp).toDate(),
        equals(DateTime(2026, 6, 10)),
      );
      expect(
        (map['endDate'] as Timestamp).toDate(),
        equals(DateTime(2026, 6, 12)),
      );
    });

    test('eventToMap sets status string to Closed when event is closed', () {
      final event = BusinessEvent(
        id: 'evt-closed',
        name: 'Closed Event',
        startDate: DateTime(2026, 6, 10),
        endDate: DateTime(2026, 6, 12),
        status: EventStatus.closed,
        closedAt: DateTime(2026, 6, 12, 23, 59),
      );

      final map = service.eventToMap(event);

      expect(map['status'], equals('Closed'));
      expect(
        (map['closedAt'] as Timestamp).toDate(),
        equals(DateTime(2026, 6, 12, 23, 59)),
      );
    });

    test('eventToMap throws error on empty event name', () {
      final event = BusinessEvent(
        name: '   ',
        startDate: DateTime(2026, 6, 10),
        endDate: DateTime(2026, 6, 12),
      );

      expect(() => service.eventToMap(event), throwsA(isA<Exception>()));
    });

    test('eventToMap throws error when endDate is before startDate', () {
      final event = BusinessEvent(
        name: 'Invalid Event',
        startDate: DateTime(2026, 6, 12),
        endDate: DateTime(2026, 6, 10),
      );

      expect(() => service.eventToMap(event), throwsA(isA<Exception>()));
    });

    test('fromMap parses map with Timestamps correctly', () {
      final map = {
        'name': 'Food Truck Rally',
        'location': 'Downtown',
        'startDate': Timestamp.fromDate(DateTime(2026, 7, 1)),
        'endDate': Timestamp.fromDate(DateTime(2026, 7, 3)),
        'status': 'Closed',
        'closedAt': Timestamp.fromDate(DateTime(2026, 7, 3, 22, 0)),
      };

      final event = service.fromMap('evt-100', map);

      expect(event.id, equals('evt-100'));
      expect(event.name, equals('Food Truck Rally'));
      expect(event.location, equals('Downtown'));
      expect(event.status, equals(EventStatus.closed));
      expect(event.closedAt, equals(DateTime(2026, 7, 3, 22, 0)));
    });

    test('fromMap handles missing name and default status open', () {
      final map = {
        'startDate': DateTime(2026, 7, 1),
        'endDate': DateTime(2026, 7, 3),
      };

      final event = service.fromMap('evt-101', map);

      expect(event.id, equals('evt-101'));
      expect(event.name, equals(''));
      expect(event.status, equals(EventStatus.open));
      expect(event.closedAt, isNull);
    });

    test('readDate accepts DateTime and Timestamp', () {
      final dt = DateTime(2026, 1, 1);
      final ts = Timestamp.fromDate(dt);

      expect(service.readDate(dt), equals(dt));
      expect(service.readDate(ts), equals(dt));
    });

    test('readDate throws FormatException on invalid input', () {
      expect(
        () => service.readDate('not-a-date'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('BusinessEventService Firestore integration', () {
    late FakeFirebaseFirestore db;
    late BusinessEventService service;

    setUp(() {
      db = FakeFirebaseFirestore();
      service = BusinessEventService(db: db);
    });

    test('addEvent creates new event and financial summary', () async {
      final event = BusinessEvent(
        name: 'Spring Gala',
        location: 'Grand Hall',
        startDate: DateTime(2026, 4, 1),
        endDate: DateTime(2026, 4, 5),
      );

      final result = await service.addEvent(event, requestId: 'req-001');

      expect(result.id, isNotNull);
      expect(result.name, equals('Spring Gala'));

      final doc = await db.collection('events').doc(result.id).get();
      expect(doc.exists, isTrue);
      expect(doc.data()!['name'], equals('Spring Gala'));
      expect(doc.data()!['requestId'], equals('req-001'));

      final summary = await db
          .collection('financialSummaries')
          .doc(result.id)
          .get();
      expect(summary.exists, isTrue);
    });

    test('addEvent handles idempotent calls with same requestId', () async {
      final event = BusinessEvent(
        id: 'evt-dup',
        name: 'Spring Gala',
        startDate: DateTime(2026, 4, 1),
        endDate: DateTime(2026, 4, 5),
      );

      await db.collection('events').doc('evt-dup').set({
        'name': 'Spring Gala',
        'startDate': Timestamp.fromDate(DateTime(2026, 4, 1)),
        'endDate': Timestamp.fromDate(DateTime(2026, 4, 5)),
        'status': 'Open',
        'requestId': 'req-dup',
      });

      final result = await service.addEvent(event, requestId: 'req-dup');
      expect(result.id, equals('evt-dup'));
    });

    test(
      'updateEvent throws exception when event ID is missing or non-existent',
      () async {
        final eventNoId = BusinessEvent(
          name: 'No ID Event',
          startDate: DateTime(2026, 4, 1),
          endDate: DateTime(2026, 4, 5),
        );

        await expectLater(
          service.updateEvent(eventNoId),
          throwsA(isA<Exception>()),
        );

        final eventNotFound = BusinessEvent(
          id: 'evt-missing',
          name: 'Missing Event',
          startDate: DateTime(2026, 4, 1),
          endDate: DateTime(2026, 4, 5),
        );

        await expectLater(
          service.updateEvent(eventNotFound),
          throwsA(isA<Exception>()),
        );
      },
    );

    test('closeEvent updates status to Closed', () async {
      await db.collection('events').doc('evt-open').set({
        'name': 'Open Event',
        'startDate': Timestamp.fromDate(DateTime(2026, 4, 1)),
        'endDate': Timestamp.fromDate(DateTime(2026, 4, 5)),
        'status': 'Open',
      });

      final closed = await service.closeEvent('evt-open');
      expect(closed.status, equals(EventStatus.closed));
      expect(closed.closedAt, isNotNull);
    });

    test('closeEvent throws AppError when event is not found', () async {
      await expectLater(
        service.closeEvent('evt-nonexistent'),
        throwsA(isA<AppError>().having((e) => e.code, 'code', 'missing-event')),
      );
    });

    test('deleteEvent succeeds on clean event', () async {
      await db.collection('events').doc('evt-clean').set({
        'name': 'Clean Event',
        'startDate': Timestamp.fromDate(DateTime(2026, 4, 1)),
        'endDate': Timestamp.fromDate(DateTime(2026, 4, 5)),
      });

      await service.deleteEvent('evt-clean');

      final doc = await db.collection('events').doc('evt-clean').get();
      expect(doc.exists, isFalse);
    });

    test('deleteEvent fails when receipts exist for event', () async {
      await db.collection('events').doc('evt-with-sales').set({
        'name': 'Sales Event',
        'startDate': Timestamp.fromDate(DateTime(2026, 4, 1)),
        'endDate': Timestamp.fromDate(DateTime(2026, 4, 5)),
      });
      await db.collection('receipts').add({
        'eventId': 'evt-with-sales',
        'soldAt': Timestamp.now(),
      });

      await expectLater(
        service.deleteEvent('evt-with-sales'),
        throwsA(isA<Exception>()),
      );
    });
  });
}
