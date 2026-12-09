import 'FinancialEntry.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FinancialSummary {
  String? eventId;
  int? salesRevenueCents;
  int? additionalIncomeCents;
  int? operatingExpenseCents;
  int? cogsCents;
  int? receiptCount;

  FinancialSummary({
    this.eventId,
    this.salesRevenueCents,
    this.additionalIncomeCents,
    this.operatingExpenseCents,
    this.cogsCents,
    this.receiptCount
  });

  @override
  String toString() {
    return "FinancialSummary(eventId: $eventId)";
  }

  int entriesAdditionalIncomeCents(List<FinancialEntry> entries) {
    int total = 0;
    for (final entry in entries) {
      if (entry.eventId == eventId && entry.type == EntryType.additionalIncome) {
        total += entry.amountCents ?? 0;
      }
    }
    return total;
  }

  int entriesOperatingExpenseCents(List<FinancialEntry> entries) {
    int total = 0;
    for (final entry in entries) {
      if (entry.eventId == eventId && entry.type == EntryType.operatingExpense) {
        total += entry.amountCents ?? 0;
      }
    }
    return total;
  }

  int totalIncomeCents(int saleIncome, int additionalIncome, {List<FinancialEntry> entries = const []}) {
    return saleIncome + additionalIncome + entriesAdditionalIncomeCents(entries);
  }

  int totalExpensesCents(int cogs, int operatingExpense, {List<FinancialEntry> entries = const []}) {
    return cogs + operatingExpense + entriesOperatingExpenseCents(entries);
  }

  int profitCents(int profits, int expenses) {
    return profits - expenses;
  }

  Map<String, dynamic> toMap() {
    return {
      'salesRevenueCents': salesRevenueCents,
      'additionalIncomeCents': additionalIncomeCents,
      'operatingExpenseCents': operatingExpenseCents,
      'cogsCents': cogsCents,
      'receiptCount': receiptCount,
    };
  }

  factory FinancialSummary.fromMap(
      String eventId, Map<String, dynamic> map) {
    return FinancialSummary(
      eventId: eventId,
      salesRevenueCents: map['salesRevenueCents'],
      additionalIncomeCents: map['additionalIncomeCents'],
      operatingExpenseCents: map['operatingExpenseCents'],
      cogsCents: map['cogsCents'],
      receiptCount: map['receiptCount'],
    );
  }
}

final List<FinancialSummary> defaultFinancialSummary = [
  FinancialSummary(eventId: "Event-001", salesRevenueCents: 178012, additionalIncomeCents: 9000, operatingExpenseCents: 50000, cogsCents: 70000, receiptCount: 30),
  FinancialSummary(eventId: "Event-002", salesRevenueCents: 92000, additionalIncomeCents: 0, operatingExpenseCents: 20000, cogsCents: 40000, receiptCount: 20),
  FinancialSummary(eventId: "Event-003", salesRevenueCents: 140000, additionalIncomeCents: 8000, operatingExpenseCents: 30000, cogsCents: 50000, receiptCount: 25),
];