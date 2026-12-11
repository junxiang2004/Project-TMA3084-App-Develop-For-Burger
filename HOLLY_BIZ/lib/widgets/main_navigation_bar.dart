import 'package:flutter/material.dart';

const Color _kPrimaryGreen = Color(0xFF23533A);
const Color _kBackgroundWhite = Color(0xFFFFFFFF);
const Color _kBorderGrey = Color(0xFFE5E7EB);
const Color _kTextMuted = Color(0xFF6B7280);

class MainNavigationBar extends StatelessWidget {
  final int selectedIndex;

  const MainNavigationBar({required this.selectedIndex, super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: _kBackgroundWhite,
        border: Border(top: BorderSide(color: _kBorderGrey, width: 1)),
      ),
      child: NavigationBar(
        height: 60,
        backgroundColor: _kBackgroundWhite,
        elevation: 0,
        indicatorColor: Colors.transparent,
        selectedIndex: selectedIndex,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (int index) {
          if (index == selectedIndex) return;
          if (index == 2) {
            Navigator.of(context).pushReplacementNamed('/inventory');
          } else if (index == 3) {
            Navigator.of(context).pushNamed('/product-costing');
          }
        },
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.home_outlined, size: 20, color: _kTextMuted),
            selectedIcon: Icon(Icons.home, size: 20, color: _kPrimaryGreen),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined, size: 20, color: _kTextMuted),
            selectedIcon: Icon(
              Icons.bar_chart,
              size: 20,
              color: _kPrimaryGreen,
            ),
            label: 'Sales',
          ),
          NavigationDestination(
            icon: Icon(
              Icons.inventory_2_outlined,
              size: 20,
              color: _kTextMuted,
            ),
            selectedIcon: Icon(
              Icons.inventory_2_outlined,
              size: 20,
              color: _kPrimaryGreen,
            ),
            label: 'Stock',
          ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz, size: 20, color: _kTextMuted),
            selectedIcon: Icon(
              Icons.more_horiz,
              size: 20,
              color: _kPrimaryGreen,
            ),
            label: 'More',
          ),
        ],
      ),
    );
  }
}
