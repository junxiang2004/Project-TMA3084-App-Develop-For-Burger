import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../FR-07/financial_dashboard_pages.dart';
import '../FR-08/report_pages.dart';
import '../../models/FinancialEntry.dart';
import '../../models/BusinessEvent.dart';
import '../../models/FinancialSummary.dart';

import '../../services/firebase_services.dart';

final FirebaseServices firebaseService = FirebaseServices();

class EventFinancesPage extends StatefulWidget {
  const EventFinancesPage({super.key});

  @override
  State<EventFinancesPage> createState() => _EventFinancesPageState();
}

class _EventFinancesPageState extends State<EventFinancesPage> {
  BusinessEvent? selectedEvent;
  String _eventLabel(BusinessEvent event) {
    final title = event.name?.trim();
    return(title == null || title.isEmpty) ? "Unnamed Event" : title;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Event Finances'),
      ),

      body: StreamBuilder<List<BusinessEvent>>(
        stream: firebaseService.getEvents(),
        builder: (context, eventSnapshot) {
          if (eventSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }
          if (eventSnapshot.hasError) {
            return Center(
              child: Text("Error: ${eventSnapshot.error}"),
            );
          }
          final events = eventSnapshot.data ?? [];
          if (events.isEmpty) {
            return const Center(
              child: Text("No Events available"),
            );
          }

          BusinessEvent? currentEvent;

          for (final event in events) {
            if (event.id == selectedEvent?.id) {
              currentEvent = event;
              break;
            }
          }

          currentEvent  ??= events.first;

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const FinancialDashboardPages())
                    );
                  },
                  child: Text("+ New Event")
                ),
                SizedBox(height: 15),
                Text("Event"),
                DropdownButton<BusinessEvent>(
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
                  }
                ),
                StreamBuilder(
                  stream: firebaseService.getSummary(currentEvent.id!),
                  builder: (context, summarySnapshot) {
                    if (summarySnapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const CircularProgressIndicator();
                    }

                    if (summarySnapshot.hasError) {
                      return Text(
                        "Summary Error: ${summarySnapshot.error}",
                      );
                    }

                    final summary = summarySnapshot.data;
                    final sales = summary?.salesRevenueCents ?? 0;
                    final additional = summary?.additionalIncomeCents ?? 0;
                    final baseOperating = summary?.operatingExpenseCents ?? 0;
                    final cogs = summary?.cogsCents ?? 0;
                    final receiptCount = summary?.receiptCount ?? 0;

                    return StreamBuilder(
                      stream: firebaseService.getEntries(currentEvent!.id!),
                      builder: (context, entrySnapshot) {
                        if (entrySnapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const CircularProgressIndicator();
                        }

                        if (entrySnapshot.hasError) {
                          return Text(
                            "Entry Error: ${entrySnapshot.error}",
                          );
                        }
                        final entries = entrySnapshot.data ?? [];
                        final entryIncome = entries.where((entry) => entry.type == EntryType.additionalIncome).fold<int>(0,(total, entry) => total + (entry.amountCents ?? 0));
                        final entryExpenses = entries.where((entry) => entry.type == EntryType.operatingExpense).fold<int>(0,(total, entry) => total + (entry.amountCents ?? 0));

                        final totalAdditional = additional + entryIncome;
                        final totalOperating = baseOperating + entryExpenses;
                        final totalIncome = sales + totalAdditional;
                        final totalExpenses = cogs + totalOperating;
                        final profit = totalIncome - totalExpenses;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("Current Event Profits"),
                            Text(_formatRMFromCents(profit)),
                            SizedBox(height: 15),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text("Income"),
                                Text(_formatRMFromCents(totalIncome))
                              ],
                            ),
                            SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text("Ingredients used"),
                                Text(_formatRMFromCents(cogs))
                              ],
                            ),
                            SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text("Operating expenses"),
                                Text(_formatRMFromCents(totalExpenses))
                              ],
                            ),
                          ],
                        );
                      }
                    );
                  }
                ),
                SizedBox(height: 15),
                ElevatedButton(
                    onPressed: addEntry,
                    child: Text("+ Add Entry")
                ),
                TextButton(
                    onPressed: () async {
                      await Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => EventEntriesPage(eventId: selectedEvent!.id))
                      );
                      if (!mounted) return;
                      setState(() {});
                    },
                    child: Text("View All Entries >")
                ),
                TextButton(
                    onPressed: () {
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => const FinancialDashboardPages())
                      );
                    },
                    child: Text("Close Event")
                ),

                TextButton(
                    onPressed: () async{
                      final availableEvents = defaultEvent.where((event) => event.id != selectedEvent!.id).toList();
                      if (availableEvents.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("No other events available to compare."))
                        );
                        return ;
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
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text("Base Event: ${_eventLabel(selectedEvent!)}"),
                                        SizedBox(height: 15),
                                        DropdownButtonFormField<BusinessEvent>(
                                            initialValue: eventToCompare,
                                            isExpanded: true,
                                            decoration: const InputDecoration(
                                                labelText: "Select Event To Compare",
                                                border: OutlineInputBorder()
                                            ),
                                            items: availableEvents.map((event) {
                                              return DropdownMenuItem<BusinessEvent>(
                                                value: event,
                                                child: Text(_eventLabel(event), overflow: TextOverflow.ellipsis,),
                                              );
                                            }).toList(),
                                            onChanged: (BusinessEvent? value) {
                                              setDialogState(() {
                                                eventToCompare = value;
                                              });
                                            }
                                        ),
                                      ],
                                    ),
                                    actions: [
                                      TextButton(
                                          onPressed: () => Navigator.pop(dialogContext),
                                          child: const Text("Cancel")
                                      ),
                                      ElevatedButton(
                                          onPressed: eventToCompare == null ? null : () => Navigator.pop(dialogContext, eventToCompare),
                                          child: const Text("Confirm")
                                      )
                                    ],
                                  );
                                }
                            );
                          }
                      );
                      if (confirmedEvent != null && mounted) {
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (context) => FinancialRecordsPage(eventId: selectedEvent!.id, compareEventId: confirmedEvent.id))
                        );
                      }
                    },
                    child: Text("Compare Event")
                ),
              ],
            ),
          );
        },
      )
    );
  }

  Future<void> addEntry() async{
    final eventId = selectedEvent?.id;
    if (eventId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No Event Selected"))
      );
      return;
    }

    final labelController = TextEditingController();
    final amountController = TextEditingController();
    EntryType selectedType = EntryType.additionalIncome;
    String? errorText;

    final bool? create = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Add Financial Entry"),
              content: SingleChildScrollView(
                child: Column(
                  children: [
                    TextField(
                      controller: labelController,
                      decoration: const InputDecoration(
                        labelText: "Label"
                      ),
                    ),
                    SizedBox(height: 15),
                    DropdownButtonFormField(
                      initialValue: selectedType,
                      decoration: const InputDecoration(labelText: "Entry Type"),
                      items: const [
                        DropdownMenuItem(
                          value: EntryType.additionalIncome,
                          child: Text("Additional Income")
                        ),
                        DropdownMenuItem(
                          value: EntryType.operatingExpense,
                          child: Text("Operating Expense"),
                        )
                      ],
                      onChanged: (EntryType? value) {
                        if (value != null) {
                          setState(() {
                            selectedType = value;
                          });
                        }
                      }
                    ),
                    SizedBox(height: 15),
                    TextField(
                      controller: amountController,
                      decoration: InputDecoration(
                        labelText: "Amount (RM)",
                        errorText: errorText
                      ),
                    )
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  onPressed: () {
                    final parseRm = double.tryParse(amountController.text.trim());
                    if (parseRm == null || parseRm <= 0) {
                      setDialogState(() {
                        errorText = "Enter a Valid Amount Greater than 0";
                      });
                      return;
                    }

                    final amountCents = (parseRm * 100).round();
                    final trimmedLabel = labelController.text.trim();

                    final newEntry = FinancialEntry(
                      id: "Entry-${DateTime.now().millisecondsSinceEpoch}",
                      eventId: eventId,
                      type: selectedType,
                      label: trimmedLabel.isEmpty ? "Untitled Entry" : trimmedLabel,
                      amountCents: amountCents,
                      occurredAt: DateTime.now()
                    );
                    defaultFinancialEntry.add(newEntry);
                    setState(() {});

                    Navigator.pop(dialogContext, true);
                  },
                  child: Text("Save"),
                )
              ],
            );
          }
        );
      }
    );

  }
}

