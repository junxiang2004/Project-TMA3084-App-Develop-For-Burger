import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/enums.dart';
import '../../models/inventory_models.dart';
import '../../providers/app_store.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/formatters.dart';
import '../../widgets/main_navigation_bar.dart';
import '../../widgets/secondary_app_bar.dart';
import 'ingredient_batches_page.dart';
import 'ingredient_editor_page.dart';
import 'stock_batch_editor_page.dart';

const Color _kPrimaryGreen = Color(0xFF23533A);
const Color _kBackgroundWhite = Color(0xFFFFFFFF);
const Color _kBorderGrey = Color(0xFFE5E7EB);
const Color _kDividerGrey = Color(0xFFF3F4F6);
const Color _kTextBody = Color(0xFF1F2937);
const Color _kTextMuted = Color(0xFF6B7280);
const Color _kAlertAmber = Color(0xFFC26D1F);

class InventoryPage extends StatefulWidget {
  final InventoryFilter? initialFilter;

  const InventoryPage([this.initialFilter, Key? key]) : super(key: key);

  @override
  InventoryPageState createState() => InventoryPageState();
}

class InventoryPageState extends State<InventoryPage> {
  late InventoryFilter filter;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _statusBanner;

  @override
  void initState() {
    super.initState();
    filter = widget.initialFilter ?? InventoryFilter.all;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<StockSummary> readStock() {
    return context.read<AppStore>().stockSummary();
  }

  void openIngredient(String id) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => IngredientBatchesPage(id),
      ),
    );
  }

  void addIngredient() {
    Navigator.of(context)
        .push<Ingredient?>(
      MaterialPageRoute<Ingredient?>(
        builder: (BuildContext context) => const IngredientEditorPage(),
      ),
    )
        .then((Ingredient? saved) {
      if (!mounted || saved == null) return;
      final AppStore store = context.read<AppStore>();
      final int activeCount =
          store.ingredients.where((Ingredient i) => i.isActive).length;
      setState(() {
        _statusBanner = '$activeCount ingredients · ${saved.name} added';
      });
    });
  }

  void receiveStock() {
    Navigator.of(context)
        .push<StockBatch?>(
      MaterialPageRoute<StockBatch?>(
        builder: (BuildContext context) =>
            const StockBatchEditorPage(StockEditorMode.receive),
      ),
    )
        .then((StockBatch? saved) {
      if (!mounted || saved == null) return;
      setState(() {
        _statusBanner =
            'Received ${formatQuantity(saved.receivedQuantity)} · stock updated';
      });
    });
  }

  DateTime? _nearestRelevantExpiry(
    List<StockBatch> batches,
    DateTime now,
  ) {
    final List<StockBatch> positive = batches
        .where((StockBatch b) => b.remainingQuantity.milliUnits > 0)
        .toList();
    if (positive.isEmpty) return null;

    final List<StockBatch> nonExpired =
        positive.where((StockBatch b) => !b.expiryDate.isBefore(now)).toList();
    final List<StockBatch> pool =
        nonExpired.isNotEmpty ? nonExpired : positive;
    pool.sort(
      (StockBatch a, StockBatch b) => a.expiryDate.compareTo(b.expiryDate),
    );
    return pool.first.expiryDate;
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final List<StockSummary> allSummaries = store.stockSummary();
    final DateTime now = DateTime.now();

    final Map<String, StockSummary> summaryByIngredient =
        <String, StockSummary>{
      for (final StockSummary s in allSummaries) s.ingredientId: s,
    };

    final List<Ingredient> activeIngredients =
        store.ingredients.where((Ingredient i) => i.isActive).toList();

    final int allCount = activeIngredients.length;
    final int lowCount = activeIngredients.where((Ingredient ing) {
      final StockSummary? s = summaryByIngredient[ing.id];
      return s != null && s.isLowStock;
    }).length;
    final int expiringCount = activeIngredients.where((Ingredient ing) {
      final StockSummary? s = summaryByIngredient[ing.id];
      return s != null && s.expiringQuantity.milliUnits > 0;
    }).length;

    final int expiredBatchCount = store.stockBatches.where((StockBatch b) {
      return b.remainingQuantity.milliUnits > 0 && b.expiryDate.isBefore(now);
    }).length;

    final List<Ingredient> filteredIngredients =
        activeIngredients.where((Ingredient ing) {
      if (_searchQuery.isNotEmpty &&
          !ing.name.toLowerCase().contains(_searchQuery.toLowerCase())) {
        return false;
      }
      final StockSummary? summary = summaryByIngredient[ing.id];
      switch (filter) {
        case InventoryFilter.all:
          return true;
        case InventoryFilter.lowStock:
          return summary != null && summary.isLowStock;
        case InventoryFilter.expiring:
          return summary != null && summary.expiringQuantity.milliUnits > 0;
        case InventoryFilter.expired:
          return summary != null && summary.expiredQuantity.milliUnits > 0;
      }
    }).toList();

    return Scaffold(
      backgroundColor: _kBackgroundWhite,
      appBar: const SecondaryAppBar(title: 'Inventory'),
      bottomNavigationBar: const MainNavigationBar(selectedIndex: 2),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              GestureDetector(
                onTap: addIngredient,
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    '+ Add ingredient',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: _kPrimaryGreen,
                    ),
                  ),
                ),
              ),
              if (_statusBanner != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  _statusBanner!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: _kTextMuted,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _searchController,
                onChanged: (String value) {
                  setState(() {
                    _searchQuery = value.trim();
                  });
                },
                style: const TextStyle(
                  fontSize: 13.5,
                  color: _kTextBody,
                ),
                decoration: InputDecoration(
                  hintText: 'Search ingredients',
                  hintStyle: const TextStyle(
                    fontSize: 13.5,
                    color: _kTextMuted,
                  ),
                  isDense: true,
                  filled: true,
                  fillColor: _kBackgroundWhite,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide:
                        const BorderSide(color: _kBorderGrey, width: 1),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(
                      color: _kPrimaryGreen,
                      width: 1.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppFilterTabChip(
                      label: 'All ($allCount)',
                      selected: filter == InventoryFilter.all,
                      onTap: () {
                        setState(() {
                          filter = InventoryFilter.all;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppFilterTabChip(
                      label: 'Low ($lowCount)',
                      selected: filter == InventoryFilter.lowStock,
                      onTap: () {
                        setState(() {
                          filter = InventoryFilter.lowStock;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppFilterTabChip(
                      label: 'Expiring ($expiringCount)',
                      selected: filter == InventoryFilter.expiring,
                      onTap: () {
                        setState(() {
                          filter = InventoryFilter.expiring;
                        });
                      },
                    ),
                  ),
                ],
              ),
              if (filter == InventoryFilter.expired) ...<Widget>[
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const Text(
                      'Showing ingredients with expired batches',
                      style: TextStyle(
                        fontSize: 12,
                        color: _kAlertAmber,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          filter = InventoryFilter.all;
                        });
                      },
                      child: const Text(
                        'Show all',
                        style: TextStyle(
                          fontSize: 12,
                          color: _kPrimaryGreen,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              if (store.isLoading && filteredIngredients.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: CircularProgressIndicator(color: _kPrimaryGreen),
                  ),
                )
              else if (filteredIngredients.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Text(
                    'No matching ingredients.',
                    style: TextStyle(fontSize: 13.5, color: _kTextMuted),
                  ),
                )
              else
                ...filteredIngredients.map((Ingredient ing) {
                  final String id = ing.id ?? '';
                  final StockSummary? summary = summaryByIngredient[id];
                  final Quantity usable = summary?.usableQuantity ??
                      Quantity(milliUnits: 0, unit: ing.unit);
                  final bool isLow = summary?.isLowStock ?? false;
                  final bool hasExpiring =
                      (summary?.expiringQuantity.milliUnits ?? 0) > 0;
                  final bool hasExpired =
                      (summary?.expiredQuantity.milliUnits ?? 0) > 0;

                  final List<StockBatch> batches = store.batchesFor(id);
                  final DateTime? nearestExpiry =
                      _nearestRelevantExpiry(batches, now);

                  String subtitle;
                  Color subtitleColor = _kTextMuted;
                  if (usable.milliUnits <= 0 && !hasExpired) {
                    subtitle = 'Not stocked';
                  } else if (isLow && nearestExpiry != null) {
                    subtitle =
                        'Low stock · Expires ${formatShortDate(nearestExpiry)}';
                    subtitleColor = _kAlertAmber;
                  } else if (isLow) {
                    subtitle = 'Low stock';
                    subtitleColor = _kAlertAmber;
                  } else if (nearestExpiry != null) {
                    subtitle = 'Expires ${formatShortDate(nearestExpiry)}';
                    if (hasExpiring || hasExpired) {
                      subtitleColor = _kAlertAmber;
                    }
                  } else {
                    subtitle = 'Not stocked';
                  }

                  final bool showChevron =
                      isLow || hasExpiring || hasExpired;

                  return InkWell(
                    onTap: id.isNotEmpty ? () => openIngredient(id) : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: _kDividerGrey,
                            width: 1,
                          ),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  ing.name,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w400,
                                    color: _kTextBody,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  subtitle,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                    color: subtitleColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            formatQuantity(usable),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w400,
                              color: _kTextBody,
                            ),
                          ),
                          if (showChevron) ...<Widget>[
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.chevron_right,
                              size: 16,
                              color: _kTextMuted,
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
              if (expiredBatchCount > 0) ...<Widget>[
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () {
                    setState(() {
                      filter = filter == InventoryFilter.expired
                          ? InventoryFilter.all
                          : InventoryFilter.expired;
                    });
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      '$expiredBatchCount ${expiredBatchCount == 1 ? 'expired batch' : 'expired batches'} · Review ›',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _kAlertAmber,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              AppPrimaryButton(
                label: '+ Receive stock',
                onPressed: receiveStock,
              ),
            ],
          ),
        ),
      ),
    );
  }
}