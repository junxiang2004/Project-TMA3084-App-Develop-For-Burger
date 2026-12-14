import 'package:flutter/material.dart';
import 'package:holly_biz_demo/models/financial_entry.dart';
import 'package:holly_biz_demo/models/receipt.dart';
import 'package:holly_biz_demo/services/sales_service.dart';

import '../../models/business_event.dart';
import 'bar_chart.dart';

import '../../services/business_event_service.dart';
import '../../services/financial_entry_service.dart';
import '../../services/financial_summary_service.dart';

BusinessEventService eventService = BusinessEventService();
FinancialEntryService entryService = FinancialEntryService();
FinancialSummaryService summaryService = FinancialSummaryService();
SalesService salesService = SalesService();

List<EventDailyFinance> dailyFinance({
  required BusinessEvent event,
  required List<Receipt> receipts,
  required List<FinancialEntry> entries,
}) {
  final startDate = DateTime(
    event.startDate.year,
    event.startDate.month,
    event.startDate.day,
  );
  final endDate = DateTime(
    event.endDate.year,
    event.endDate.month,
    event.endDate.day,
  );

  final Map<DateTime, int> incomeCentsByDay = {};
  final Map<DateTime, int> expensesCentsByDay = {};

  for (final receipt in receipts) {
    if (receipt.eventId != event.id) continue;
    if (receipt.status != ReceiptStatus.active) continue;

    final dayKey = DateTime(
      receipt.soldAt.year,
      receipt.soldAt.month,
      receipt.soldAt.day,
    );

    incomeCentsByDay[dayKey] =
        (incomeCentsByDay[dayKey] ?? 0) + receipt.totalRevenueCents();
    expensesCentsByDay[dayKey] =
        (expensesCentsByDay[dayKey] ?? 0) + receipt.totalCostCents();
  }

  for (final entry in entries) {
    if (event.id != null && entry.eventId != event.id) {
      continue;
    }
    final occurredAt = entry.occurredAt;
    final amountCents = entry.amountCents;

    final dayKey = DateTime(occurredAt.year, occurredAt.month, occurredAt.day);

    if (entry.type == EntryType.additionalIncome) {
      incomeCentsByDay[dayKey] = (incomeCentsByDay[dayKey] ?? 0) + amountCents;
    } else if (entry.type == EntryType.operatingExpense) {
      expensesCentsByDay[dayKey] =
          (expensesCentsByDay[dayKey] ?? 0) + amountCents;
    }
  }

  final List<EventDailyFinance> dailyList = [];
  DateTime cursor = startDate;
  while (!cursor.isAfter(endDate)) {
    final int dayIncomeCents = incomeCentsByDay[cursor] ?? 0;
    final int dayExpensesCents = expensesCentsByDay[cursor] ?? 0;

    dailyList.add(
      EventDailyFinance(
        day: cursor,
        income: dayIncomeCents / 100,
        expenses: dayExpensesCents / 100,
      ),
    );
    cursor = cursor.add(const Duration(days: 1));
  }
  return dailyList;
}

class FinancialDashboardPages extends StatefulWidget {
  const FinancialDashboardPages({super.key});

  @override
  State<FinancialDashboardPages> createState() =>
      _FinancialDashboardPagesState();
}

class _FinancialDashboardPagesState extends State<FinancialDashboardPages> {
  BusinessEvent? selectedEvent;

