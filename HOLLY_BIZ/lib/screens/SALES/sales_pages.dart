import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/business_event.dart';
import '../../models/enums.dart';
import '../../models/receipt.dart';
import '../../models/sale_item.dart';
import '../../services/app_store.dart';
import '../../shared/common_ui.dart';

class SalesPage extends StatelessWidget {
  const SalesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final appStore = context.read<AppStore>();
    bool isPhone = MediaQuery.of(context).size.width < 600;

    return AnimatedBuilder(
      animation: appStore,
      builder: (context, child) {
        if (appStore.isLoading || appStore.loadError != null) {
          return Scaffold(
            appBar: const SecondaryAppBar(title: 'Sales'),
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
        List<Receipt> receipts = appStore.activeReceipts;
        List<BusinessEvent> todaysEvents = appStore.todaysEvents;

        String eventName = 'No active event today';
        if (todaysEvents.length == 1) {
          eventName = todaysEvents.first.name;
        } else if (todaysEvents.length > 1) {
          eventName = 'Multiple events available';
        }

        return Scaffold(
          backgroundColor: const Color(0xFFF7F8F6),
          appBar: const SecondaryAppBar(title: 'Sales'),
          body: SingleChildScrollView(
            padding: EdgeInsets.all(isPhone ? 16 : 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatShortDate(DateTime.now()),
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
                const SizedBox(height: 8),
                Text(eventName),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(isPhone ? 18 : 25),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Sales today',
                        style: TextStyle(fontSize: 13, color: Colors.grey),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        formatMoney(appStore.salesTodayCents),
                        style: TextStyle(
                          fontSize: isPhone ? 28 : 32,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF293A33),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 25),
                const Text(
                  'Recent receipts',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: receipts.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(22),
                          child: Text('No recent receipts'),
                        )
                      : Column(
                          children: receipts.map((receipt) {
                            int totalItems = 0;
                            for (var item in receipt.items) {
                              totalItems += item.quantity;
                            }

                            return InkWell(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => ReceiptDetailsPage(
                                      receiptId: receipt.id,
                                    ),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: EdgeInsets.all(isPhone ? 12 : 18),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Receipt ${receipt.id}',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            '$totalItems items - '
                                            '${receipt.items.length} products - '
                                            '${receiptTime(receipt.soldAt)}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            appStore
                                                    .eventById(receipt.eventId)
                                                    ?.name ??
                                                'Event',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      formatMoney(receipt.totalRevenueCents()),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                ),
                const SizedBox(height: 15),
                TextButton(
                  onPressed: () {
                    Receipt? receipt = appStore.latestActiveReceipt;
                    if (receipt == null) return;

                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            UndoReceiptPage(receiptId: receipt.id),
                      ),
                    );
                  },
                  child: const Text(
                    'Undo last receipt',
                    style: TextStyle(color: Color(0xFF668278)),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const RecordSalePage(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Record sale'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF285D4D),
                    ),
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

class RecordSalePage extends StatefulWidget {
  final String? eventId;

  const RecordSalePage({super.key, this.eventId});

  @override
  State<RecordSalePage> createState() => _RecordSalePageState();
}

class _RecordSalePageState extends State<RecordSalePage> {
  late final AppStore appStore;
  Map<String, int> quantities = {};
  final Map<String, int> selectedVersions = {};
  final Map<String, int> selectedPrices = {};
  String? cartNotice;
  String? selectedEventId;
  late String requestId;
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    appStore = context.read<AppStore>();

    requestId = appStore.salesService.newRequestId();
    appStore.addListener(refresh);

    List<BusinessEvent> events = appStore.todaysEvents;

    if (widget.eventId != null &&
        events.any((event) => event.id == widget.eventId)) {
      selectedEventId = widget.eventId;
    } else if (events.length == 1) {
      selectedEventId = events.first.id;
    }
  }

  void refresh() {
    if (!mounted) return;
    setState(() {
      final available = appStore.todaysEvents;
      if (!isSaving && !available.any((event) => event.id == selectedEventId)) {
        selectedEventId = available.length == 1 ? available.first.id : null;
      }
      if (!isSaving) {
        final removed = quantities.keys.where((id) {
          final product = appStore.productById(id);
          return product == null || !product.isActive;
        }).toList();
        if (removed.isNotEmpty) {
          for (final id in removed) {
            quantities.remove(id);
            selectedVersions.remove(id);
            selectedPrices.remove(id);
          }
          cartNotice = 'Unavailable products were removed. Review your order.';
        }
      }
    });
  }

  bool get productChanged => quantities.keys.any((id) {
    final product = appStore.productById(id);
    return product == null ||
        !product.isActive ||
        product.version != selectedVersions[id] ||
        product.sellingPriceCents != selectedPrices[id];
  });

  void reviewChanges() {
    setState(() {
      for (final id in quantities.keys) {
        final product = appStore.productById(id)!;
        selectedVersions[id] = product.version;
        selectedPrices[id] = product.sellingPriceCents;
      }
      cartNotice = 'Updated prices and recipes accepted. Review the total before saving.';
    });
  }

  @override
  void dispose() {
    appStore.removeListener(refresh);
    super.dispose();
  }

  void changeQuantity(String productId, int change) {
    if (isSaving) return;
    final product = appStore.productById(productId);
    if (product == null || !product.isActive) return;
    setState(() {
      int current = quantities[productId] ?? 0;
      int newQuantity = current + change;

      if (newQuantity <= 0) {
        quantities.remove(productId);
        selectedVersions.remove(productId);
        selectedPrices.remove(productId);
      } else {
        quantities[productId] = newQuantity;
        selectedVersions.putIfAbsent(productId, () => product.version);
        selectedPrices.putIfAbsent(productId, () => product.sellingPriceCents);
      }
    });
  }

  int calculateTotal() {
    int total = 0;

    for (var product in appStore.products) {
      int quantity = quantities[product.id] ?? 0;
      total += product.sellingPriceCents * quantity;
    }

    return total;
  }

  int calculateItems() {
    int total = 0;
    for (int quantity in quantities.values) {
      total += quantity;
    }
    return total;
  }

  Future<void> saveSale() async {
    if (isSaving) return;
    if (appStore.isLoading || appStore.loadError != null || productChanged) {
      refresh();
      return;
    }
    List<BusinessEvent> events = appStore.todaysEvents;

    if (events.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No active event today. Please create an event first.'),
        ),
      );
      return;
    }

    if (selectedEventId == null ||
        !events.any((event) => event.id == selectedEventId)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please select an event.')));
      return;
    }

    List<SaleItem> items = [];
    quantities.forEach((productId, quantity) {
      if (quantity > 0) {
        items.add(
          SaleItem(
            productId: productId,
            quantity: quantity,
            expectedProductVersion: selectedVersions[productId]!,
          ),
        );
      }
    });

    if (items.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please select products.')));
      return;
    }

    setState(() => isSaving = true);
    try {
      Receipt receipt = await appStore.recordSale(
        selectedEventId!,
        items,
        requestId,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sale saved to '
            '${appStore.eventById(receipt.eventId)?.name ?? 'Event'}',
          ),
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
        refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isPhone = MediaQuery.of(context).size.width < 600;
    List<BusinessEvent> events = appStore.todaysEvents;

    BusinessEvent? selectedEvent;
    if (selectedEventId != null) {
      selectedEvent = appStore.eventById(selectedEventId!);
    }

    bool canSave =
        events.isNotEmpty &&
        selectedEvent != null &&
        selectedEvent.status == EventStatus.open &&
        calculateTotal() > 0 &&
        !appStore.isLoading &&
        appStore.loadError == null &&
        !productChanged &&
        !isSaving;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8F6),
      appBar: const SecondaryAppBar(title: 'Record Sale'),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(isPhone ? 16 : 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formatShortDate(DateTime.now()),
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Select Event',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  if (events.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      color: Colors.orange.shade50,
                      child: const Text(
                        'No active event today. Please create an event first.',
                      ),
                    )
                  else if (events.length == 1)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.event_available,
                            color: Color(0xFF285D4D),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(events.first.name)),
                          const Icon(
                            Icons.check_circle,
                            color: Color(0xFF285D4D),
                          ),
                        ],
                      ),
                    )
                  else
                    DropdownButtonFormField<String>(
                      key: ValueKey(selectedEventId),
                      initialValue: selectedEventId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Choose event',
                        border: OutlineInputBorder(),
                      ),
                      items: events.map((event) {
                        return DropdownMenuItem<String>(
                          value: event.id,
                          child: Text(event.name),
                        );
                      }).toList(),
                      onChanged: isSaving
                          ? null
                          : (value) {
                              setState(() {
                                selectedEventId = value;
                              });
                            },
                    ),
                  const SizedBox(height: 25),
                  const Text(
                    'Select Products',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                  if (cartNotice != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(cartNotice!),
                    ),
                  if (productChanged) ...[
                    const Text(
                      'A selected product changed. Review its updated price and recipe.',
                    ),
                    TextButton(
                      onPressed: isSaving ? null : reviewChanges,
                      child: const Text('Accept product updates'),
                    ),
                  ],
                  if (appStore.loadError != null) Text(appStore.loadError!),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: appStore.products
                          .where(
                            (product) => product.isActive && product.id != null,
                          )
                          .map((product) {
                            int quantity = quantities[product.id] ?? 0;

                            return Container(
                              padding: EdgeInsets.all(isPhone ? 12 : 18),
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: Color(0xFFE9EDEA)),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          product.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          formatMoney(
                                            product.sellingPriceCents,
                                          ),
                                          style: const TextStyle(
                                            color: Colors.grey,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (quantity > 0) ...[
                                    quantityButton(
                                      Icons.remove,
                                      () => changeQuantity(product.id!, -1),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '$quantity',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                  ],
                                  quantityButton(
                                    Icons.add,
                                    () => changeQuantity(product.id!, 1),
                                  ),
                                ],
                              ),
                            );
                          })
                          .toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(isPhone ? 16 : 22),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFE8ECE9))),
            ),
            child: SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 550) {
                    return Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Total',
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                  Text('${calculateItems()} items'),
                                ],
                              ),
                            ),
                            Text(
                              formatMoney(calculateTotal()),
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: FilledButton(
                            onPressed: canSave ? saveSale : null,
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF285D4D),
                            ),
                            child: Text(isSaving ? 'Saving...' : 'Save Sale'),
                          ),
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total',
                              style: TextStyle(color: Colors.grey),
                            ),
                            Text('${calculateItems()} items'),
                          ],
                        ),
                      ),
                      Text(
                        formatMoney(calculateTotal()),
                        style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 24),
                      SizedBox(
                        width: 160,
                        height: 46,
                        child: FilledButton(
                          onPressed: canSave ? saveSale : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF285D4D),
                          ),
                          child: Text(isSaving ? 'Saving...' : 'Save Sale'),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget quantityButton(IconData icon, VoidCallback onPressed) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFD5DED9)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Icon(icon, size: 18, color: const Color(0xFF285D4D)),
      ),
    );
  }
}

