
import 'package:flutter/material.dart';
import '../../shared/main_share.dart';

class SalesPage extends StatelessWidget {
  const SalesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appStore,
      builder: (context, child) {
        List<Receipt> receipts = appStore.activeReceipts;
        List<BusinessEvent> todaysEvents = appStore.todaysEvents;

        String eventName;

        if (todaysEvents.length == 1) {
          eventName = todaysEvents.first.name;
        } else if (todaysEvents.length > 1) {
          eventName = 'Multiple events available';
        } else {
          eventName = 'No active F07 today';
        }

        return Scaffold(
          backgroundColor: const Color(0xFFF7F8F6),
          appBar: const SecondaryAppBar(
            title: 'Sales',
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 1100,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatShortDate(DateTime.now()),
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      eventName,
                      style: const TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 25),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(25),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Sales today',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            formatMoney(appStore.salesTodayCents),
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF293A33),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),
                    const Text(
                      'Recent receipts',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: receipts.isEmpty
                          ? const Padding(
                        padding: EdgeInsets.all(25),
                        child: Center(
                          child: Text('No recent receipts'),
                        ),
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
                                  builder: (context) =>
                                      ReceiptDetailsPage(
                                        receiptId: receipt.id,
                                      ),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(18),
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
                                            fontWeight:
                                            FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          '$totalItems items · '
                                              '${receipt.items.length} products · '
                                              '${_receiptTime(receipt.soldAt)}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          appStore.eventById(
                                            receipt.eventId,
                                          )?.name ??
                                              'Event',
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    formatMoney(
                                      receipt.totalRevenueCents(),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(
                                    Icons.chevron_right,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextButton(
                      onPressed: () {
                        Receipt? receipt =
                            appStore.latestActiveReceipt;

                        if (receipt == null) return;

                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                UndoReceiptPage(
                                  receiptId: receipt.id,
                                ),
                          ),
                        );
                      },
                      child: const Text(
                        'Undo last receipt',
                        style: TextStyle(
                          color: Color(0xFF668278),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                            const RecordSalePage(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Record sale'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF285D4D),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 25,
                          vertical: 16,
                        ),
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

class RecordSalePage extends StatefulWidget {
  final String? eventId;

  const RecordSalePage({
    super.key,
    this.eventId,
  });

  @override
  State<RecordSalePage> createState() =>
      _RecordSalePageState();
}

class _RecordSalePageState extends State<RecordSalePage> {
  Map<String, int> quantities = {};

  String? selectedEventId;

  late String requestId;

  @override
  void initState() {
    super.initState();

    requestId =
        DateTime.now().microsecondsSinceEpoch.toString();

    List<BusinessEvent> matchingEvents =
        appStore.todaysEvents;

    if (widget.eventId != null &&
        matchingEvents.any(
              (event) => event.id == widget.eventId,
        )) {
      selectedEventId = widget.eventId;
    } else if (matchingEvents.length == 1) {
      selectedEventId = matchingEvents.first.id;
    } else {
      selectedEventId = null;
    }
  }

  void changeQuantity(String productId, int amount) {
    setState(() {
      int current = quantities[productId] ?? 0;
      int updated = current + amount;

      if (updated <= 0) {
        quantities.remove(productId);
      } else {
        quantities[productId] = updated;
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

    for (var quantity in quantities.values) {
      total += quantity;
    }

    return total;
  }

  Future<void> saveSale() async {
    List<BusinessEvent> matchingEvents =
        appStore.todaysEvents;

    if (matchingEvents.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No active F07 for today. Please create an F07 first.',
          ),
        ),
      );
      return;
    }

    if (selectedEventId == null ||
        !matchingEvents.any(
              (event) => event.id == selectedEventId,
        )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an F07.'),
        ),
      );
      return;
    }

    List<SaleItem> items = [];

    quantities.forEach((productId, quantity) {
      if (quantity > 0) {
        items.add(
          SaleItem(
            productId: productId,
            quantity: quantity,
          ),
        );
      }
    });

    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select products'),
        ),
      );
      return;
    }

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
                '${appStore.eventById(receipt.eventId)?.name}',
          ),
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    List<BusinessEvent> matchingEvents =
        appStore.todaysEvents;

