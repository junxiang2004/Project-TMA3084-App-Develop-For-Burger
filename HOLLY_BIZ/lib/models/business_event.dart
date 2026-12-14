enum EventStatus { open, closed }

class BusinessEvent {
  String? id;
  String name;
  String? location;
  DateTime startDate;
  DateTime endDate;
  EventStatus status;
  DateTime? closedAt;

  BusinessEvent({
    this.id,
    required this.name,
    this.location,
    required this.startDate,
    required this.endDate,
    this.status = EventStatus.open,
    this.closedAt,
  });
}
