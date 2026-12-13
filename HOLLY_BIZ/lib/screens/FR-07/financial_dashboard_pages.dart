import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/BusinessEvent.dart';

import '../../services/BusinessEventService.dart';
import '../../services/FinancialEntryService.dart';
import '../../services/FinancialSummaryService.dart';

final BusinessEventService eventService = BusinessEventService();
final FinancialEntryService entryService = FinancialEntryService();
final FinancialSummaryService summaryService = FinancialSummaryService();

class FinancialDashboardPages extends StatefulWidget {
  const FinancialDashboardPages({super.key});

  @override
  State<FinancialDashboardPages> createState() =>
      _FinancialDashboardPagesState();
}

class _FinancialDashboardPagesState extends State<FinancialDashboardPages> {
  BusinessEvent? selectedEvent;
  bool isAllEvents = false;

  String _eventLabel(BusinessEvent event) {
    final title = event.name?.trim();
    return (title == null || title.isEmpty) ? "Unnamed Event" : title;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Overview")),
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

          return Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(height: 15),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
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
                                  "RM 0.00",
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
                                  "RM 0.00",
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
                  SizedBox(
                    height: 400,
                    child: BarChart(BarChartData(maxY: 1000, minY: 0)),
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
