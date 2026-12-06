import 'package:flutter/material.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/services/flutter_local_notification_plugin.dart';
import 'package:mac_track/services/home_widget_service.dart';
import 'package:mac_track/ui/accounts_page.dart';
import 'package:mac_track/ui/components/animated_entrance.dart';
import 'package:mac_track/ui/components/floating_bottom_nav.dart';
import 'package:mac_track/ui/components/full_screen_modal.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/homepage.dart';
import 'package:mac_track/ui/insight.dart';
import 'package:mac_track/ui/reports_page.dart';
import 'package:provider/provider.dart';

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
  void initState() {
    super.initState();
    HomeWidgetService.setActionHandler(_handleWidgetAction);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ensureNotificationPermissions();
      final initial = await HomeWidgetService.getInitialWidgetAction();
      if (initial != null && initial.isNotEmpty && mounted) {
        _handleWidgetAction(initial);
      }
    });
  }

  void _handleWidgetAction(String action) {
    if (!mounted) return;
    switch (action) {
      case 'add_expense':
        if (context.read<AppDataProvider>().userBanks.isEmpty) {
          showToast('Please add a bank account first', isSuccess: false);
          return;
        }
        openFullScreenModal(context, null, null);
        break;
      case 'open_insights':
        setState(() => _index = 1);
        break;
      case 'open_reports':
        setState(() => _index = 2);
        break;
      case 'open_home':
        setState(() => _index = 0);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasBanks = context.watch<AppDataProvider>().userBanks.isNotEmpty;
    return Scaffold(
      extendBody: true,
      body: AnimatedTabStack(
        currentIndex: _index,
        children: _pages,
      ),
      bottomNavigationBar: FloatingBottomNav(
        currentIndex: _index,
        addEnabled: hasBanks,
        onAdd: hasBanks
            ? () async {
                await openFullScreenModal(context, null, null);
              }
            : null,
        onTap: (i) {
          if (_index == i) return;
          setState(() => _index = i);
        },
      ),
    );
  }
}
