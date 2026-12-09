
import 'package:flutter/material.dart';

VoidCallback? homeNavigationCallback;

void goHome(BuildContext context) {
  if (homeNavigationCallback != null) {
    homeNavigationCallback!();
  } else {
    Navigator.popUntil(
      context,
          (route) => route.isFirst,
    );
  }
}

String formatMoney(int cents) {
  String whole = (cents.abs() ~/ 100).toString();

  whole = whole.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
        (match) => '${match[1]},',
  );

  String decimal = (cents.abs() % 100)
      .toString()
      .padLeft(2, '0');

  String sign = cents < 0 ? '-' : '';

  return '${sign}RM $whole.$decimal';
}

String monthName(int month) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr',
    'May', 'Jun', 'Jul', 'Aug',
    'Sep', 'Oct', 'Nov', 'Dec',
  ];

  return months[month - 1];
}

String formatShortDate(DateTime date) {
  return '${date.day} ${monthName(date.month)} ${date.year}';
}

String formatDateRange(
    DateTime start,
    DateTime end,
    ) {
  if (start.month == end.month &&
      start.year == end.year) {
    return '${start.day}-${end.day} '
        '${monthName(end.month)} ${end.year}';
  }

  return '${formatShortDate(start)} - '
      '${formatShortDate(end)}';
}

class SecondaryAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  final String title;

  const SecondaryAppBar({
    super.key,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: Colors.white,
      elevation: 0,

      leading: IconButton(
        icon: const Icon(
          Icons.arrow_back,
          size: 20,
        ),
        onPressed: () {
          Navigator.maybePop(context);
        },
      ),

      title: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),

      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 18),
          child: OutlinedButton(
            onPressed: () {
              goHome(context);
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF285D4D),
              side: const BorderSide(
                color: Color(0xFF9EB7AE),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Home'),
          ),
        ),
      ],
    );
  }

  @override
  Size get preferredSize =>
      const Size.fromHeight(kToolbarHeight);
}

class InfoRow extends StatelessWidget {
  final String title;
  final String value;

  const InfoRow({
    super.key,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF68756F),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class ConfirmDialog {
  static Future<bool> show(
      BuildContext context, {
        required String title,
        required String message,
        String confirmText = 'Confirm',
      }) async {
    bool? result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: Text(confirmText),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }
}
