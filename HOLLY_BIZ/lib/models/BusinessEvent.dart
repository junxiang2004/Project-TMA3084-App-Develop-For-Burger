import 'package:cloud_firestore/cloud_firestore.dart';

enum EventStatus {Open, Closed}

class BusinessEvent {
  String? id;
  String? name;
  String? location;
  DateTime? startDate;
  DateTime? endDate;
  EventStatus? status;
  DateTime? closedAt;

  BusinessEvent({
    this.id,
    this.name,
    this.location,
    this.startDate,
    this.endDate,
    this.status,
    this.closedAt
  });

  @override
  String toString() {
    return "BusinessEvent(id: $id, name: $name, location: $location, status: $status)";
  }

  Map<String, dynamic> toMap() {
    return {
      "name": name,
      "location": location,
      "startDate": startDate == null ? null : Timestamp.fromDate(startDate!),
      "endDate": endDate == null ? null : Timestamp.fromDate(endDate!),
      "status": status?.name,
      "closedAt": closedAt == null ? null : Timestamp.fromDate(closedAt!)
    };
  }

  factory BusinessEvent.fromMap(String id, Map<String, dynamic> map) {
    return BusinessEvent(
      id: id,
      name: map["name"],
      location: map["location"],
      startDate: (map["startDate"] as Timestamp?)?.toDate(),
      endDate: (map['endDate'] as Timestamp?)?.toDate(),
      status: EventStatus.values.firstWhere((e) => e.name == map["status"], orElse: () => EventStatus.Open),
      closedAt: (map['closedAt'] as Timestamp?)?.toDate()
    );
  }
}

final List<BusinessEvent> defaultEvent = [
  BusinessEvent(id: "Event-001", name: "Kuching Festival Event", location: "Kuching", startDate: DateTime(2026, 7, 31, 19), endDate: DateTime(2026, 8, 31, 19), status: EventStatus.Closed, closedAt: null),
  BusinessEvent(id: "Event-002", name: "Testing Event 1", location: "Test Location 1", startDate: DateTime(2026, 8, 12, 18), endDate: DateTime(2026, 8, 29, 21), status: EventStatus.Open, closedAt: null),
  BusinessEvent(id: "Event-003", name: "Testing Event 2", location: "Test Location 2", startDate: DateTime(2026, 8, 13, 16), endDate: DateTime(2026, 8, 30, 20), status: EventStatus.Open, closedAt: null),
];