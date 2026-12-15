import 'package:flutter/material.dart';

import '../../main.dart';

import '../../services/business_event_service.dart';
import '../../services/financial_entry_service.dart';
import '../../services/financial_summary_service.dart';
import 'financial_dashboard_pages.dart';
import 'report_pages.dart';
import '../../models/financial_entry.dart';
import '../../models/business_event.dart';
import '../../models/enums.dart';

BusinessEventService eventService = BusinessEventService();
FinancialEntryService entryService = FinancialEntryService();
FinancialSummaryService summaryService = FinancialSummaryService();

class EventFinancesPage extends StatefulWidget {
  const EventFinancesPage({super.key});

  @override
  State<EventFinancesPage> createState() => _EventFinancesPageState();
}

class _EventFinancesPageState extends State<EventFinancesPage> {
  BusinessEvent? selectedEvent;
  String _eventLabel(BusinessEvent event) {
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

          return Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const FinancialDashboardPages(),
                            ),
                          );
                        },
                        child: Text("+ New Event"),
                      ),
                      TextButton(
                        onPressed: () async {
                          final baseEvent = currentEvent;
                          if (baseEvent?.id == null) return;
                          final availableEvents = events
                              .where((event) => event.id != baseEvent!.id)
                              .toList();
                          if (availableEvents.isEmpty) {
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  "No other events available to compare.",
                                ),
                              ),
                            );
                            return;
                          }
                          BusinessEvent? eventToCompare = availableEvents.first;

                          final confirmedEvent = await showDialog<BusinessEvent>(
                            context: context,
                            builder: (dialogContext) {
                              return StatefulBuilder(
                                builder: (context, setDialogState) {
                                  return AlertDialog(
                                    title: const Text("Compare Event"),
                                    content: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          "Base Event: ${_eventLabel(baseEvent!)}",
                                        ),
                                        SizedBox(height: 15),
                                        DropdownButtonFormField<BusinessEvent>(
                                          initialValue: eventToCompare,
                                          isExpanded: true,
                                          decoration: const InputDecoration(
                                            labelText:
                                                "Select Event To Compare",
                                            border: OutlineInputBorder(),
                                          ),
                                          items: availableEvents.map((event) {
                                            return DropdownMenuItem<
                                              BusinessEvent
                                            >(
                                              value: event,
                                              child: Text(
                                                _eventLabel(event),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            );
                                          }).toList(),
                                          onChanged: (BusinessEvent? value) {
                                            setDialogState(() {
                                              eventToCompare = value;
                                            });
                                          },
                                        ),
                                      ],
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(dialogContext),
                                        child: const Text("Cancel"),
                                      ),
                                      ElevatedButton(
                                        onPressed: eventToCompare == null
                                            ? null
                                            : () => Navigator.pop(
                                                dialogContext,
                                                eventToCompare,
                                              ),
                                        child: const Text("Confirm"),
                                      ),
                                    ],
                                  );
                                },
                              );
                            },
                          );
                          if (confirmedEvent != null && context.mounted) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => FinancialRecordsPage(
                                  eventId: baseEvent!.id,
                                  compareEventId: confirmedEvent.id,
                                ),
                              ),
                            );
                          }
                        },
                        child: Text("Compare Event"),
                      ),
                    ],
                  ),
                  SizedBox(height: 15),
                  Text("Event", style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(height: 5),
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
                  SizedBox(height: 30),
                  StreamBuilder(
                    stream: summaryService.getSummary(currentEvent.id!),
                    builder: (context, summarySnapshot) {
                      if (summarySnapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const CircularProgressIndicator();
                      }

                      if (summarySnapshot.hasError) {
                        return Text("Summary Error: ${summarySnapshot.error}");
                      }

                      final summary = summarySnapshot.data;
                      final sales = summary?.salesRevenueCents ?? 0;
                      final additional = summary?.additionalIncomeCents ?? 0;
                      final baseOperating = summary?.operatingExpenseCents ?? 0;
                      final cogs = summary?.cogsCents ?? 0;

                      return StreamBuilder(
                        stream: entryService.getEntries(currentEvent!.id!),
                        builder: (context, entrySnapshot) {
                          if (entrySnapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const CircularProgressIndicator();
                          }

                          if (entrySnapshot.hasError) {
                            return Text("Entry Error: ${entrySnapshot.error}");
                          }

                          final totalIncome = sales + additional;
                          final totalExpenses = cogs + baseOperating;
                          final profit = totalIncome - totalExpenses;

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("Current Event Profits"),
                              SizedBox(height: 5),
                              Text(
                                _formatRMFromCents(profit),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 30,
                                ),
                              ),
                              SizedBox(height: 25),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text("Income"),
                                  Text(_formatRMFromCents(totalIncome)),
                                ],
                              ),
                              Divider(
                                color: Colors.grey,
                                thickness: 1,
                                height: 30,
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text("Ingredients used"),
                                  Text(_formatRMFromCents(cogs)),
                                ],
                              ),
                              Divider(
                                color: Colors.grey,
                                thickness: 1,
                                height: 30,
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text("Operating expenses"),
                                  Text(_formatRMFromCents(totalExpenses)),
                                ],
                              ),
                              Divider(
                                color: Colors.grey,
                                thickness: 1,
                                height: 30,
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                  ElevatedButton(
                    onPressed: () {
                      addEntry(currentEvent!);
                    },
                    child: Text("+ Add Entry"),
                  ),
                  SizedBox(height: 10),
                  TextButton(
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              EventEntriesPage(eventId: currentEvent!.id),
                        ),
                      );
                      if (!mounted) return;
                      setState(() {});
                    },
                    child: Text("View All Entries >"),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const MyApp()),
                      );
                    },
                    child: Text("Close Event"),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> addEntry(BusinessEvent event) async {
    final eventId = event.id;
    if (eventId == null || eventId.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("No Event Selected")));
      return;
    }

    final labelController = TextEditingController();
    final amountController = TextEditingController();
    EntryType selectedType = EntryType.additionalIncome;
    String? errorText;
    bool isSaving = false;
    DateTime? selectedDate;

    try {
      final bool? created = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              Future<void> pickDate() async {
                final DateTime? picked = await showDatePicker(
                  context: context,
                  initialDate: selectedDate ?? DateTime.now(),
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );

                if (picked != null && picked != selectedDate) {
                  setDialogState(() {
                    selectedDate = picked;
                  });
                }
              }

              return AlertDialog(
                title: const Text("Add Financial Entry"),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: labelController,
                        enabled: !isSaving,
                        decoration: const InputDecoration(labelText: "Label"),
                      ),
                      SizedBox(height: 15),
                      DropdownButtonFormField<EntryType>(
                        initialValue: selectedType,
                        decoration: const InputDecoration(
                          labelText: "Entry Type",
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: EntryType.additionalIncome,
                            child: Text("Additional Income"),
                          ),
                          DropdownMenuItem(
                            value: EntryType.operatingExpense,
                            child: Text("Operating Expense"),
                          ),
                        ],
                        onChanged: isSaving
                            ? null
                            : (EntryType? value) {
                                if (value != null) {
                                  setDialogState(() {
                                    selectedType = value;
                                  });
                                }
                              },
                      ),
                      SizedBox(height: 15),
                      TextField(
                        controller: amountController,
                        enabled: !isSaving,
                        decoration: InputDecoration(
                          labelText: "Amount (RM)",
                          errorText: errorText,
                        ),
                      ),
                      SizedBox(height: 20),
                      ListTile(
                        leading: const Icon(Icons.calendar_today),
                        title: Text(
                          selectedDate == null
                              ? "Select date for entry"
                              : "Entry Date ${selectedDate!.day}/${selectedDate!.month}/${selectedDate!.year}",
                        ),
                        onTap: pickDate,
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isSaving
                        ? null
                        : () => Navigator.pop(dialogContext, false),
                    child: const Text("Cancel"),
                  ),
                  ElevatedButton(
                    onPressed: isSaving
                        ? null
                        : () async {
                            final parseRm = double.tryParse(
                              amountController.text.trim(),
                            );
                            if (parseRm == null || parseRm <= 0) {
                              setDialogState(() {
                                errorText =
                                    "Enter a Valid Amount Greater than 0";
                              });
                              return;
                            }

                            setDialogState(() {
                              errorText = null;
                              isSaving = true;
                            });

                            final amountCents = (parseRm * 100).round();
                            final trimmedLabel = labelController.text.trim();

                            final newEntry = FinancialEntry(
                              id: "Entry-${DateTime.now().millisecondsSinceEpoch}",
                              eventId: eventId,
                              type: selectedType,
                              label: trimmedLabel.isEmpty
                                  ? "Untitled Entry"
                                  : trimmedLabel,
                              amountCents: amountCents,
                              occurredAt: selectedDate ?? DateTime.now(),
                            );

                            try {
                              await entryService.addEntry(newEntry);
                              await summaryService.applyEntryToSummary(
                                eventId: eventId,
                                type: selectedType,
                                amountCents: amountCents,
                              );
                              if (dialogContext.mounted) {
                                Navigator.pop(dialogContext, true);
                              }
                            } catch (e) {
                              if (dialogContext.mounted) {
                                setDialogState(() {
                                  isSaving = false;
                                  errorText = "Failed to save entry: $e";
                                });
                              }
                            }
                          },
                    child: isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text("Save"),
                  ),
                ],
              );
            },
          );
        },
      );
      if (created == true && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text("Entry added")));
      }
    } finally {
      labelController.dispose();
      amountController.dispose();
    }
  }
}

