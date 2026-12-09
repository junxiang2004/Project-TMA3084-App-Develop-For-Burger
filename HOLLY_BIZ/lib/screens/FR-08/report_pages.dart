import 'package:flutter/material.dart';
import '../../models/FinancialEntry.dart';
import '../../models/BusinessEvent.dart';
import '../../models/FinancialSummary.dart';

class FinancialRecordsPage extends StatefulWidget {
  final String? eventId;
  final String? compareEventId;

  FinancialRecordsPage ({
    super.key,
    this.eventId,
    this.compareEventId
  });

  @override
  State<FinancialRecordsPage> createState() => _FinancialRecordsPageState();
}

class _FinancialRecordsPageState extends State<FinancialRecordsPage> {
  BusinessEvent? _eventById(String? id) {
    if (id == null) return null;
    for (final event in defaultEvent) {
      if (event.id == id) {
        return event;
      }
    }
    return null;
  }

  String _eventLabel(BusinessEvent? event) {
    if (event == null) return "Unknown Event";
    final title = event.name?.trim();
    return (title == null || title.isEmpty) ? "Unnamed Event" : title;
  }

  FinancialSummary? _summaryForEvent(BusinessEvent? event) {
    if (event?.id == null) return null;
    for (final item in defaultFinancialSummary) {
      if(item.eventId == event!.id) {
        return item;
      }
    }
  }

