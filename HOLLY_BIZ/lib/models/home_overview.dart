import 'package:cloud_firestore/cloud_firestore.dart';

// Read-only projections of the team's existing Firestore fields.
DateTime readHomeDate(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) {
    final offset = RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false);
    return DateTime.parse(offset.hasMatch(value) ? value : '$value+08:00');
  }
  throw const FormatException('Missing or invalid date.');
}

DateTime malaysiaDay(DateTime value) {
  final local = value.toUtc().add(const Duration(hours: 8));
  return DateTime.utc(local.year, local.month, local.day);
}

String homeDateLabel(DateTime day, {bool year = false}) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${day.day} ${months[day.month - 1]}${year ? ' ${day.year}' : ''}';
}

String homeMoney(int cents) {
  final whole = (cents.abs() ~/ 100).toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return '${cents < 0 ? '-' : ''}RM $whole.${(cents.abs() % 100).toString().padLeft(2, '0')}';
}

class HomeEvent {
  const HomeEvent({
    required this.id,
    required this.name,
    required this.startDate,
  });
  final String id;
  final String name;
  final DateTime startDate;

  factory HomeEvent.fromMap(String id, Map<String, dynamic> data) {
    final name = (data['name'] as String? ?? '').trim();
    return HomeEvent(
      id: id,
      name: name.isEmpty ? 'Unnamed event' : name,
      startDate: readHomeDate(data['startDate']),
    );
  }

  static HomeEvent? latest(List<Map<String, dynamic>> records) {
    HomeEvent? latestEvent;
    for (final data in records) {
      final event = HomeEvent.fromMap(data['id'] as String, data);
      if (latestEvent == null ||
          event.startDate.isAfter(latestEvent.startDate)) {
        latestEvent = event;
      } else if (event.startDate == latestEvent.startDate &&
          event.id.compareTo(latestEvent.id) < 0) {
        // Equal dates use document ID so snapshot order cannot change the result.
        latestEvent = event;
      }
    }
    return latestEvent;
  }
}

String getBestSeller(List<Map<String, dynamic>> receipts, String eventId) {
  final quantities = <String, int>{};
  final names = <String, String>{};

  // Add up each product's quantity for the whole event.
  for (final receipt in receipts) {
    final status = (receipt['status'] as String? ?? 'active').toLowerCase();
    if (receipt['eventId'] != eventId || status != 'active') continue;

    for (final raw in receipt['items'] as List) {
      final item = raw as Map;
      final id = item['productId'] as String;
      final quantity = item['quantity'] as int;
      quantities[id] = (quantities[id] ?? 0) + quantity;
      names[id] = item['productNameSnapshot'] as String;
    }
  }

  if (quantities.isEmpty) return 'No sales yet';

  // Find the highest quantity sold.
  var highest = 0;
  for (final quantity in quantities.values) {
    if (quantity > highest) highest = quantity;
  }

  // Include all products if they have the same top quantity.
  final winners = <String>[];
  for (final id in quantities.keys) {
    if (quantities[id] == highest) {
      winners.add('${names[id]} · $highest sold');
    }
  }
  return winners.join(', ');
}

class HomeFinance {
  const HomeFinance({
    required this.day,
    this.salesCents = 0,
    this.profitCents = 0,
  });
  final DateTime day;
  final int salesCents;
  final int profitCents;

