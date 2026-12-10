import 'package:flutter/material.dart';

import '../../models/BusinessEvent.dart';
import '../../models/FinancialSummary.dart';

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
      body: SingleChildScrollView(
        child: Column(
          children: [
            Row(
              children: [
                // DropdownButton<BusinessEvent>(
                //   padding: EdgeInsets.all(16),
                //   value: selectedEvent,
                //   icon: const Icon(Icons.keyboard_arrow_down),
                //   items: defaultEvent.map<DropdownMenuItem<BusinessEvent>>( (BusinessEvent name) {
                //     return DropdownMenuItem<BusinessEvent>(
                //       value: name,
                //       child: Text(_eventLabel(name))
                //     );
                //   }).toList(),
                //   onChanged: (BusinessEvent? value) {
                //     setState(() {
                //       selectedEvent = value;
                //     });
                //   }
                // ),
              ],
            ),
            SizedBox(height: 15),
            Card(
              child: Column(
                children: [
                  Text("Total Revenue", style: TextStyle(fontSize: 16)),
                  Text(
                    "RM 0.00",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                  ),
                ],
              ),
            ),
            SizedBox(height: 15),
            Card(
              child: Column(
                children: [
                  Text("Net Profit", style: TextStyle(fontSize: 16)),
                  Text(
                    "RM 0.00",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                  ),
                  Text("Net Profit Margin"),
                ],
              ),
            ),
            SizedBox(height: 15),
            Card(
              child: Column(
                children: [
                  Text("Products Sold", style: TextStyle(fontSize: 16)),
                  Text(
                    "0",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                  ),
                  Text("Across the Selected Events"),
                ],
              ),
            ),
            Card(
              child: Column(
                children: [
                  Text("Operating Expenses", style: TextStyle(fontSize: 16)),
                  Text(
                    "RM 0.00",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                  ),
                ],
              ),
            ),
            Card(
              // Bar chart
            ),
          ],
        ),
      ),
    );
  }
}