class EventEntriesPage extends StatefulWidget {
  final String? eventId;

  const EventEntriesPage({
    super.key,
    this.eventId
  });

  @override
  State<EventEntriesPage> createState() => _EventEntriesPageState();
}

class _EventEntriesPageState extends State<EventEntriesPage> {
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

  List<FinancialEntry> _entriesForEvent(String? id) {
    if (id == null) return const[];
    return defaultFinancialEntry.where((entry) => entry.eventId == id).toList();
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

  @override
  Widget build(BuildContext context) {
    final event = _eventById(widget.eventId);
    final entries = _entriesForEvent(widget.eventId);

    return Scaffold(
      appBar: AppBar(
        title: const Text("All Entries"),
      ),

      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_eventLabel(event)),
            SizedBox(height: 15),
            if(entries.isEmpty)
              const Text("No entries found for this event.")
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: entries.length,
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  final isIncome = entry.type == EntryType.additionalIncome;
                  final amountText = _formatRMFromCents(entry.amountCents ?? 0);
                  final dateText = _formatDate(entry.occurredAt);
                  final subtitleParts = [_entryTypeLabel(entry.type), if (dateText.isNotEmpty) dateText];

                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(entry.label?.trim().isNotEmpty == true ? entry.label!.trim() : "Untitled Entry"),
                    subtitle: Text(subtitleParts.join(" • ")),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(isIncome ? "+ $amountText" : "- $amountText", style: TextStyle(color: isIncome ? Colors.green : Colors.red, fontWeight: FontWeight.w600)),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: Colors.green, size: 18),
                              tooltip: "Edit",
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 32, minHeight: 28),
                              onPressed: () async {
                                final editedEntry = await _editEntry(
                                  context,
                                  id: entry.id,
                                  eventId: entry.eventId ?? widget.eventId,
                                  type: entry.type,
                                  label: entry.label,
                                  amountCents: entry.amountCents,
                                  occurredAt: entry.occurredAt
                                );

                                if (editedEntry == null || !context.mounted) return;

                                setState(() {
                                  final globalIndex = defaultFinancialEntry.indexWhere(
                                      (item) => item.id == editedEntry.id
                                  );
                                  if (globalIndex != 1) {
                                    defaultFinancialEntry[globalIndex] = editedEntry;
                                  }
                                });
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red, size: 18),
                              tooltip: "Delete",
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 32, minHeight: 28),
                              onPressed: () {

                              },
                            ),
                          ],
                        )
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> addEntry() async {
    if (widget.eventId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No Event Selected"))
      );
      return;
    }

    final labelController = TextEditingController();
    final amountController = TextEditingController();
    EntryType selectedType = EntryType.additionalIncome;
    String? errorText;

    final bool? created = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
              builder: (context, setDialogState) {
                return AlertDialog(
                  title: const Text("Add Financial Entry"),
                  content: SingleChildScrollView(
                    child: Column(
                      children: [
                        TextField(
                          controller: labelController,
                          decoration: const InputDecoration(
                            labelText: "Label",
                          ),
                        ),
                        SizedBox(height: 15),
                        DropdownButtonFormField<EntryType>(
                          initialValue: selectedType,
                          decoration: const InputDecoration(labelText: "Entry Type"),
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
                          onChanged: (EntryType? value) {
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
                          decoration: InputDecoration(
                            labelText: "Amount (RM)",
                            errorText: errorText,
                          ),
                        )
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: const Text("Cancel")
                    ),
                    ElevatedButton(
                      onPressed: () {
                        final parsedRM = double.tryParse(amountController.text.trim());
                        if (parsedRM == null || parsedRM <= 0) {
                          setDialogState(() {
                            errorText = "Enter a valid amount greater than 0";
                          });
                          return;
                        }

                        final amountCents = (parsedRM * 100).round();
                        final trimmedLabel = labelController.text.trim();

                        final newEntry = FinancialEntry(
                          id: "Entry-${DateTime.now().millisecondsSinceEpoch}",
                          eventId: widget.eventId,
                          type: selectedType,
                          label: trimmedLabel.isEmpty ? "Untitled Entry" : trimmedLabel,
                          amountCents: amountCents,
                          occurredAt: DateTime.now(),
                        );

                        defaultFinancialEntry.add(newEntry);
                        setState(() {});

                        Navigator.pop(dialogContext, true);
                      },
                      child: const Text("Save"))
                  ],
                );
              }
          );
        }
    );
  }

  Future<FinancialEntry?> _editEntry(BuildContext context, {String? id, String? eventId, EntryType? type, String? label, int? amountCents, DateTime? occurredAt}) {
    final labelController = TextEditingController(text: label);
    final amountText = amountCents != null ? (amountCents / 100).toString() : '';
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
                      decoration: const InputDecoration(labelText: 'Entry Type'),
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
                      id: id,
                      eventId: eventId,
                      type: selectedType,
                      label: trimmedLabel,
                      amountCents: amountCents,
                      occurredAt: selectedDate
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