class EventEntriesPage extends StatefulWidget {
  final String? eventId;

  const EventEntriesPage({super.key, this.eventId});

  @override
  State<EventEntriesPage> createState() => _EventEntriesPageState();
}

class _EventEntriesPageState extends State<EventEntriesPage> {
  String _eventLabel(BusinessEvent? event) {
    if (event == null) return "Unknown Event";
    final title = event.name.trim();
    return (title.isEmpty) ? "Unnamed Event" : title;
  }

  String _entryTypeLabel(EntryType? type) {
    switch (type) {
      case EntryType.additionalIncome:
        return "Additional Income";
      case EntryType.operatingExpense:
        return "Operating Expense";
      case null:
        return "Other";
    }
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

  @override
  Widget build(BuildContext context) {
    final eventId = widget.eventId;

    return Scaffold(
      appBar: AppBar(title: const Text("All Entries")),
      floatingActionButton: eventId == null
          ? null
          : FloatingActionButton(
              onPressed: () {
                addEntry();
              },
              tooltip: "Add Entry",
              child: const Icon(Icons.add),
            ),

      body: eventId == null
          ? const Center(child: Text("No Event Selected"))
          : StreamBuilder<List<BusinessEvent>>(
              stream: eventService.getEvents(),
              builder: (context, eventSnapshot) {
                BusinessEvent? event;
                if (eventSnapshot.hasData) {
                  for (final item in eventSnapshot.data!) {
                    if (item.id == eventId) {
                      event = item;
                      break;
                    }
                  }
                }
                return StreamBuilder<List<FinancialEntry>>(
                  stream: entryService.getEntries(eventId),
                  builder: (context, entrySnapshot) {
                    if (entrySnapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (entrySnapshot.hasError) {
                      return Center(
                        child: Text("Error: ${entrySnapshot.error}"),
                      );
                    }
                    final entries = entrySnapshot.data ?? [];

                    return Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(height: 15),
                            Text(
                              _eventLabel(event),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 20,
                              ),
                            ),
                            SizedBox(height: 10),
                            if (entries.isEmpty)
                              const Text("No entries found for this event.")
                            else
                              ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: entries.length,
                                itemBuilder: (context, index) {
                                  final entry = entries[index];
                                  final isIncome =
                                      entry.type == EntryType.additionalIncome;
                                  final amountText = _formatRMFromCents(
                                    entry.amountCents,
                                  );
                                  final dateText = _formatDate(
                                    entry.occurredAt,
                                  );
                                  final subtitleParts = [
                                    _entryTypeLabel(entry.type),
                                    if (dateText.isNotEmpty) dateText,
                                  ];

                                  return Column(
                                    children: [
                                      SizedBox(height: 10),
                                      ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        title: Text(
                                          entry.label?.trim().isNotEmpty == true
                                              ? entry.label!.trim()
                                              : "Untitled Entry",
                                        ),
                                        subtitle: Text(
                                          subtitleParts.join(" • "),
                                        ),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              isIncome
                                                  ? "+ $amountText"
                                                  : "- $amountText",
                                              style: TextStyle(
                                                color: isIncome
                                                    ? Colors.green
                                                    : Colors.red,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 14,
                                              ),
                                            ),
                                            SizedBox(width: 5),
                                            Column(
                                              mainAxisSize: MainAxisSize.min,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                IconButton(
                                                  icon: const Icon(
                                                    Icons.edit,
                                                    color: Colors.green,
                                                    size: 18,
                                                  ),
                                                  tooltip: "Edit",
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  padding: EdgeInsets.zero,
                                                  constraints:
                                                      const BoxConstraints(
                                                        minWidth: 32,
                                                        minHeight: 28,
                                                      ),
                                                  onPressed: () async {
                                                    final editedEntry =
                                                        await _editEntry(
                                                          context,
                                                          id: entry.id,
                                                          eventId:
                                                              entry.eventId,
                                                          type: entry.type,
                                                          label: entry.label,
                                                          amountCents:
                                                              entry.amountCents,
                                                          occurredAt:
                                                              entry.occurredAt,
                                                        );

                                                    if (editedEntry == null ||
                                                        !context.mounted)
                                                      return;

                                                    try {
                                                      await entryService
                                                          .updateEntry(
                                                            editedEntry,
                                                          );
                                                    } catch (e) {
                                                      if (!context.mounted)
                                                        return;
                                                      ScaffoldMessenger.of(
                                                        context,
                                                      ).showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                            "Failed to update Entry: $e",
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  },
                                                ),
                                                IconButton(
                                                  icon: const Icon(
                                                    Icons.delete,
                                                    color: Colors.red,
                                                    size: 18,
                                                  ),
                                                  tooltip: "Delete",
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  padding: EdgeInsets.zero,
                                                  constraints:
                                                      const BoxConstraints(
                                                        minWidth: 32,
                                                        minHeight: 28,
                                                      ),
                                                  onPressed: () async {
                                                    final amountCents =
                                                        entry.amountCents;
                                                    try {
                                                      await entryService
                                                          .deleteEntry(
                                                            eventId,
                                                            entry.id,
                                                          );
                                                      await summaryService
                                                          .revertEntryFromSummary(
                                                            eventId: eventId,
                                                            type: entry.type,
                                                            amountCents:
                                                                amountCents,
                                                          );
                                                    } catch (e) {
                                                      if (!context.mounted)
                                                        return;
                                                      ScaffoldMessenger.of(
                                                        context,
                                                      ).showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                            "Failed to delete Entry: $e",
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  },
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }

  Future<void> addEntry() async {
    final eventId = widget.eventId;
    if (eventId == null || eventId.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("No Event Selected")));
      return;
    }

    final labelController = TextEditingController();
    final amountController = TextEditingController();
    EntryType selectedType = EntryType.additionalIncome;
    String? errorText;
    bool isSaving = false;
    DateTime? selectedDate;

    try {
      final bool? created = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              Future<void> pickDate() async {
                final DateTime? picked = await showDatePicker(
                  context: context,
                  initialDate: selectedDate ?? DateTime.now(),
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );

                if (picked != null && picked != selectedDate) {
                  setDialogState(() {
                    selectedDate = picked;
                  });
                }
              }

              return AlertDialog(
                title: const Text("Add Financial Entry"),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: labelController,
                        enabled: !isSaving,
                        decoration: const InputDecoration(labelText: "Label"),
                      ),
                      const SizedBox(height: 15),
                      DropdownButtonFormField<EntryType>(
                        initialValue: selectedType,
                        decoration: const InputDecoration(
                          labelText: "Entry Type",
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: EntryType.additionalIncome,
                            child: Text("Additional Income"),
                          ),
                          DropdownMenuItem(
                            value: EntryType.operatingExpense,
                            child: Text("Operating Expense"),
                          ),
                        ],
                        onChanged: isSaving
                            ? null
                            : (EntryType? value) {
                                if (value != null) {
                                  setDialogState(() {
                                    selectedType = value;
                                  });
                                }
                              },
                      ),
                      const SizedBox(height: 15),
                      TextField(
                        controller: amountController,
                        enabled: !isSaving,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: "Amount (RM)",
                          errorText: errorText,
                        ),
                      ),
                      const SizedBox(height: 20),
                      ListTile(
                        enabled: !isSaving,
                        leading: const Icon(Icons.calendar_today),
                        title: Text(
                          selectedDate == null
                              ? "Select date for entry"
                              : "Entry Date ${selectedDate!.day}/${selectedDate!.month}/${selectedDate!.year}",
                        ),
                        onTap: pickDate,
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isSaving
                        ? null
                        : () => Navigator.pop(dialogContext, false),
                    child: const Text("Cancel"),
                  ),
                  ElevatedButton(
                    onPressed: isSaving
                        ? null
                        : () async {
                            final parsedRM = double.tryParse(
                              amountController.text.trim(),
                            );
                            if (parsedRM == null || parsedRM <= 0) {
                              setDialogState(() {
                                errorText =
                                    "Enter a valid amount greater than 0";
                              });
                              return;
                            }

                            setDialogState(() {
                              errorText = null;
                              isSaving = true;
                            });

                            final amountCents = (parsedRM * 100).round();
                            final trimmedLabel = labelController.text.trim();
                            final entryDate = selectedDate == null
                                ? DateTime.now()
                                : DateTime(
                                    selectedDate!.year,
                                    selectedDate!.month,
                                    selectedDate!.day,
                                  );

                            final newEntry = FinancialEntry(
                              id: "Entry-${DateTime.now().millisecondsSinceEpoch}",
                              eventId: eventId,
                              type: selectedType,
                              label: trimmedLabel.isEmpty
                                  ? "Untitled Entry"
                                  : trimmedLabel,
                              amountCents: amountCents,
                              occurredAt: entryDate,
                            );

                            try {
                              await entryService.addEntry(newEntry);
                              await summaryService.applyEntryToSummary(
                                eventId: eventId,
                                type: selectedType,
                                amountCents: amountCents,
                              );
                              if (dialogContext.mounted) {
                                Navigator.pop(dialogContext, true);
                              }
                            } catch (e) {
                              if (dialogContext.mounted) {
                                setDialogState(() {
                                  isSaving = false;
                                  errorText = "Failed to save entry: $e";
                                });
                              }
                            }
                          },
                    child: isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text("Save"),
                  ),
                ],
              );
            },
          );
        },
      );
      if (created == true && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text("Entry added")));
      }
    } finally {
      labelController.dispose();
      amountController.dispose();
    }
  }

