import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/home_overview.dart';
import '../../services/home_service.dart';
import '../../shared/common_ui.dart';

// A read-only destination for Home. Finance editing remains in Ling's module.
class HomeEventFinancesPage extends StatefulWidget {
  const HomeEventFinancesPage({super.key, this.eventId});
  final String? eventId;

  @override
  State<HomeEventFinancesPage> createState() => _HomeEventFinancesPageState();
}

class _HomeEventFinancesPageState extends State<HomeEventFinancesPage> {
  late final HomeService _service;
  late Stream<HomeEvent?> _event;

  @override
  void initState() {
    super.initState();
    _service = context.read<HomeService>();
    _loadEvent();
  }

  void _loadEvent() {
    // Home supplies its displayed event ID. More opens the latest event.
    final id = widget.eventId;
    _event = id == null ? _service.watchLatestEvent() : _service.watchEvent(id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SecondaryAppBar(title: 'Event finances'),
    bottomNavigationBar: const MainNavigationBar(selectedIndex: 3),
    body: StreamBuilder<HomeEvent?>(
      stream: _event,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Unable to load this event.'),
                TextButton(
                  onPressed: () => setState(_loadEvent),
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final event = snapshot.data;
        if (event == null) {
          return Center(
            child: Text(
              widget.eventId == null
                  ? 'No events yet.'
                  : 'This event no longer exists.',
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(event.name, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Starts ${homeDateLabel(malaysiaDay(event.startDate), year: true)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            const Text('Totals for this entire event'),
            const SizedBox(height: 24),
            _EventSummary(
              key: ValueKey(event.id),
              service: _service,
              eventId: event.id,
            ),
          ],
        );
      },
    ),
  );
}

class _EventSummary extends StatefulWidget {
  const _EventSummary({
    super.key,
    required this.service,
    required this.eventId,
  });
  final HomeService service;
  final String eventId;

  @override
  State<_EventSummary> createState() => _EventSummaryState();
}

class _EventSummaryState extends State<_EventSummary> {
  late Stream<HomeEventFinance?> _summary;

  @override
  void initState() {
    super.initState();
    _loadSummary();
  }

  void _loadSummary() {
    _summary = widget.service.watchFinancialSummary(widget.eventId);
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<HomeEventFinance?>(
    stream: _summary,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Column(
          children: [
            const Text('Unable to load financial summary.'),
            TextButton(
              onPressed: () => setState(_loadSummary),
              child: const Text('Retry'),
            ),
          ],
        );
      }
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      final summary = snapshot.data;
      if (summary == null) {
        return const Text(
          'No financial summary has been saved for this event yet.',
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Current event profit'),
          const SizedBox(height: 8),
          Text(
            homeMoney(summary.profitCents),
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w600,
              color: hollyPrimary,
            ),
          ),
          const SizedBox(height: 24),
          _amount('Sales', summary.salesRevenueCents),
          _amount('Additional income', summary.additionalIncomeCents),
          _amount('Total income', summary.totalIncomeCents),
          _amount('Ingredients used', summary.cogsCents),
          _amount('Operating expenses', summary.operatingExpenseCents),
          _amount('Total expenses', summary.totalExpensesCents),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text('Receipts: ${summary.receiptCount}'),
          ),
        ],
      );
    },
  );

  Widget _amount(String label, int cents) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            const SizedBox(width: 16),
            Expanded(child: Text(homeMoney(cents), textAlign: TextAlign.right)),
          ],
        ),
      ),
      const Divider(height: 1),
    ],
  );
}
