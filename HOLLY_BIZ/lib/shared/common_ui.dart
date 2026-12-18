import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

export '../widgets/formatters.dart'
    show formatMoney, formatShortDate, formatFullDate;

const hollyPrimary = Color(0xFF285A47);
const hollyBackground = Color(0xFFFCFDFB);

void goHome(BuildContext context) {
  final route = ModalRoute.of(context)?.settings.name;
  if (route == '/' || route == '/home') return;
  Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);
}

void goBack(BuildContext context) {
  if (Navigator.canPop(context)) {
    Navigator.pop(context);
  } else {
    goHome(context);
  }
}

class SecondaryAppBar extends StatelessWidget implements PreferredSizeWidget {
  const SecondaryAppBar({
    super.key,
    required this.title,
    this.showBackButton = true,
  });
  final String title;
  final bool showBackButton;
  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
  @override
  Widget build(BuildContext context) => AppBar(
    title: Text(title),
    backgroundColor: hollyBackground,
    automaticallyImplyLeading: false,
    leading: showBackButton
        ? IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back),
            onPressed: () => goBack(context),
          )
        : null,
    actions: [
      if (showBackButton)
        TextButton(onPressed: () => goHome(context), child: const Text('Home')),
    ],
  );
}

class MainNavigationBar extends StatelessWidget {
  const MainNavigationBar({
    super.key,
    required this.selectedIndex,
    this.compact = false,
  });
  final int selectedIndex;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    const labels = ['Home', 'Sales', 'Stock', 'More'];
    const routes = ['/home', '/sales', '/inventory', '/more'];
    const icons = ['home', 'sales', 'stock'];
    final navigation = NavigationBar(
      height: compact ? 72 : null,
      selectedIndex: selectedIndex,
      backgroundColor: hollyBackground,
      indicatorColor: compact ? Colors.transparent : const Color(0xFFDCECE3),
      onDestinationSelected: (index) {
        final currentRoute = ModalRoute.of(context)?.settings.name;
        if (currentRoute == routes[index] ||
            (index == 0 && currentRoute == '/')) {
          return;
        }
        Navigator.pushNamedAndRemoveUntil(context, routes[index], (_) => false);
      },
      destinations: List.generate(
        labels.length,
        (index) => NavigationDestination(
          label: labels[index],
          icon: index == 3
              ? Icon(
                  Icons.more_horiz,
                  size: compact ? 20 : null,
                  color: compact ? const Color(0xFF626F65) : null,
                )
              : SvgPicture.asset(
                  'assets/icons/${icons[index]}.svg',
                  width: compact ? 20 : 24,
                  height: compact ? 20 : 24,
                  colorFilter: ColorFilter.mode(
                    index == selectedIndex
                        ? hollyPrimary
                        : compact
                        ? const Color(0xFF626F65)
                        : Colors.black54,
                    BlendMode.srcIn,
                  ),
                ),
        ),
      ),
    );
    if (!compact) return navigation;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFE8ECE7))),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 1, 24, 0),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            labelTextStyle: WidgetStateProperty.resolveWith(
              (states) => TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                height: 1.5,
                fontWeight: FontWeight.w500,
                color: states.contains(WidgetState.selected)
                    ? hollyPrimary
                    : const Color(0xFF626F65),
              ),
            ),
          ),
          child: navigation,
        ),
      ),
    );
  }
}