  Future<FinancialEntry?> _editEntry(
    BuildContext context, {
    String? id,
    String? eventId,
    EntryType? type,
    String? label,
    int? amountCents,
    DateTime? occurredAt,
  }) {
    final labelController = TextEditingController(text: label);
    final amountText = amountCents != null
        ? (amountCents / 100).toString()
        : '';
    final amountController = TextEditingController(text: amountText);
    EntryType? selectedType = type;
    DateTime selectedDate = occurredAt ?? DateTime.now();
    String? errorText;

    String formatDate(DateTime dt) {
      final y = dt.year.toString().padLeft(4, '0');
      final m = dt.month.toString().padLeft(2, '0');
      final d = dt.day.toString().padLeft(2, '0');
      return '$y-$m-$d';
    }

    return showDialog<FinancialEntry>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> pickDate() async {
              final picked = await showDatePicker(
                context: context,
                initialDate: selectedDate,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null) {
                setDialogState(() {
                  // Preserves existing time-of-day if present
                  selectedDate = DateTime(
                    picked.year,
                    picked.month,
                    picked.day,
                    selectedDate.hour,
                    selectedDate.minute,
                  );
                });
              }
            }

            return AlertDialog(
              title: const Text('Edit Financial Entry'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: labelController,
                      decoration: const InputDecoration(labelText: 'Label'),
                    ),
                    const SizedBox(height: 15),
                    DropdownButtonFormField<EntryType>(
                      initialValue: selectedType,
                      decoration: const InputDecoration(
                        labelText: 'Entry Type',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: EntryType.additionalIncome,
                          child: Text('Additional Income'),
                        ),
                        DropdownMenuItem(
                          value: EntryType.operatingExpense,
                          child: Text('Operating Expense'),
                        ),
                      ],
                      onChanged: (EntryType? value) {
                        if (value != null) {
                          setDialogState(() {
                            selectedType = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 15),
                    TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Amount (RM)',
                        errorText: errorText,
                      ),
                    ),
                    const SizedBox(height: 15),
                    InkWell(
                      onTap: pickDate,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Date',
                          suffixIcon: Icon(Icons.calendar_today),
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(formatDate(selectedDate)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final parsedRM = double.tryParse(
                      amountController.text.trim(),
                    );
                    if (parsedRM == null || parsedRM <= 0) {
                      setDialogState(() {
                        errorText = "Enter a valid amount greater than 0";
                      });
                      return;
                    }
                    final amountCents = (parsedRM * 100).round();
                    final trimmedLabel = labelController.text.trim();

                    final editedEntry = FinancialEntry(
                      id: id!,
                      eventId: eventId!,
                      type: selectedType!,
                      label: trimmedLabel,
                      amountCents: amountCents,
                      occurredAt: selectedDate,
                    );

                    Navigator.of(dialogContext).pop(editedEntry);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
