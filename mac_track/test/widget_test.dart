import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/common_app_bar.dart';
import 'package:mac_track/ui/components/floating_bottom_nav.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/calendar_range_picker_dialog.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('FloatingBottomNav renders all 4 tabs and Add action',
      (WidgetTester tester) async {
    int selected = 0;
    bool added = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          bottomNavigationBar: FloatingBottomNav(
            currentIndex: selected,
            onTap: (i) => selected = i,
            onAdd: () => added = true,
          ),
        ),
      ),
    );

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Insights'), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('Banks'), findsOneWidget);

    await tester.tap(find.text('Reports'));
    expect(selected, 2);

    await tester.tap(find.byIcon(Icons.add_rounded));
    expect(added, isTrue);
  });

  testWidgets('SafeNetworkImage renders fallback silently for invalid URL',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SafeNetworkImage(
            url: '',
            fallback: Icon(Icons.account_balance_rounded),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.account_balance_rounded), findsOneWidget);
  });

  testWidgets('CalendarRangePickerDialog selects start and end by tapping dates',
      (WidgetTester tester) async {
    DateTimeRange? pickedRange;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                pickedRange = await showDialog<DateTimeRange>(
                  context: context,
                  builder: (_) => const CalendarRangePickerDialog(),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('5').first);
    await tester.pump();
    await tester.tap(find.text('15').first);
    await tester.pump();

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(pickedRange, isNotNull);
    expect(pickedRange!.start.day, 5);
    expect(pickedRange!.end.day, 15);
  });

  testWidgets('CommonAppBar puts filter in More menu, hides reminders in More, and formats badge',
      (WidgetTester tester) async {
    expect(CommonAppBar.formatBadgeCount(5), '5');
    expect(CommonAppBar.formatBadgeCount(120), '99+');
    expect(CommonAppBar.formatBadgeCount(1500), '1K');
    expect(CommonAppBar.formatBadgeCount(200000), '2L');

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeManager(),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            appBar: CommonAppBar(
              title: 'MacTrack',
              onAdvancedFilterDialog: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Filter icon must NOT be outside in topbar
    expect(find.byIcon(Icons.tune_rounded), findsNothing);
    // Bell icon IS outside in topbar
    expect(find.byIcon(Icons.notifications_none_rounded), findsOneWidget);

    // Open More menu
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Filter Transactions'), findsOneWidget);
    expect(find.textContaining('Reminders'), findsNothing);
  });
}
