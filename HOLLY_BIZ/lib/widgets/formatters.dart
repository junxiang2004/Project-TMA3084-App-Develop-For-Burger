import '../models/enums.dart';
import '../models/inventory_models.dart';

const List<String> kShortMonths = <String>[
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

String formatMoney(int cents) {
  final bool isNegative = cents < 0;
  final int absCents = cents.abs();
  final String formatted = (absCents / 100.0).toStringAsFixed(2);
  return isNegative ? '-RM $formatted' : 'RM $formatted';
}

String _formatIntWithCommas(int number) {
  final String raw = number.toString();
  final RegExp reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
  return raw.replaceAllMapped(reg, (Match m) => '${m[1]},');
}

String formatQuantity(Quantity value) {
  final String numStr = value.milliUnits % 1000 == 0
      ? _formatIntWithCommas(value.milliUnits ~/ 1000)
      : (value.milliUnits / 1000.0)
            .toStringAsFixed(3)
            .replaceFirst(RegExp(r'\.?0+$'), '');

  if (value.unit == MeasurementUnit.pcs) {
    return value.milliUnits == 1000 ? '$numStr pc' : '$numStr pcs';
  }
  return '$numStr ${value.unit.name}';
}

String formatEditableQuantity(int milliUnits) {
  if (milliUnits <= 0) return '0';
  if (milliUnits % 1000 == 0) {
    return (milliUnits ~/ 1000).toString();
  }
  return (milliUnits / 1000.0)
      .toStringAsFixed(3)
      .replaceFirst(RegExp(r'\.?0+$'), '');
}

int parseMilliUnits(String raw) {
  final double? parsed = double.tryParse(raw.trim());
  if (parsed == null || parsed <= 0) return 0;
  return (parsed * 1000).round();
}

String formatShortDate(DateTime date) {
  return '${date.day} ${kShortMonths[date.month - 1]}';
}

String formatFullDate(DateTime date) {
  return '${date.day} ${kShortMonths[date.month - 1]} ${date.year}';
}
