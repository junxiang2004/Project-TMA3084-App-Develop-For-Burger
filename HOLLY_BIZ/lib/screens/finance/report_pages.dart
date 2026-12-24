import 'package:flutter/material.dart';

import '../../models/business_event.dart';
import '../../models/financial_summary.dart';
import '../../models/enums.dart';

import '../../services/app_store.dart';

import 'package:provider/provider.dart';

import '../../widgets/formatters.dart';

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

  double _percentageCalculate(int base, int compare) {
    if (compare == 0) {
      return 0;
    }
    return ((base - compare) / compare) * 100;
  }

  String _formatPercentage(double percentage) {
    if (percentage < 0) {
      return "- ${percentage.abs().toStringAsFixed(2)} %";
    }
    if (percentage > 0) {
      return "+ ${percentage.abs().toStringAsFixed(2)} %";
    }
    return "0.00 %";
  }

  Color _percentageColor(double percentage, BuildContext context) {
    if (percentage > 0) return Colors.green;
    if (percentage < 0) return Colors.red;
    return Theme.of(context).colorScheme.onSurfaceVariant;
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
    final appStore = context.read<AppStore>();
    final eventId = widget.eventId;
    final compareEventId = widget.compareEventId;

    return Scaffold(
      appBar: AppBar(title: Text("Financial Records")),
      body: StreamBuilder<List<BusinessEvent>>(
        stream: appStore.eventService.getEvents(),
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
                    stream: appStore.summaryService.getSummary(eventId!),
                    builder: (context, summarySnapshotA) {
                      return StreamBuilder(
                        stream: appStore.summaryService.getSummary(
                          compareEventId!,
                        ),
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
                          final incomePercentage = _percentageCalculate(
                            metricsA.incomeCents,
                            metricsB.incomeCents,
                          );
                          final profitPercentage = _percentageCalculate(
                            metricsA.profitCents,
                            metricsB.profitCents,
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
                                        Text(formatMoney(metricsA.incomeCents)),
                                      ),
                                      DataCell(
                                        Text(formatMoney(metricsB.incomeCents)),
                                      ),
                                    ],
                                  ),
                                  DataRow(
                                    cells: <DataCell>[
                                      DataCell(Text("Ingredient Used")),
                                      DataCell(
                                        Text(formatMoney(metricsA.cogsCents)),
                                      ),
                                      DataCell(
                                        Text(formatMoney(metricsB.cogsCents)),
                                      ),
                                    ],
                                  ),
                                  DataRow(
                                    cells: <DataCell>[
                                      DataCell(Text("Operating Expenses")),
                                      DataCell(
                                        Text(
                                          formatMoney(metricsA.operatingCents),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          formatMoney(metricsB.operatingCents),
                                        ),
                                      ),
                                    ],
                                  ),
                                  DataRow(
                                    cells: <DataCell>[
                                      DataCell(Text("Event Profit")),
                                      DataCell(
                                        Text(formatMoney(metricsA.profitCents)),
                                      ),
                                      DataCell(
                                        Text(formatMoney(metricsB.profitCents)),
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
                                    _formatPercentage(incomePercentage),
                                    style: TextStyle(
                                      color: _percentageColor(
                                        incomePercentage,
                                        context,
                                      ),
                                      fontWeight: FontWeight.w600,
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
                                    _formatPercentage(profitPercentage),
                                    style: TextStyle(
                                      color: _percentageColor(
                                        profitPercentage,
                                        context,
                                      ),
                                      fontWeight: FontWeight.w600,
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
