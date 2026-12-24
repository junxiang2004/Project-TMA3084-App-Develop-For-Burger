import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/home_overview.dart';
import '../../services/home_service.dart';
import '../../shared/common_ui.dart';

const _text = Color(0xFF29372F);
const _muted = Color(0xFF626F65);
const _warning = Color(0xFF8A5B18);
const _divider = Color(0xFFE8ECE7);
const _captionStyle = TextStyle(fontSize: 13, height: 20 / 13, color: _muted);
const _metricStyle = TextStyle(
  fontSize: 26,
  height: 32 / 26,
  fontWeight: FontWeight.w600,
);

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final HomeService _service;
  late Stream<HomeEvent?> _events;
  late Stream<List<Map<String, dynamic>>> _ingredients;
  late Stream<List<Map<String, dynamic>>> _stockBatches;
  bool _expanded = false;
  DateTime _today = malaysiaDay(DateTime.now());
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _service = context.read<HomeService>();
    _reload();
    // Recalculate from the existing snapshots after midnight; no extra reads.
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      final day = malaysiaDay(DateTime.now());
      if (day != _today) setState(() => _today = day);
    });
  }

  void _reload() {
    _events = _service.watchLatestEvent();
    _loadInventory();
  }

  void _loadInventory() {
    _ingredients = _service.watchIngredients();
    _stockBatches = _service.watchStockBatches();
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(
      textTheme: Theme.of(context).textTheme
          .apply(fontFamily: 'Inter', bodyColor: _text),
    ),
    child: Scaffold(
      bottomNavigationBar: const MainNavigationBar(
        selectedIndex: 0,
        compact: true,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Overview',
                      style: TextStyle(
                        fontSize: 20,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      homeDateLabel(_today, year: true),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 20 / 13,
                        color: hollyPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            StreamBuilder<HomeEvent?>(
              stream: _events,
              builder: (context, snapshot) {
                final loading =
                    snapshot.connectionState == ConnectionState.waiting;
                final event = snapshot.hasError || loading
                    ? null
                    : snapshot.data;
                String eventName = 'No events yet';
                if (snapshot.hasError) {
                  eventName = 'Unable to load the latest event';
                } else if (loading) {
                  eventName = 'Loading event…';
                } else if (event != null) {
                  eventName = event.name;
                }
                final emptyAmount = snapshot.hasError || loading
                    ? '—'
                    : homeMoney(0);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(eventName, style: _captionStyle),
                    const SizedBox(height: 24),
                    if (event != null)
                      _TodayFinance(
                        key: ValueKey(event.id),
                        service: _service,
                        day: _today,
                        eventId: event.id,
                      )
                    else ...[
                      Text(
                        'Sales today · ${homeDateLabel(_today)}',
                        style: _captionStyle,
                      ),
                      const SizedBox(height: 8),
                      Text(emptyAmount, style: _metricStyle),
                      const SizedBox(height: 8),
                      _profitRow(emptyAmount),
                    ],
                    if (snapshot.hasError)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => setState(_reload),
                          child: const Text('Retry'),
                        ),
                      ),
                    const SizedBox(height: 32),
                    _inventory(),
                    _row(
                      label: 'Event finances',
                      value: 'View this event',
                      enabled: event != null,
                      onTap: event == null
                          ? null
                          : () => Navigator.pushNamed(
                              context,
                              '/home-event-finances',
                              arguments: event.id,
                            ),
                    ),
                    const Divider(height: 1, thickness: 1, color: _divider),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ),
  );

  Widget _inventory() => StreamBuilder<List<Map<String, dynamic>>>(
    stream: _ingredients,
    builder: (context, ingredients) =>
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: _stockBatches,
          builder: (context, stock) {
            bool hasError = ingredients.hasError || stock.hasError;
            final loading =
                ingredients.connectionState == ConnectionState.waiting ||
                stock.connectionState == ConnectionState.waiting;
            List<ExpiringStock> batches = [];
            if (!loading && !hasError) {
              try {
                batches = ExpiringStock.fromRecords(
                  ingredients: ingredients.data!,
                  batches: stock.data!,
                  now: _today,
                );
              } catch (_) {
                hasError = true;
              }
            }
            return _buildInventory(
              batches,
              loading: loading,
              hasError: hasError,
            );
          },
        ),
  );

  Widget _buildInventory(
    List<ExpiringStock> batches, {
    required bool loading,
    required bool hasError,
  }) {
    final expired = batches
        .where((batch) => batch.expiryDay.isBefore(_today))
        .length;
    final approaching = batches.length - expired;
    String label = 'No expiring stock';
    if (hasError) {
      label = 'Unavailable';
    } else if (loading) {
      label = 'Loading…';
    } else if (expired > 0) {
      label = '$approaching expiring · $expired expired';
    } else if (approaching > 0) {
      label = '$approaching ${approaching == 1 ? 'batch' : 'batches'} expiring';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          expanded: _expanded,
          child: _row(
            label: 'Inventory',
            value: label,
            valueColor: !loading && batches.isNotEmpty ? _warning : _muted,
            icon: _expanded ? Icons.keyboard_arrow_down : Icons.chevron_right,
            onTap: () => setState(() => _expanded = !_expanded),
          ),
        ),
        if (_expanded) ...[
          if (hasError)
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Unable to load stock.',
                    style: TextStyle(color: _muted),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(_loadInventory),
                  child: const Text('Retry'),
                ),
              ],
            )
          else if (loading)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text('Loading stock…'),
            )
          else if (batches.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text(
                'No remaining batches expire within the next 3 days.',
                style: TextStyle(fontSize: 13, color: _muted),
              ),
            )
          else
            for (final batch in batches)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      batch.ingredientName,
                      style: const TextStyle(fontSize: 14, height: 20 / 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${batch.batchId} · ${batch.quantityLabel}',
                      style: _captionStyle,
                    ),
                    Text(
                      '${batch.expiryDay.isBefore(_today) ? 'Expired' : 'Expires'} ${homeDateLabel(batch.expiryDay, year: true)}',
                      style: const TextStyle(
                        fontSize: 13,
                        height: 20 / 13,
                        color: _warning,
                      ),
                    ),
                  ],
                ),
              ),
        ],
        const Divider(height: 1, thickness: 1, color: _divider),
      ],
    );
  }

  Widget _row({
    required String label,
    required String value,
    VoidCallback? onTap,
    IconData icon = Icons.chevron_right,
    Color valueColor = _muted,
    bool enabled = true,
  }) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  height: 20 / 14,
                  color: enabled ? _text : _muted,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 14,
                  height: 20 / 14,
                  color: valueColor,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Icon(icon, size: 20, color: enabled ? _text : _muted),
          ],
        ),
      ),
    ),
  );
}

