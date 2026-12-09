import 'package:flutter/material.dart';

VoidCallback? homeNavigationCallback;

void goHome(BuildContext context) {
  if (homeNavigationCallback != null) {
    homeNavigationCallback!();
  } else {
    Navigator.popUntil(context, (route) => route.isFirst);
  }
}

String formatMoney(int cents) {
  return 'RM ${(cents / 100).toStringAsFixed(2)}';
}

String formatShortDate(DateTime date) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String formatDateRange(DateTime start, DateTime end) {
  return '${formatShortDate(start)} - ${formatShortDate(end)}';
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
      foregroundColor: const Color(0xFF263D34),
      elevation: 0,
      title: Text(title),
      actions: [
        TextButton(
          onPressed: () => goHome(context),
          child: const Text('Home'),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