    BusinessEvent? selectedEvent =
    selectedEventId == null
        ? null
        : appStore.eventById(selectedEventId!);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8F6),
      appBar: const SecondaryAppBar(
        title: 'Record sale',
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 1000,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatShortDate(DateTime.now()),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 15),
                      const Text(
                        'Event',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (matchingEvents.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'No active F07 scheduled for today. '
                                'Please create a new F07 first.',
                            style: TextStyle(
                              color: Colors.deepOrange,
                            ),
                          ),
                        )
                      else if (matchingEvents.length == 1)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(
                              color: const Color(0xFFE0E8E3),
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.event_available,
                                color: Color(0xFF285D4D),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  matchingEvents.first.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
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
                            labelText: 'Select F07',
                            border: OutlineInputBorder(),
                          ),
                          items: matchingEvents.map((event) {
                            return DropdownMenuItem<String>(
                              value: event.id,
                              child: Text(event.name),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              selectedEventId = value;
                            });
                          },
                        ),
                      const SizedBox(height: 25),
                      const Text(
                        'Select products',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: appStore.products.map((product) {
                            int quantity =
                                quantities[product.id] ?? 0;

                            return Container(
                              padding: const EdgeInsets.all(18),
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: Color(0xFFE9EDEA),
                                  ),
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
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          formatMoney(
                                            product.sellingPriceCents,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (quantity > 0) ...[
                                    _QuantityButton(
                                      icon: Icons.remove,
                                      onTap: () {
                                        changeQuantity(
                                          product.id,
                                          -1,
                                        );
                                      },
                                    ),
                                    const SizedBox(width: 15),
                                    Text(
                                      '$quantity',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 15),
                                  ],
                                  _QuantityButton(
                                    icon: Icons.add,
                                    onTap: () {
                                      changeQuantity(
                                        product.id,
                                        1,
                                      );
                                    },
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(
                  color: Color(0xFFE8ECE9),
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total',
                          style: TextStyle(
                            color: Colors.grey,
                          ),
                        ),
                        Text(
                          '${calculateItems()} items',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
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
                  const SizedBox(width: 25),
                  SizedBox(
                    width: 150,
                    height: 45,
                    child: FilledButton(
                      onPressed:
                      matchingEvents.isEmpty ||
                          selectedEvent == null ||
                          selectedEvent.status ==
                              EventStatus.closed ||
                          calculateTotal() == 0
                          ? null
                          : saveSale,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF285D4D),
                      ),
                      child: const Text('Save sale'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ReceiptDetailsPage extends StatelessWidget {
  final String receiptId;

  const ReceiptDetailsPage({
    super.key,
    required this.receiptId,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appStore,
      builder: (context, child) {
        Receipt? receipt = appStore.receiptById(receiptId);

        if (receipt == null) {
          return const Scaffold(
            body: Center(
              child: Text('Receipt not found'),
            ),
          );
        }

        BusinessEvent? event =
        appStore.eventById(receipt.eventId);

        int totalItems = 0;

        for (var item in receipt.items) {
          totalItems += item.quantity;
        }

        return Scaffold(
          backgroundColor: const Color(0xFFF7F8F6),
          appBar: SecondaryAppBar(
            title: receipt.id,
          ),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(28),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 1000,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event?.name ?? 'Event',
                            style: const TextStyle(
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 25),
                          const Text(
                            'Products',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: receipt.items.map((item) {
                                return ListTile(
                                  title: Text(
                                    item.productNameSnapshot,
                                  ),
                                  subtitle: Text(
                                    '${item.quantity} x '
                                        '${formatMoney(item.unitSellingPriceCents)}',
                                  ),
                                  trailing: Text(
                                    formatMoney(
                                      item.lineRevenueCents(),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 25),
                          Text(
                            'Recorded · '
                                '${formatShortDate(receipt.soldAt)} · '
                                '${_receiptTime(receipt.soldAt)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '$totalItems items',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                          if (receipt.status == ReceiptStatus.voided)
                            const Padding(
                              padding: EdgeInsets.only(top: 15),
                              child: Text(
                                'This receipt has been undone.',
                                style: TextStyle(
                                  color: Colors.red,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                color: Colors.white,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total',
                            style: TextStyle(
                              color: Colors.grey,
                            ),
                          ),
                          Text(
                            formatMoney(
                              receipt.totalRevenueCents(),
                            ),
                            style: const TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      onPressed: () {
                        Navigator.pop(context);
                      },
                      child: const Text('Back to F03'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class UndoReceiptPage extends StatelessWidget {
  final String receiptId;

  const UndoReceiptPage({
    super.key,
    required this.receiptId,
  });

  @override
  Widget build(BuildContext context) {
    Receipt? receipt = appStore.receiptById(receiptId);

    if (receipt == null) {
      return const Scaffold(
        body: Center(
          child: Text('Receipt not found'),
        ),
      );
    }

    int totalItems = 0;

    for (var item in receipt.items) {
      totalItems += item.quantity;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8F6),
      appBar: const SecondaryAppBar(
        title: '',
      ),
      body: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 30),
            Text(
              'Undo receipt $receiptId?',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              '$totalItems items · '
                  '${formatMoney(receipt.totalRevenueCents())}',
              style: const TextStyle(
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Stock will be restored.',
              style: TextStyle(
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 25),
            OutlinedButton(
              onPressed: () async {
                try {
                  await appStore.undoSale(receiptId);

                  if (!context.mounted) return;

                  Navigator.pop(context);
                } catch (e) {
                  if (!context.mounted) return;

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(e.toString()),
                    ),
                  );
                }
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.orange,
                side: const BorderSide(
                  color: Colors.orange,
                ),
              ),
              child: const Text('Undo receipt'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuantityButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _QuantityButton({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          border: Border.all(
            color: const Color(0xFFE0E8E3),
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          icon,
          size: 16,
          color: const Color(0xFF285D4D),
        ),
      ),
    );
  }
}

String _receiptTime(DateTime date) {
  int hour = date.hour;

  String minute =
  date.minute.toString().padLeft(2, '0');

  String period = hour >= 12 ? 'PM' : 'AM';

  hour = hour % 12;

  if (hour == 0) hour = 12;

  return '$hour:$minute $period';
}