class ReceiptDetailsPage extends StatelessWidget {
  final String receiptId;

  const ReceiptDetailsPage({super.key, required this.receiptId});

  @override
  Widget build(BuildContext context) {
    final appStore = context.read<AppStore>();
    bool isPhone = MediaQuery.of(context).size.width < 600;

    return AnimatedBuilder(
      animation: appStore,
      builder: (context, child) {
        Receipt? receipt = appStore.receiptById(receiptId);

        if (receipt == null) {
          return const Scaffold(body: Center(child: Text('Receipt not found')));
        }

        BusinessEvent? event = appStore.eventById(receipt.eventId);
        int totalItems = 0;
        for (var item in receipt.items) {
          totalItems += item.quantity;
        }

        return Scaffold(
          backgroundColor: const Color(0xFFF7F8F6),
          appBar: SecondaryAppBar(title: receipt.id),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(isPhone ? 16 : 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event?.name ?? 'Event',
                        style: const TextStyle(color: Colors.grey),
                      ),
                      const SizedBox(height: 22),
                      const Text(
                        'Products',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: receipt.items.map((item) {
                            return ListTile(
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: isPhone ? 12 : 18,
                              ),
                              title: Text(item.productNameSnapshot),
                              subtitle: Text(
                                '${item.quantity} x '
                                '${formatMoney(item.unitSellingPriceCents)}',
                              ),
                              trailing: Text(
                                formatMoney(item.lineRevenueCents()),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Recorded: ${formatShortDate(receipt.soldAt)} '
                        '${receiptTime(receipt.soldAt)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('$totalItems items'),
                      if (receipt.status == ReceiptStatus.voided)
                        const Padding(
                          padding: EdgeInsets.only(top: 15),
                          child: Text(
                            'This receipt has been undone.',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(isPhone ? 16 : 22),
                color: Colors.white,
                child: SafeArea(
                  top: false,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth < 450) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total',
                              style: TextStyle(color: Colors.grey),
                            ),
                            Text(
                              formatMoney(receipt.totalRevenueCents()),
                              style: const TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              height: 45,
                              child: FilledButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Back to Sales'),
                              ),
                            ),
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Total',
                                  style: TextStyle(color: Colors.grey),
                                ),
                                Text(
                                  formatMoney(receipt.totalRevenueCents()),
                                  style: const TextStyle(
                                    fontSize: 25,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Back to Sales'),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class UndoReceiptPage extends StatefulWidget {
  final String receiptId;

  const UndoReceiptPage({super.key, required this.receiptId});

  @override
  State<UndoReceiptPage> createState() => _UndoReceiptPageState();
}

class _UndoReceiptPageState extends State<UndoReceiptPage> {
  bool isSaving = false;
  String get receiptId => widget.receiptId;
  AppStore get appStore => context.read<AppStore>();

  @override
  Widget build(BuildContext context) {
    bool isPhone = MediaQuery.of(context).size.width < 600;
    final store = context.watch<AppStore>();
    Receipt? receipt = store.receiptById(receiptId);

    if (receipt == null) {
      return const Scaffold(body: Center(child: Text('Receipt not found')));
    }

    final event = store.eventById(receipt.eventId);
    final blockedReason = receipt.status == ReceiptStatus.voided
        ? 'This receipt has already been undone.'
        : event == null
        ? 'The original event is unavailable.'
        : event.status != EventStatus.open
        ? 'This event is closed. Its receipts cannot be undone.'
        : receipt.items.isEmpty ||
              receipt.items.any((line) => line.allocations.isEmpty)
        ? 'This old receipt has no stock allocations. Automatic undo is unavailable.'
        : null;

    int totalItems = 0;
    for (var item in receipt.items) {
      totalItems += item.quantity;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8F6),
      appBar: const SecondaryAppBar(title: 'Undo Receipt'),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isPhone ? 16 : 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Undo receipt $receiptId?',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 18),
            Text(
              '$totalItems items - '
              '${formatMoney(receipt.totalRevenueCents())}',
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 10),
            Text(
              blockedReason ?? 'This receipt will be marked as undone and its original stock quantities and costs restored.',
            ),
            const SizedBox(height: 25),
            SizedBox(
              width: isPhone ? double.infinity : 180,
              height: 45,
              child: OutlinedButton(
                onPressed:
                    isSaving ||
                        blockedReason != null ||
                        store.isLoading ||
                        store.loadError != null
                    ? null
                    : () async {
                        if (isSaving) return;
                        setState(() => isSaving = true);
                        try {
                          await appStore.undoSale(receiptId);
                          if (!context.mounted) return;
                          Navigator.pop(context);
                        } catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text(e.toString())));
                        } finally {
                          if (mounted) setState(() => isSaving = false);
                        }
                      },
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.orange,
                  side: const BorderSide(color: Colors.orange),
                ),
                child: Text(isSaving ? 'Undoing...' : 'Undo Receipt'),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }
}

String receiptTime(DateTime date) {
  int hour = date.hour;
  String minute = date.minute.toString().padLeft(2, '0');
  String period = hour >= 12 ? 'PM' : 'AM';

  hour = hour % 12;
  if (hour == 0) hour = 12;

  return '$hour:$minute $period';
}
