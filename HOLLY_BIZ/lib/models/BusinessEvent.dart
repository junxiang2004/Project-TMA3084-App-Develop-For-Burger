import 'package:cloud_firestore/cloud_firestore.dart';

enum EventStatus { Open, Closed }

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
    this.closedAt,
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
      "closedAt": closedAt == null ? null : Timestamp.fromDate(closedAt!),
    };
  }

  factory BusinessEvent.fromMap(String id, Map<String, dynamic> map) {
    return BusinessEvent(
      id: id,
      name: map["name"],
      location: map["location"],
      startDate: (map["startDate"] as Timestamp?)?.toDate(),
      endDate: (map['endDate'] as Timestamp?)?.toDate(),
      status: EventStatus.values.firstWhere(
        (e) => e.name == map["status"],
        orElse: () => EventStatus.Open,
      ),
      closedAt: (map['closedAt'] as Timestamp?)?.toDate(),
    );
  }
}