  String _eventLabel(BusinessEvent event) {
    final title = event.name.trim();
    return (title.isEmpty) ? "Unnamed Event" : title;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<List<BusinessEvent>>(
        stream: eventService.getEvents(),
        builder: (context, eventSnapshot) {
          if (eventSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (eventSnapshot.hasError) {
            return Center(child: Text("Error: ${eventSnapshot.error}"));
          }
          final events = eventSnapshot.data ?? [];
          if (events.isEmpty) {
            return const Center(child: Text("No Events available"));
          }

          BusinessEvent? currentEvent;

          for (final event in events) {
            if (event.id == selectedEvent?.id) {
              currentEvent = event;
              break;
            }
          }

          currentEvent ??= events.first;
          final eventId = currentEvent.id;
          if (eventId == null || eventId.isEmpty) {
            return const Center(child: Text("Selected event is missing an ID"));
          }

          String formatRMFromCents(int cents) {
            final isNegative = cents < 0;
            final absCents = cents.abs();
            final ringgit = absCents ~/ 100;
            final sen = (absCents % 100).toString().padLeft(2, '0');
            final formattedRinggit = ringgit.toString().replaceAllMapped(
              RegExp(r'\B(?=(\d{3})+(?!\d))'),
              (match) => ',',
            );

            return '${isNegative ? '-' : ''}RM $formattedRinggit.$sen';
          }

          return StreamBuilder<List<Receipt>>(
            stream: salesService.getReceipts(),
            builder: (context, receiptSnapshot) {
              if (receiptSnapshot.connectionState == ConnectionState.waiting &&
                  !receiptSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (receiptSnapshot.hasError) {
                return Center(
                  child: Text("Receipts error: ${receiptSnapshot.error}"),
                );
              }
              return StreamBuilder(
                stream: entryService.getEntries(eventId),
                builder: (context, entriesSnapshot) {
                  if (entriesSnapshot.connectionState ==
                          ConnectionState.waiting &&
                      !entriesSnapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (entriesSnapshot.hasError) {
                    return Center(
                      child: Text("Entries error: ${entriesSnapshot.error}"),
                    );
                  }

                  return StreamBuilder(
                    stream: summaryService.getSummary(eventId),
                    builder: (context, summarySnapshot) {
                      if (summarySnapshot.connectionState ==
                              ConnectionState.waiting &&
                          !summarySnapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (summarySnapshot.hasError) {
                        return Center(
                          child: Text(
                            "Financial Summary error: ${summarySnapshot.error}",
                          ),
                        );
                      }

                      final receipts =
                          receiptSnapshot.data ?? const <Receipt>[];
                      final entries =
                          entriesSnapshot.data ?? const <FinancialEntry>[];
                      final summary = summarySnapshot.data;
                      final dailyFinanceData = dailyFinance(
                        event: currentEvent!,
                        receipts: receipts,
                        entries: entries,
                      );

                      final sales = summary?.salesRevenueCents ?? 0;
                      final additional = summary?.additionalIncomeCents ?? 0;
                      final operating = summary?.operatingExpenseCents ?? 0;
                      final cogs = summary?.cogsCents ?? 0;

                      final totalIncome = sales + additional;
                      final totalExpenses = operating + cogs;
                      final profit = totalIncome - totalExpenses;

                      return Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              SizedBox(height: 15),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8F9F8),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(0xFFE2E5E2),
                                    width: 1,
                                  ),
                                ),
                                child: DropdownButton<BusinessEvent>(
                                  underline: const SizedBox.shrink(),
                                  isExpanded: true,
                                  value: currentEvent,
                                  items: events.map((event) {
                                    return DropdownMenuItem(
                                      value: event,
                                      child: Text(_eventLabel(event)),
                                    );
                                  }).toList(),
                                  onChanged: (value) {
                                    setState(() {
                                      selectedEvent = value;
                                    });
                                  },
                                ),
                              ),
                              SizedBox(height: 15),
                              Row(
                                //mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Card(
                                      child: Padding(
                                        padding: EdgeInsets.all(10),
                                        child: Column(
                                          children: [
                                            Text(
                                              "Total Revenue",
                                              style: TextStyle(fontSize: 13),
                                            ),
                                            Text(
                                              formatRMFromCents(totalIncome),
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Card(
                                      child: Padding(
                                        padding: EdgeInsets.all(10),
                                        child: Column(
                                          children: [
                                            Text(
                                              "Net Profit",
                                              style: TextStyle(fontSize: 13),
                                            ),
                                            Text(
                                              formatRMFromCents(profit),
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 20),

                              EventFinanceBarChart(
                                data: dailyFinanceData,
                                currencySymbol: "RM",
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