Widget _profitRow(String value) => Row(
  children: [
    const Expanded(
      child: Text(
        'Profit today',
        style: TextStyle(fontSize: 14, height: 20 / 14, color: _muted),
      ),
    ),
    Expanded(
      child: Text(
        value,
        textAlign: TextAlign.right,
        style: const TextStyle(
          fontSize: 14,
          height: 20 / 14,
          color: hollyPrimary,
        ),
      ),
    ),
  ],
);

class _TodayFinance extends StatefulWidget {
  const _TodayFinance({
    super.key,
    required this.service,
    required this.eventId,
    required this.day,
  });
  final HomeService service;
  final String eventId;
  final DateTime day;
  @override
  State<_TodayFinance> createState() => _TodayFinanceState();
}

class _TodayFinanceState extends State<_TodayFinance> {
  late Stream<List<Map<String, dynamic>>> _receipts;
  late Stream<List<Map<String, dynamic>>> _entries;
  String _bestSeller = '—';

  @override
  void initState() {
    super.initState();
    _loadFinance();
  }

  void _loadFinance() {
    // Create these once, rather than restarting listeners on every build.
    _bestSeller = '—';
    _receipts = widget.service.watchReceipts(widget.eventId).map((records) {
      // Count again only when the receipt data changes.
      _bestSeller = getBestSeller(records, widget.eventId);
      return records;
    });
    _entries = widget.service.watchEntries(widget.eventId);
  }

  @override
  void didUpdateWidget(covariant _TodayFinance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.service != oldWidget.service ||
        widget.eventId != oldWidget.eventId) {
      _loadFinance();
    }
  }

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<List<Map<String, dynamic>>>(
        stream: _receipts,
        builder: (context, receipts) =>
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: _entries,
              builder: (context, entries) {
                bool hasError = receipts.hasError || entries.hasError;
                final loading =
                    receipts.connectionState == ConnectionState.waiting ||
                    entries.connectionState == ConnectionState.waiting;
                HomeFinance? data;
                if (!loading && !hasError) {
                  try {
                    data = HomeFinance.calculate(
                      eventId: widget.eventId,
                      now: widget.day,
                      receipts: receipts.data!,
                      entries: entries.data!,
                    );
                  } catch (_) {
                    hasError = true;
                  }
                }
                final bestSeller = receipts.hasError ? '—' : _bestSeller;
                return _buildFigures(data, hasError, bestSeller);
              },
            ),
      );

  Widget _buildFigures(HomeFinance? data, bool hasError, String bestSeller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Sales today · ${homeDateLabel(widget.day)}',
          style: _captionStyle,
        ),
        const SizedBox(height: 8),
        Text(
          data == null ? '—' : homeMoney(data.salesCents),
          style: _metricStyle,
        ),
        const SizedBox(height: 8),
        _profitRow(data == null ? '—' : homeMoney(data.profitCents)),
        if (hasError)
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Unable to load today’s figures.',
                  style: TextStyle(fontSize: 13, color: _muted),
                ),
              ),
              TextButton(
                onPressed: () => setState(_loadFinance),
                child: const Text('Retry'),
              ),
            ],
          ),
        const SizedBox(height: 24),
        const Text('Best seller', style: _captionStyle),
        const SizedBox(height: 8),
        Text(bestSeller, style: const TextStyle(fontSize: 14, height: 20 / 14)),
      ],
    );
  }
}