  factory HomeFinance.calculate({
    required String eventId,
    required DateTime now,
    required List<Map<String, dynamic>> receipts,
    required List<Map<String, dynamic>> entries,
  }) {
    final today = malaysiaDay(now);
    var revenue = 0;
    var profit = 0;
    for (final receipt in receipts) {
      if (receipt['eventId'] != eventId) continue;
      final status = (receipt['status'] as String? ?? 'active').toLowerCase();
      if (status == 'voided') continue;
      if (status != 'active') {
        throw const FormatException('Invalid receipt status.');
      }
      if (malaysiaDay(readHomeDate(receipt['soldAt'])) != today) continue;
      for (final raw in receipt['items'] as List) {
        final line = raw as Map;
        final sales =
            (line['quantity'] as int) * (line['unitSellingPriceCents'] as int);
        revenue += sales;
        // lineCostCents already covers the whole line, including its quantity.
        profit += sales - (line['lineCostCents'] as int);
      }
    }
    for (final entry in entries) {
      if (malaysiaDay(readHomeDate(entry['occurredAt'])) != today) continue;
      final amount = entry['amountCents'] as int;
      if (entry['type'] == 'additionalIncome') {
        profit += amount;
      } else if (entry['type'] == 'operatingExpense') {
        profit -= amount;
      } else {
        throw const FormatException('Invalid financial entry type.');
      }
    }
    return HomeFinance(day: today, salesCents: revenue, profitCents: profit);
  }
}

// Read-only view of Ling's saved financial summary for the whole event.
class HomeEventFinance {
  const HomeEventFinance({
    required this.salesRevenueCents,
    required this.additionalIncomeCents,
    required this.operatingExpenseCents,
    required this.cogsCents,
    required this.receiptCount,
  });

  final int salesRevenueCents;
  final int additionalIncomeCents;
  final int operatingExpenseCents;
  final int cogsCents;
  final int receiptCount;

  factory HomeEventFinance.fromMap(Map<String, dynamic> data) {
    return HomeEventFinance(
      salesRevenueCents: data['salesRevenueCents'] as int,
      additionalIncomeCents: data['additionalIncomeCents'] as int,
      operatingExpenseCents: data['operatingExpenseCents'] as int,
      cogsCents: data['cogsCents'] as int,
      receiptCount: data['receiptCount'] as int,
    );
  }

  int get totalIncomeCents => salesRevenueCents + additionalIncomeCents;
  int get totalExpensesCents => cogsCents + operatingExpenseCents;
  int get profitCents => totalIncomeCents - totalExpensesCents;
}

class ExpiringStock {
  const ExpiringStock({
    required this.batchId,
    required this.ingredientName,
    required this.expiryDay,
    required this.milliUnits,
    required this.unit,
  });
  final String batchId;
  final String ingredientName;
  final DateTime expiryDay;
  final int milliUnits;
  final String unit;

  String get quantityLabel {
    final amount = (milliUnits / 1000)
        .toStringAsFixed(3)
        .replaceFirst(RegExp(r'\.?0+$'), '');
    return '$amount $unit';
  }

  static List<ExpiringStock> fromRecords({
    required List<Map<String, dynamic>> ingredients,
    required List<Map<String, dynamic>> batches,
    required DateTime now,
  }) {
    final ingredientsById = <String, Map<String, dynamic>>{};
    for (final ingredient in ingredients) {
      ingredientsById[ingredient['id'] as String] = ingredient;
    }
    final today = malaysiaDay(now);
    final cutoff = today.add(const Duration(days: 3));
    final result = <ExpiringStock>[];
    for (final batch in batches) {
      final quantity = batch['remainingQuantity'] as Map;
      final remaining = (quantity['milliUnits'] as num).toInt();
      if (remaining <= 0) continue;
      if (malaysiaDay(readHomeDate(batch['receivedAt'])).isAfter(today)) {
        continue;
      }
      final expiry = malaysiaDay(readHomeDate(batch['expiryDate']));
      if (expiry.isAfter(cutoff)) continue;
      final ingredientId = batch['ingredientId'] as String;
      final ingredient = ingredientsById[ingredientId];
      if (ingredient?['isActive'] == false) continue;
      result.add(
        ExpiringStock(
          batchId: batch['id'] as String,
          ingredientName:
              ingredient?['name'] as String? ??
              'Unknown ingredient ($ingredientId)',
          expiryDay: expiry,
          milliUnits: remaining,
          unit: quantity['unit'] as String,
        ),
      );
    }
    result.sort((a, b) {
      final date = a.expiryDay.compareTo(b.expiryDay);
      return date != 0 ? date : a.batchId.compareTo(b.batchId);
    });
    return result;
  }
}
