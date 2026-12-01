import 'package:flutter/material.dart';
import 'package:mac_track/ui/accounts_page.dart';
import 'package:mac_track/ui/components/floating_bottom_nav.dart';
import 'package:mac_track/ui/components/full_screen_modal.dart';
import 'package:mac_track/ui/homepage.dart';
import 'package:mac_track/ui/insight.dart';
import 'package:mac_track/ui/reports_page.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _index = 0;

  final List<Widget> _pages = const [
    HomePage(),
    Insight(),
    ReportsPage(),
    AccountsPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: _index,
        children: _pages,
      ),
      bottomNavigationBar: FloatingBottomNav(
        currentIndex: _index,
        onAdd: () async {
          await openFullScreenModal(context, null, null);
        },
        onTap: (i) {
          if (_index == i) return;
          setState(() => _index = i);
        },
      ),
    );
  }
}
