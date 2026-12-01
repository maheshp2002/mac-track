import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/floating_bottom_nav.dart';
import 'package:mac_track/ui/theme.dart';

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
}
