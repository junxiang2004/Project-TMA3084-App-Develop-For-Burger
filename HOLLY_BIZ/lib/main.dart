
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_option.dart';
import 'shares/main_share.dart';
import 'screan/FR03/sales.dart';
import 'screan/FR07/event.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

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
        scaffoldBackgroundColor: const Color(0xFFF7F8F6),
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

class _WebDashboardPageState extends State<WebDashboardPage> {
  int selectedIndex = 0;

  @override
  void initState() {
    super.initState();

    homeNavigationCallback = () {
      if (!mounted) return;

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
        horizontal: 6,
        vertical: 4,
      ),
      child: Tooltip(
        message: title,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            setState(() {
              selectedIndex = index;
            });
          },
          child: Container(
            width: 52,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFF376B58)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 22,
              color: selected
                  ? Colors.white
                  : const Color(0xFFD0DDD6),
            ),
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
        return const SalesPage();

      case 2:
        return const EventPage();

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
          double contentWidth = constraints.maxWidth - 64;

          if (contentWidth > 430) {
            contentWidth = 430;
          }

          if (contentWidth < 0) {
            contentWidth = 0;
          }

          double totalWidth = contentWidth + 64;

          return Center(
            child: SizedBox(
              width: totalWidth,
              height: constraints.maxHeight,
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: double.infinity,
                    color: const Color(0xFF203D34),
                    child: Column(
                      children: [
                        Container(
                          height: 80,
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.storefront,
                            color: Colors.white,
                            size: 25,
                          ),
                        ),

                        const Divider(
                          color: Color(0xFF526C61),
                          height: 1,
                        ),

                        const SizedBox(height: 15),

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

                        const SizedBox(height: 10),
                      ],
                    ),
                  ),

                  MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      size: Size(
                        contentWidth,
                        constraints.maxHeight,
                      ),
                    ),
                    child: SizedBox(
                      width: contentWidth,
                      height: constraints.maxHeight,
                      child: Navigator(
                        key: ValueKey(selectedIndex),
                        onGenerateRoute: (settings) {
                          return MaterialPageRoute(
                            builder: (context) => showContent(),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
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
