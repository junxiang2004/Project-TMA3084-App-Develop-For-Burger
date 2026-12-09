
import 'package:flutter/material.dart';
import '../../shared/main_share.dart';

class EventPage extends StatelessWidget {
  const EventPage({super.key});

  Future<void> openEditor(
      BuildContext context, {
        BusinessEvent? event,
      }) async {
    await showDialog(
      context: context,
      builder: (context) => EventFormDialog(event: event),
    );
  }

  Future<void> deleteEvent(
      BuildContext context,
      BusinessEvent event,
      ) async {
    if (event.id == null) return;

    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Event'),
        content: Text(
          'Are you sure you want to delete "${event.name}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await appStore.deleteEvent(event.id!);

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Event deleted successfully')),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appStore,
      builder: (context, child) {
        List<BusinessEvent> events =
        List<BusinessEvent>.from(appStore.events);

        events.sort(
              (a, b) => a.startDate.compareTo(b.startDate),
        );

        return Scaffold(
          backgroundColor: const Color(0xFFF7F8F6),
          appBar: AppBar(
            title: const Text('Event Management'),
            backgroundColor: const Color(0xFF285D4D),
            foregroundColor: Colors.white,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Padding(
                padding: const EdgeInsets.all(25),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Your Events',
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: () => openEditor(context),
                          icon: const Icon(Icons.add),
                          label: const Text('Create Event'),
                          style: FilledButton.styleFrom(
                            backgroundColor:
                            const Color(0xFF285D4D),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 25),

                    Expanded(
                      child: events.isEmpty
                          ? const Center(
                        child: Text(
                          'No events available. Create your first F07.',
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 15,
                          ),
                        ),
                      )
                          : ListView.separated(
                        itemCount: events.length,
                        separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final event = events[index];

                          return Card(
                            color: Colors.white,
                            elevation: 1,
                            child: ListTile(
                              contentPadding:
                              const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 12,
                              ),
                              leading: const CircleAvatar(
                                backgroundColor:
                                Color(0xFFE5EEE9),
                                child: Icon(
                                  Icons.event,
                                  color: Color(0xFF285D4D),
                                ),
                              ),
                              title: Text(
                                event.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Padding(
                                padding:
                                const EdgeInsets.only(top: 6),
                                child: Text(
                                  '${event.location ?? "No location"}\n'
                                      '${formatEventDate(event.startDate)}'
                                      ' - '
                                      '${formatEventDate(event.endDate)}',
                                ),
                              ),
                              isThreeLine: true,
                              trailing: Wrap(
                                spacing: 5,
                                children: [
                                  IconButton(
                                    tooltip: 'Edit Event',
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      color: Colors.blue,
                                    ),
                                    onPressed: () {
                                      openEditor(
                                        context,
                                        event: event,
                                      );
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'Delete Event',
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: Colors.red,
                                    ),
                                    onPressed: () {
                                      deleteEvent(
                                        context,
                                        event,
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class EventFormDialog extends StatefulWidget {
  final BusinessEvent? event;

  const EventFormDialog({
    super.key,
    this.event,
  });

  @override
  State<EventFormDialog> createState() =>
      _EventFormDialogState();
}

class _EventFormDialogState extends State<EventFormDialog> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController nameController =
  TextEditingController();

  final TextEditingController locationController =
  TextEditingController();

  late DateTime startDate;
  late DateTime endDate;

  @override
  void initState() {
    super.initState();

    nameController.text = widget.event?.name ?? '';
    locationController.text = widget.event?.location ?? '';

    startDate = widget.event?.startDate ?? DateTime.now();

    endDate = widget.event?.endDate ??
        DateTime.now().add(const Duration(days: 2));
  }

  @override
  void dispose() {
    nameController.dispose();
    locationController.dispose();
    super.dispose();
  }

  Future<void> chooseDate(bool isStart) async {
    DateTime? selected = await showDatePicker(
      context: context,
      initialDate: isStart ? startDate : endDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (selected != null) {
      setState(() {
        if (isStart) {
          startDate = selected;

          if (endDate.isBefore(startDate)) {
            endDate = startDate;
          }
        } else {
          endDate = selected;
        }
      });
    }
  }

  Future<void> saveEvent() async {
    if (!_formKey.currentState!.validate()) return;

    if (endDate.isBefore(startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('End date cannot be before start date'),
        ),
      );
      return;
    }

    BusinessEvent event = BusinessEvent(
      id: widget.event?.id,
      name: nameController.text.trim(),
      location: locationController.text.trim().isEmpty
          ? null
          : locationController.text.trim(),
      startDate: startDate,
      endDate: endDate,
      status: widget.event?.status ?? EventStatus.open,
      closedAt: widget.event?.closedAt,
    );

    try {
      if (widget.event == null) {
        await appStore.createEvent(
          event,
          DateTime.now().microsecondsSinceEpoch.toString(),
        );
      } else {
        await appStore.updateEvent(event);
      }

      if (!mounted) return;

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Widget dateField(String title, DateTime date, bool isStart) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title),
        const SizedBox(height: 8),
        InkWell(
          onTap: () => chooseDate(isStart),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade400),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formatEventDate(date)),
                const Icon(Icons.calendar_month),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isEditing = widget.event != null;

    return AlertDialog(
      title: Text(isEditing ? 'Edit Event' : 'Create Event'),
      content: SizedBox(
        width: 450,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Event Name'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    hintText: 'Enter F07 name',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter F07 name';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 18),

                const Text('Location'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: locationController,
                  decoration: const InputDecoration(
                    hintText: 'Enter F07 location',
                    border: OutlineInputBorder(),
                  ),
                ),

                const SizedBox(height: 18),

                dateField('Start Date', startDate, true),

                const SizedBox(height: 18),

                dateField('End Date', endDate, false),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: saveEvent,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF285D4D),
          ),
          child: Text(isEditing ? 'Save Changes' : 'Create Event'),
        ),
      ],
    );
  }
}

String formatEventDate(DateTime date) {
  return '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year}';
}
