import 'financial_entry.dart';
import 'enums.dart';

class FinancialSummary {
  String? eventId;
  int salesRevenueCents;
  int additionalIncomeCents;
  int operatingExpenseCents;
  int cogsCents;
  int receiptCount;

  FinancialSummary({
    this.eventId,
    required this.salesRevenueCents,
    required this.additionalIncomeCents,
    required this.operatingExpenseCents,
    required this.cogsCents,
    required this.receiptCount,
  });

  @override
  String toString() {
    return "FinancialSummary(eventId: $eventId)";
  }

  int entriesAdditionalIncomeCents(List<FinancialEntry> entries) {
    int total = 0;
    for (final entry in entries) {
      if (entry.eventId == eventId &&
          entry.type == EntryType.additionalIncome) {
        total += entry.amountCents;
      }
    }
    return total;
  }

  int entriesOperatingExpenseCents(List<FinancialEntry> entries) {
    int total = 0;
    for (final entry in entries) {
      if (entry.eventId == eventId &&
          entry.type == EntryType.operatingExpense) {
        total += entry.amountCents;
      }
    }
    return total;
  }

  int totalIncomeCents(int saleIncome, int additionalIncome) {
    return saleIncome + additionalIncome;
  }

  int totalExpensesCents(int cogs, int operatingExpense) {
    return cogs + operatingExpense;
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

  factory FinancialSummary.fromMap(String eventId, Map<String, dynamic> map) {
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