  String _formatRMFromCents(int cents) {
    final isNegative = cents < 0;
    final absCents = cents.abs();
    final ringgit = absCents ~/ 100;
    final sen = (absCents % 100).toString().padLeft(2, '0');
    final formattedRinggit = ringgit.toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
            (match) => ','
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
      case EventStatus.Open:
        return "Open";
      case EventStatus.Closed:
        return "Closed";
      case null:
        return "Other";
    }
  }

  @override
  Widget build(BuildContext context) {
    final event = _eventById(widget.eventId);
    final compareEvent = _eventById(widget.compareEventId);

    final summaryEvent = _summaryForEvent(event);
    final summaryCompareEvent = _summaryForEvent(compareEvent);

    final salesEvent = summaryEvent?.salesRevenueCents ?? 0;
    final baseAdditionalEvent = summaryEvent?.additionalIncomeCents ?? 0;
    final baseOperatingCentsEvent = summaryEvent?.operatingExpenseCents ?? 0;
    final cogsCentsEvent = summaryEvent?.cogsCents ?? 0;

    final incomeCentsEvent = summaryEvent?.totalIncomeCents(salesEvent, baseAdditionalEvent, entries: defaultFinancialEntry) ?? (salesEvent + baseAdditionalEvent);
    final operatingCentsEvent = baseOperatingCentsEvent + (summaryEvent?.entriesOperatingExpenseCents(defaultFinancialEntry) ?? 0);

    final totalExpensesCentsEvent = summaryEvent?.totalExpensesCents(cogsCentsEvent, baseOperatingCentsEvent, entries: defaultFinancialEntry) ?? (cogsCentsEvent + operatingCentsEvent);
    final profitCentsEvent = summaryEvent?.profitCents(incomeCentsEvent, totalExpensesCentsEvent) ?? (incomeCentsEvent - totalExpensesCentsEvent);

    final receiptCountEvent = summaryEvent?.receiptCount ?? 0;

    final salesCompareEvent = summaryCompareEvent?.salesRevenueCents ?? 0;
    final baseAdditionalCompareEvent = summaryCompareEvent?.additionalIncomeCents ?? 0;
    final baseOperatingCentsCompareEvent = summaryCompareEvent?.operatingExpenseCents ?? 0;
    final cogsCentsCompareEvent = summaryCompareEvent?.cogsCents ?? 0;

    final incomeCentsCompareEvent = summaryCompareEvent?.totalIncomeCents(salesCompareEvent, baseAdditionalCompareEvent, entries: defaultFinancialEntry) ?? (salesCompareEvent + baseAdditionalCompareEvent);
    final operatingCentsCompareEvent = baseOperatingCentsCompareEvent + (summaryCompareEvent?.entriesOperatingExpenseCents(defaultFinancialEntry) ?? 0);

    final totalExpensesCentsCompareEvent = summaryCompareEvent?.totalExpensesCents(cogsCentsCompareEvent, baseOperatingCentsCompareEvent, entries: defaultFinancialEntry) ?? (cogsCentsCompareEvent + operatingCentsCompareEvent);
    final profitCentsCompareEvent = summaryCompareEvent?.profitCents(incomeCentsCompareEvent, totalExpensesCentsCompareEvent) ?? (incomeCentsCompareEvent - totalExpensesCentsCompareEvent);

    final receiptCountCompareEvent = summaryCompareEvent?.receiptCount ?? 0;

    final incomeChangePercentage = ((incomeCentsEvent - incomeCentsCompareEvent) / incomeCentsCompareEvent) * 100;
    final profitChangePercentage = ((profitCentsEvent - profitCentsCompareEvent) / profitCentsCompareEvent) * 100;

    return Scaffold(
      appBar: AppBar(
        title: Text("Financial Records"),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const .all(8),
          child: Column(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text("A • ${_eventLabel(event)}", style: TextStyle(fontSize: 20),),
                    ],
                  ),
                  SizedBox(height: 2),
                  Row(
                    children: [
                      Text("${_formatDate(event!.startDate)} - ${_formatDate(event.endDate)} • ${_eventStatus(event.status)}"),
                    ],
                  )
                ],
              ),
              SizedBox(height: 15),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text("B • ${_eventLabel(compareEvent)}", style: TextStyle(fontSize: 20),),
                    ],
                  ),
                  SizedBox(height: 2),
                  Row(
                    children: [
                      Text("${_formatDate(compareEvent!.startDate)} - ${_formatDate(compareEvent.endDate)} • ${_eventStatus(compareEvent.status)}"),
                    ],
                  )
                ],
              ),
              SizedBox(height: 25),
              DataTable(
                  columns: const <DataColumn>[
                    DataColumn(label: Text("MYR")),
                    DataColumn(label: Text("A")),
                    DataColumn(label: Text("B")),
                  ],
                  rows: <DataRow> [
                    DataRow(
                        cells: <DataCell> [
                          DataCell(Text("Income")),
                          DataCell(Text(_formatRMFromCents(incomeCentsEvent))),
                          DataCell(Text(_formatRMFromCents(incomeCentsCompareEvent)))
                        ]
                    ),
                    DataRow(
                        cells: <DataCell> [
                          DataCell(Text("Ingredient Used")),
                          DataCell(Text(_formatRMFromCents(cogsCentsEvent))),
                          DataCell(Text(_formatRMFromCents(cogsCentsCompareEvent)))
                        ]
                    ),
                    DataRow(
                        cells: <DataCell> [
                          DataCell(Text("Operating Expenses")),
                          DataCell(Text(_formatRMFromCents(operatingCentsEvent))),
                          DataCell(Text(_formatRMFromCents(operatingCentsCompareEvent)))
                        ]
                    ),
                    DataRow(
                        cells: <DataCell> [
                          DataCell(Text("Event Profit")),
                          DataCell(Text(_formatRMFromCents(profitCentsEvent))),
                          DataCell(Text(_formatRMFromCents(profitCentsCompareEvent)))
                        ]
                    ),
                  ]
              ),
              SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Income Change"),
                  Text(incomeChangePercentage > 0 ? "+ ${incomeChangePercentage.toStringAsFixed(2)} %" : "- ${incomeChangePercentage.abs().toStringAsFixed(2)} %")
                ],
              ),
              SizedBox(height: 15),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Profit Change"),
                  Text(profitChangePercentage > 0 ? "+ ${profitChangePercentage.toStringAsFixed(2)} %" : "- ${profitChangePercentage.abs().toStringAsFixed(2)} %")
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}