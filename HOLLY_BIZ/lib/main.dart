
import 'package:flutter/material.dart';

import 'shared/main_share.dart';
import 'screens/F03/sales_pages.dart';
import 'screens/F07/event_pages.dart';
void main() {
  runApp(const HollyBizApp());
}

class HollyBizApp extends StatelessWidget {
  const HollyBizApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'HollyBiz',

      theme: ThemeData(
        useMaterial3: true,

        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF285D4D),
        ),

        scaffoldBackgroundColor:
        const Color(0xFFF7F8F6),

        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF263D34),
          elevation: 0,
        ),
      ),

      home: const WebDashboardPage(),
    );
  }
}

class WebDashboardPage extends StatefulWidget {
  const WebDashboardPage({super.key});

  @override
  State<WebDashboardPage> createState() =>
      _WebDashboardPageState();
}

class _WebDashboardPageState
    extends State<WebDashboardPage> {

  int selectedIndex = 0;

  @override
  void initState() {
    super.initState();

    homeNavigationCallback = () {
      if (!mounted) return;

      Navigator.of(context).popUntil(
            (route) => route.isFirst,
      );

      setState(() {
        selectedIndex = 0;
      });
    };
  }

  @override
  void dispose() {
    homeNavigationCallback = null;
    super.dispose();
  }

  Widget menuItem(
      int index,
      IconData icon,
      String title,
      ) {
    bool selected = selectedIndex == index;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 4,
      ),

      child: InkWell(
        borderRadius: BorderRadius.circular(8),

        onTap: () {
          setState(() {
            selectedIndex = index;
          });
        },

        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),

          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFF376B58)
                : Colors.transparent,

            borderRadius: BorderRadius.circular(8),
          ),

          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected
                    ? Colors.white
                    : const Color(0xFFD0DDD6),
              ),

              const SizedBox(width: 13),

              Text(
                title,
                style: TextStyle(
                  fontSize: 14,

                  fontWeight: selected
                      ? FontWeight.w600
                      : FontWeight.normal,

                  color: selected
                      ? Colors.white
                      : const Color(0xFFD0DDD6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget showContent() {
    switch (selectedIndex) {
      case 0:
        return const BlankContentPage(
          title: 'Dashboard',
        );

      case 1:
        return SalesPage();

      case 2:
        return EventPage();

      case 3:
        return const BlankContentPage(
          title: 'Stock',
        );

      case 4:
        return const BlankContentPage(
          title: 'Products',
        );

      case 5:
        return const BlankContentPage(
          title: 'Reports',
        );

      case 6:
        return const BlankContentPage(
          title: 'More',
        );

      default:
        return const BlankContentPage(
          title: 'Dashboard',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8F6),

      body: LayoutBuilder(
        builder: (context, constraints) {
          double sidebarWidth =
          constraints.maxWidth < 850 ? 190 : 235;

          return Row(
            children: [
              Container(
                width: sidebarWidth,
                height: double.infinity,
                color: const Color(0xFF203D34),

                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,

                  children: [
                    Container(
                      height: 80,

                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                      ),

                      alignment: Alignment.centerLeft,

                      child: Row(
                        children: [
                          const Icon(
                            Icons.storefront,
                            color: Colors.white,
                            size: 27,
                          ),

                          const SizedBox(width: 10),

                          const Text(
                            'HollyBiz',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const Divider(
                      color: Color(0xFF526C61),
                      height: 1,
                    ),

                    const SizedBox(height: 22),

                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 25,
                      ),

                      child: Text(
                        'MENU',
                        style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 1.5,
                          color: Color(0xFF9BB0A5),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    menuItem(
                      0,
                      Icons.dashboard_outlined,
                      'Dashboard',
                    ),

                    menuItem(
                      1,
                      Icons.point_of_sale_outlined,
                      'Sales',
                    ),

                    menuItem(
                      2,
                      Icons.event_outlined,
                      'Event',
                    ),

                    menuItem(
                      3,
                      Icons.inventory_2_outlined,
                      'Stock',
                    ),

                    menuItem(
                      4,
                      Icons.shopping_bag_outlined,
                      'Products',
                    ),

                    menuItem(
                      5,
                      Icons.bar_chart_outlined,
                      'Reports',
                    ),

                    menuItem(
                      6,
                      Icons.more_horiz,
                      'More',
                    ),

                    const Spacer(),

                    const Divider(
                      color: Color(0xFF526C61),
                    ),

                    const Padding(
                      padding: EdgeInsets.all(20),

                      child: Text(
                        'HollyBiz Management System',
                        style: TextStyle(
                          fontSize: 10,
                          color: Color(0xFF9BB0A5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: showContent(),
              ),
            ],
          );
        },
      ),
    );
  }
}

class BlankContentPage extends StatelessWidget {
  final String title;

  const BlankContentPage({
    super.key,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8F6),

      appBar: AppBar(
        automaticallyImplyLeading: false,

        title: Text(
          title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      body: const SizedBox.expand(),
    );
  }
}
