import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/business_event.dart';
import '../../models/enums.dart';
import '../../services/app_store.dart';
import '../../shared/common_ui.dart';

class EventPage extends StatelessWidget {
  const EventPage({super.key});

  Future<void> openEventForm(
    BuildContext context, {
    BusinessEvent? event,
  }) async {
    await showDialog(
      context: context,
      builder: (context) => EventFormDialog(event: event),
    );
  }

  Future<void> deleteEvent(BuildContext context, BusinessEvent event) async {
    final appStore = context.read<AppStore>();
    if (event.id == null) return;

    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Event'),
        content: Text('Delete ${event.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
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

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> closeEvent(BuildContext context, BusinessEvent event) async {
    final appStore = context.read<AppStore>();
    if (event.id == null || event.status == EventStatus.closed) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Close Event'),
        content: Text(
          'Close ${event.name}? New sales and receipt undo will be disabled. This cannot be reopened here.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Close Event'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await appStore.closeEvent(event.id!);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Event closed')));
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final appStore = context.read<AppStore>();
    bool isPhone = MediaQuery.of(context).size.width < 600;

    return AnimatedBuilder(
      animation: appStore,
      builder: (context, child) {
        if (appStore.isLoading || appStore.loadError != null) {
          return Scaffold(
            appBar: const SecondaryAppBar(title: 'Event'),
            body: Center(
              child: appStore.isLoading
                  ? const CircularProgressIndicator()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(appStore.loadError!),
                        TextButton(
                          onPressed: appStore.startFirebase,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
            ),
          );
        }
        List<BusinessEvent> events = List<BusinessEvent>.from(appStore.events);

        events.sort((a, b) => a.startDate.compareTo(b.startDate));

        return Scaffold(
          backgroundColor: const Color(0xFFF7F8F6),
          appBar: const SecondaryAppBar(title: 'Event'),
          body: Padding(
            padding: EdgeInsets.all(isPhone ? 16 : 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isPhone) ...[
                  const Text(
                    'Your Events',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton.icon(
                      onPressed: () => openEventForm(context),
                      icon: const Icon(Icons.add),
                      label: const Text('Create Event'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF285D4D),
                      ),
                    ),
                  ),
                ] else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Your Events',
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => openEventForm(context),
                        icon: const Icon(Icons.add),
                        label: const Text('Create Event'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF285D4D),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 20),
                Expanded(
                  child: events.isEmpty
                      ? Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'No events yet. Create your first event.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        )
                      : ListView.builder(
                          itemCount: events.length,
                          itemBuilder: (context, index) {
                            BusinessEvent event = events[index];

                            return EventCard(
                              event: event,
                              isPhone: isPhone,
                              onEdit: () {
                                openEventForm(context, event: event);
                              },
                              onDelete: () {
                                deleteEvent(context, event);
                              },
                              onClose: () => closeEvent(context, event),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class EventCard extends StatelessWidget {
  final BusinessEvent event;
  final bool isPhone;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onClose;

  const EventCard({
    super.key,
    required this.event,
    required this.isPhone,
    required this.onEdit,
    required this.onDelete,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: EdgeInsets.all(isPhone ? 14 : 18),
        child: isPhone
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: Color(0xFFE5EEE9),
                        child: Icon(Icons.event, color: Color(0xFF285D4D)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          event.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('Location: ${event.location ?? 'No location'}'),
                  Text(
                    'Status: ${event.status == EventStatus.open ? 'Open' : 'Closed'}',
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Date: ${formatShortDate(event.startDate)} - '
                    '${formatShortDate(event.endDate)}',
                  ),
                  const Divider(height: 22),
                  Wrap(
                    alignment: WrapAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: event.status == EventStatus.open
                            ? onClose
                            : null,
                        icon: const Icon(Icons.lock_outline, size: 18),
                        label: Text(
                          event.status == EventStatus.open
                              ? 'Close Event'
                              : 'Closed',
                        ),
                      ),
                      TextButton.icon(
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit, size: 18),
                        label: const Text('Edit'),
                      ),
                      TextButton.icon(
                        onPressed: onDelete,
                        icon: const Icon(Icons.delete, size: 18),
                        label: const Text('Delete'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red,
                        ),
                      ),
                    ],
                  ),
                ],
              )
            : Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: Color(0xFFE5EEE9),
                    child: Icon(Icons.event, color: Color(0xFF285D4D)),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(event.location ?? 'No location'),
                        Text(
                          'Status: ${event.status == EventStatus.open ? 'Open' : 'Closed'}',
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${formatShortDate(event.startDate)} - '
                          '${formatShortDate(event.endDate)}',
                          style: const TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: event.status == EventStatus.open
                        ? onClose
                        : null,
                    tooltip: 'Close Event',
                    icon: const Icon(Icons.lock_outline),
                  ),
                  IconButton(
                    onPressed: onEdit,
                    tooltip: 'Edit Event',
                    icon: const Icon(Icons.edit_outlined, color: Colors.blue),
                  ),
                  IconButton(
                    onPressed: onDelete,
                    tooltip: 'Delete Event',
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                  ),
                ],
              ),
      ),
    );
  }
}

class EventFormDialog extends StatefulWidget {
  final BusinessEvent? event;

  const EventFormDialog({super.key, this.event});

  @override
  State<EventFormDialog> createState() => _EventFormDialogState();
}

class _EventFormDialogState extends State<EventFormDialog> {
  late final AppStore appStore;
  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final locationController = TextEditingController();

  late DateTime startDate;
  late DateTime endDate;
  late final String requestId;
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    appStore = context.read<AppStore>();

    nameController.text = widget.event?.name ?? '';
    locationController.text = widget.event?.location ?? '';
    requestId = appStore.eventService.newRequestId();
    startDate = appStore.dateOnly(widget.event?.startDate ?? DateTime.now());
    endDate = appStore.dateOnly(
      widget.event?.endDate ?? DateTime.now().add(const Duration(days: 2)),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    locationController.dispose();
    super.dispose();
  }

  Future<void> chooseDate(bool chooseStart) async {
    if (isSaving) return;
    DateTime? selectedDate = await showDatePicker(
      context: context,
      initialDate: chooseStart ? startDate : endDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (!mounted || selectedDate == null) return;

    setState(() {
      if (chooseStart) {
        startDate = selectedDate;
        if (endDate.isBefore(startDate)) {
          endDate = startDate;
        }
      } else {
        endDate = selectedDate;
      }
    });
  }

  Future<void> saveEvent() async {
    if (isSaving) return;
    if (!formKey.currentState!.validate()) return;

    if (endDate.isBefore(startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('End date cannot be before start date')),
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

    setState(() => isSaving = true);
    try {
      if (widget.event == null) {
        await appStore.createEvent(event, requestId);
      } else {
        await appStore.updateEvent(event);
      }

      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  Widget dateField(String title, DateTime date, bool chooseStart) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title),
        const SizedBox(height: 7),
        InkWell(
          onTap: () => chooseDate(chooseStart),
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
                Text(formatShortDate(date)),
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
    bool isPhone = MediaQuery.of(context).size.width < 600;
    bool isEditing = widget.event != null;

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: SizedBox(
        width: isPhone ? MediaQuery.of(context).size.width * 0.9 : 450,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEditing ? 'Edit Event' : 'Create Event',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                const Text('Event Name'),
                const SizedBox(height: 7),
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    hintText: 'Enter event name',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter event name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                const Text('Location'),
                const SizedBox(height: 7),
                TextField(
                  controller: locationController,
                  decoration: const InputDecoration(
                    hintText: 'Enter event location',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                dateField('Start Date', startDate, true),
                const SizedBox(height: 16),
                dateField('End Date', endDate, false),
                const SizedBox(height: 22),
                if (isPhone) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 45,
                    child: FilledButton(
                      onPressed: isSaving ? null : saveEvent,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF285D4D),
                      ),
                      child: Text(
                        isSaving
                            ? 'Saving...'
                            : isEditing
                            ? 'Save Changes'
                            : 'Create Event',
                      ),
                    ),
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                  ),
                ] else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: isSaving ? null : saveEvent,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF285D4D),
                        ),
                        child: Text(
                          isSaving
                              ? 'Saving...'
                              : isEditing
                              ? 'Save Changes'
                              : 'Create Event',
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
