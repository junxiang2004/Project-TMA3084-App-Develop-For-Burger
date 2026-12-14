import 'package:flutter/material.dart';

import '../../models/financial_entry.dart';
import '../../models/business_event.dart';
import '../../models/financial_summary.dart';

import '../../services/business_event_service.dart';
import '../../services/financial_entry_service.dart';
import '../../services/financial_summary_service.dart';

BusinessEventService eventService = BusinessEventService();
FinancialEntryService entryService = FinancialEntryService();
FinancialSummaryService summaryService = FinancialSummaryService();

class FinancialRecordsPage extends StatefulWidget {
  final String? eventId;
  final String? compareEventId;

  const FinancialRecordsPage({super.key, this.eventId, this.compareEventId});

  @override
  State<FinancialRecordsPage> createState() => _FinancialRecordsPageState();
}

class _FinancialRecordsPageState extends State<FinancialRecordsPage> {
  String _eventLabel(BusinessEvent? event) {
    if (event == null) return "Unknown Event";
    final title = event.name.trim();
    return (title.isEmpty) ? "Unnamed Event" : title;
  }

  String _formatRMFromCents(int cents) {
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

  String _formatDate(DateTime? date) {
    if (date == null) return "";
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return "$day/$month/${date.year}";
  }

  String _eventStatus(EventStatus? status) {
    switch (status) {
      case EventStatus.open:
        return "Open";
      case EventStatus.closed:
        return "Closed";
      case null:
        return "Other";
    }
  }

  String _percentageCalculate(int base, int compare) {
    final percentage = ((base - compare) / compare) * 100;
    if (percentage < 0) {
      return "- ${percentage.toStringAsFixed(2)} %";
    }
    if (percentage > 0) {
      return "+ ${percentage.toStringAsFixed(2)} %";
    }
    return "0.00 %";
  }

  ({
    int incomeCents,
    int operatingCents,
    int totalExpensesCents,
    int profitCents,
    int cogsCents,
  })
  _calculateMetrics(FinancialSummary? summary) {
    final sales = summary?.salesRevenueCents ?? 0;
    final baseAdditional = summary?.additionalIncomeCents ?? 0;
    final baseOperating = summary?.operatingExpenseCents ?? 0;
    final cogs = summary?.cogsCents ?? 0;

    final incomeCents =
        summary?.totalIncomeCents(sales, baseAdditional) ??
        (sales + baseAdditional);
    final operatingCents = baseOperating;

    final totalExpensesCents =
        summary?.totalExpensesCents(cogs, baseOperating) ??
        (cogs + baseOperating);
    final profitCents =
        summary?.profitCents(incomeCents, totalExpensesCents) ??
        (incomeCents - totalExpensesCents);

    return (
      incomeCents: incomeCents,
      operatingCents: operatingCents,
      totalExpensesCents: totalExpensesCents,
      profitCents: profitCents,
      cogsCents: cogs,
    );
  }

  @override
  Widget build(BuildContext context) {
    final eventId = widget.eventId;
    final compareEventId = widget.compareEventId;

    return Scaffold(
      appBar: AppBar(title: Text("Financial Records")),
      body: StreamBuilder<List<BusinessEvent>>(
        stream: eventService.getEvents(),
        builder: (context, eventSnapshot) {
          final events = eventSnapshot.data ?? [];
          if (events.isEmpty) {
            return const Center(child: Text("No Events available"));
          }
          BusinessEvent? baseEvent;
          BusinessEvent? compareEvent;
          for (final event in events) {
            if (event.id == eventId) {
              baseEvent = event;
            }
            if (event.id == compareEventId) {
              compareEvent = event;
            }
          }

          return SingleChildScrollView(
            child: Padding(
              padding: const .all(8),
              child: Column(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            "A • ${_eventLabel(baseEvent)}",
                            style: TextStyle(fontSize: 20),
                          ),
                        ],
                      ),
                      SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            "${_formatDate(baseEvent!.startDate)} - ${_formatDate(baseEvent.endDate)} • ${_eventStatus(baseEvent.status)}",
                          ),
                        ],
                      ),
                    ],
                  ),
                  SizedBox(height: 15),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            "B • ${_eventLabel(compareEvent)}",
                            style: TextStyle(fontSize: 20),
                          ),
                        ],
                      ),
                      SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            "${_formatDate(compareEvent!.startDate)} - ${_formatDate(compareEvent.endDate)} • ${_eventStatus(compareEvent.status)}",
                          ),
                        ],
                      ),
                    ],
                  ),
                  SizedBox(height: 25),
                  StreamBuilder<FinancialSummary?>(
                    stream: summaryService.getSummary(eventId!),
                    builder: (context, summarySnapshotA) {
                      return StreamBuilder(
                        stream: summaryService.getSummary(compareEventId!),
                        builder: (context, summarySnapshotB) {
                          if (summarySnapshotA.connectionState ==
                                  ConnectionState.waiting ||
                              summarySnapshotB.connectionState ==
                                  ConnectionState.waiting) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }

                          if (summarySnapshotA.hasError ||
                              summarySnapshotB.hasError) {
                            final err =
                                summarySnapshotA.error ??
                                summarySnapshotB.error;
                            return Center(child: Text("Error: $err"));
                          }
                          final metricsA = _calculateMetrics(
                            summarySnapshotA.data,
                          );
                          final metricsB = _calculateMetrics(
                            summarySnapshotB.data,
                          );

                          return Column(
                            children: [
                              DataTable(
                                columns: const <DataColumn>[
                                  DataColumn(label: Text("MYR")),
                                  DataColumn(label: Text("A")),
                                  DataColumn(label: Text("B")),
                                ],
                                rows: <DataRow>[
                                  DataRow(
                                    cells: <DataCell>[
                                      DataCell(Text("Income")),
                                      DataCell(
                                        Text(
                                          _formatRMFromCents(
                                            metricsA.incomeCents,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          _formatRMFromCents(
                                            metricsB.incomeCents,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  DataRow(
                                    cells: <DataCell>[
                                      DataCell(Text("Ingredient Used")),
                                      DataCell(
                                        Text(
                                          _formatRMFromCents(
                                            metricsA.cogsCents,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          _formatRMFromCents(
                                            metricsB.cogsCents,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  DataRow(
                                    cells: <DataCell>[
                                      DataCell(Text("Operating Expenses")),
                                      DataCell(
                                        Text(
                                          _formatRMFromCents(
                                            metricsA.operatingCents,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          _formatRMFromCents(
                                            metricsB.operatingCents,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  DataRow(
                                    cells: <DataCell>[
                                      DataCell(Text("Event Profit")),
                                      DataCell(
                                        Text(
                                          _formatRMFromCents(
                                            metricsA.profitCents,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          _formatRMFromCents(
                                            metricsB.profitCents,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              SizedBox(height: 20),

                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text("Income Change"),
                                  Text(
                                    _percentageCalculate(
                                      metricsA.incomeCents,
                                      metricsB.incomeCents,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 15),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text("Profit Change"),
                                  Text(
                                    _percentageCalculate(
                                      metricsA.profitCents,
                                      metricsB.profitCents,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
