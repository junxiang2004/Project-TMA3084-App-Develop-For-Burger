import 'package:cloud_firestore/cloud_firestore.dart';

enum EntryType {additionalIncome, operatingExpense}

class FinancialEntry {
  String? id;
  String? eventId;
  EntryType? type;
  String? label;
  int? amountCents;
  DateTime? occurredAt;

  FinancialEntry({
    this.id,
    this.eventId,
    this.type,
    this.label,
    this.amountCents,
    this.occurredAt
  });

  @override
  String toString() {
    return "FinancialEntry(id: $id, eventId: $eventId, type: $type, label: $label)";
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type?.name,
      'label': label,
      'amountCents': amountCents,
      'occurredAt': occurredAt == null
          ? null
          : Timestamp.fromDate(occurredAt!),
    };
  }

  factory FinancialEntry.fromMap(
      String id, String eventId, Map<String, dynamic> map) {
    return FinancialEntry(
      id: id,
      eventId: eventId,
      type: EntryType.values.firstWhere(
            (e) => e.name == map['type'],
        orElse: () => EntryType.additionalIncome,
      ),
      label: map['label'],
      amountCents: map['amountCents'],
      occurredAt: (map['occurredAt'] as Timestamp?)?.toDate(),
    );
  }
}

final List<FinancialEntry> defaultFinancialEntry = [
  FinancialEntry(id: "Entry-01", eventId: "Event-001", type: EntryType.additionalIncome, label: "Utilities", amountCents: 10000, occurredAt: DateTime(2026, 8, 4)),
  FinancialEntry(id: "Entry-02", eventId: "Event-001", type: EntryType.operatingExpense, label: "Utilities", amountCents: 2000, occurredAt: DateTime(2026, 8, 5)),
];