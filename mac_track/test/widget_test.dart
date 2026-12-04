import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/credit_card_item.dart';
import 'package:mac_track/models/emi_plan.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/services/account_backup_service.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/common_app_bar.dart';
import 'package:mac_track/ui/components/floating_bottom_nav.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/calendar_range_picker_dialog.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:mac_track/ui/widgets/credit_card_wallet_view.dart';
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

    bool cleared = false;
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeManager(),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            appBar: CommonAppBar(
              title: 'MacTrack',
              onAdvancedFilterDialog: () {},
              hasActiveFilters: true,
              onClearAllFilters: () => cleared = true,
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
    expect(find.text('Clear All Filters'), findsOneWidget);
    expect(find.text('Backup & Restore'), findsOneWidget);
    expect(find.textContaining('Reminders'), findsNothing);

    await tester.tap(find.text('Clear All Filters'));
    await tester.pumpAndSettle();
    expect(cleared, isTrue);
  });

  testWidgets(
      'CalendarRangePickerDialog allows jumping directly by Year and Month',
      (WidgetTester tester) async {
    DateTimeRange? pickedRange;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                pickedRange = await showDialog<DateTimeRange>(
                  context: context,
                  builder: (_) => CalendarRangePickerDialog(
                    initialRange: DateTimeRange(
                      start: DateTime(2026, 12, 1),
                      end: DateTime(2026, 12, 5),
                    ),
                    firstDate: DateTime(2018),
                    lastDate: DateTime(2030, 12, 31),
                  ),
                );
              },
              child: const Text('Open Range'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Range'));
    await tester.pumpAndSettle();

    // Tap plain header text 'December 2026' -> opens Month popup with Year '2026' on top
    await tester.tap(find.text('December 2026'));
    await tester.pumpAndSettle();
    expect(find.text('Select Month'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);

    // Tap Year on top -> opens Year popup above Month popup
    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();
    expect(find.text('Select Year'), findsOneWidget);
    expect(find.text('2024'), findsOneWidget);

    // Select 2024 -> closes Year popup back to Month popup showing 2024 on top
    await tester.tap(find.text('2024'));
    await tester.pumpAndSettle();
    expect(find.text('Select Year'), findsNothing);
    expect(find.text('Select Month'), findsOneWidget);
    expect(find.text('2024'), findsOneWidget);

    // Select Feb -> closes Month popup back to calendar on February 2024
    await tester.tap(find.text('Feb'));
    await tester.pumpAndSettle();
    expect(find.text('February 2024'), findsOneWidget);

    await tester.tap(find.text('10').first);
    await tester.pump();
    await tester.tap(find.text('20').first);
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(pickedRange, isNotNull);
    expect(pickedRange!.start.year, 2024);
    expect(pickedRange!.start.month, 2);
    expect(pickedRange!.start.day, 10);
    expect(pickedRange!.end.day, 20);
  });

  testWidgets('CalendarDatePickerDialog picks single date via Month and Year popups',
      (WidgetTester tester) async {
    DateTime? picked;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                picked = await showDialog<DateTime>(
                  context: context,
                  builder: (_) => CalendarDatePickerDialog(
                    title: 'Transaction Date',
                    initialDate: DateTime(2026, 12, 3),
                    firstDate: DateTime(2018),
                    lastDate: DateTime(2030, 12, 31),
                  ),
                );
              },
              child: const Text('Open Single'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Single'));
    await tester.pumpAndSettle();

    // Tap top Year -> opens Year popup -> pick 2025 -> returns to Month popup with 2025
    await tester.tap(find.text('2026').first);
    await tester.pumpAndSettle();
    expect(find.text('Select Year'), findsOneWidget);
    await tester.tap(find.text('2025'));
    await tester.pumpAndSettle();

    expect(find.text('Select Month'), findsOneWidget);
    expect(find.text('2025'), findsOneWidget);
    await tester.tap(find.text('Jan'));
    await tester.pumpAndSettle();
    expect(find.text('January 2025'), findsOneWidget);

    await tester.tap(find.text('12').first);
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(picked, DateTime(2025, 1, 12));
  });

  test('CreditCardLedger keeps bank balance untouched until settlement and handles early pay skip', () {
    final now = DateTime(2026, 12, 4);
    final card = CreditCardItem(
      id: 'cc_1',
      cardName: 'Swiggy HDFC',
      bankId: AppConstants.otherCategory,
      issuerName: 'Swiggy',
      defaultSettlementBankId: 'hdfc',
      monthlyLimit: 100000,
      billGenDay: 15,
      dueDay: 4,
      autoPayEnabled: true,
      autoPayMode: CreditCardItem.payModeFull,
      minPayPercent: 5,
      settledMonths: const {},
      createdAt: now,
      updatedAt: now,
    );

    final deposit = ExpenseItem(
      id: 'dep_1',
      amount: 50000,
      bankId: 'hdfc',
      title: 'Salary',
      categoryId: 'salary',
      categoryName: 'Salary',
      transactionType: AppConstants.transactionTypeDeposit,
      timestamp: now,
      raw: const {},
    );
    final creditExpense = ExpenseItem(
      id: 'cc_exp_1',
      amount: 2500,
      bankId: 'hdfc',
      title: 'Trip Dinner',
      categoryId: 'trip',
      categoryName: AppConstants.tripCategory,
      transactionType: AppConstants.transactionTypeCreditExpense,
      timestamp: now,
      creditCardId: 'cc_1',
      creditCardName: 'Swiggy HDFC',
      raw: const {},
    );

    // Before settlement: bank balance remains 50000, card outstanding is 2500
    final bankBalanceBefore =
        deposit.bankBalanceDelta + creditExpense.bankBalanceDelta;
    expect(bankBalanceBefore, 50000);

    final ledgerBefore = CreditCardLedger.computeForCard(
      card: card,
      expenses: [deposit, creditExpense],
    );
    expect(ledgerBefore.outstanding, 2500);
    expect(ledgerBefore.unpaidByBank['hdfc'], 2500);
    expect(card.isAutoPayDueAt(DateTime(2026, 12, 4)), isTrue);

    // After early pay / min pay of 500
    final earlySettledCard = card.copyWith(
      settledMonths: const {
        '2026-12': {'amount': 500.0, 'mode': 'min', 'early': true},
      },
    );
    expect(earlySettledCard.isAutoPayDueAt(DateTime(2026, 12, 4)), isFalse);

    final billPay = ExpenseItem(
      id: 'pay_1',
      amount: 500,
      bankId: 'hdfc',
      title: 'Swiggy HDFC (Min Pay)',
      categoryId: 'utilities',
      categoryName: 'Utilities',
      transactionType: AppConstants.transactionTypeWithdraw,
      timestamp: now,
      source: 'credit_card_bill_pay',
      creditCardId: 'cc_1',
      creditCardName: 'Swiggy HDFC',
      raw: const {},
    );

    final bankBalanceAfter = deposit.bankBalanceDelta +
        creditExpense.bankBalanceDelta +
        billPay.bankBalanceDelta;
    expect(bankBalanceAfter, 49500);

    final ledgerAfter = CreditCardLedger.computeForCard(
      card: earlySettledCard,
      expenses: [deposit, creditExpense, billPay],
    );
    expect(ledgerAfter.outstanding, 2000);
    expect(kDefaultCategories.contains(AppConstants.tripCategory), isTrue);
  });

  test('EmiPlan supports normal bank EMIs and Credit Card EMIs', () {
    final now = DateTime(2026, 12, 4);
    final cardEmi = EmiPlan(
      id: 'emi_1',
      title: 'Goa Trip EMI',
      totalAmount: 30000,
      monthlyAmount: 5000,
      tenureMonths: 6,
      paidInstallments: 0,
      dayOfMonth: 4,
      startDate: now,
      categoryId: 'trip',
      categoryName: 'Trip',
      bankId: 'hdfc',
      creditCardId: 'cc_1',
      creditCardName: 'Swiggy HDFC',
      createdAt: now,
      updatedAt: now,
    );

    expect(cardEmi.isCreditCardEmi, isTrue);
    expect(cardEmi.isDueAt(now), isTrue);
    expect(cardEmi.remainingAmount, 30000);
    final afterOne = cardEmi.copyWith(
      paidInstallments: 1,
      lastPostedMonth: EmiPlan.monthKey(now),
    );
    expect(afterOne.isDueAt(now), isFalse);
    expect(afterOne.remainingInstallments, 5);
  });

  testWidgets('CommonDialog renders secondaryActionText in balanced footer',
      (WidgetTester tester) async {
    bool cleared = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: CommonDialog(
          title: 'Filter Transactions',
          cancelText: 'Cancel',
          primaryActionText: 'Apply',
          onPrimaryAction: () {},
          secondaryActionText: 'Clear All',
          onSecondaryAction: () => cleared = true,
          body: const Text('Body'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Clear All'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Apply'), findsOneWidget);

    await tester.tap(find.text('Clear All'));
    expect(cleared, isTrue);
  });

  testWidgets('CreditCardWalletView stacks cards, flips without Pay on back, and shows bottom panel',
      (WidgetTester tester) async {
    final now = DateTime(2026, 12, 5);
    final cards = [
      CreditCardItem(
        id: 'c1',
        cardName: 'Axis Ace',
        bankId: 'axis',
        issuerName: 'Axis Bank',
        defaultSettlementBankId: 'hdfc',
        monthlyLimit: 100000,
        billGenDay: 15,
        dueDay: 5,
        autoPayEnabled: true,
        autoPayMode: CreditCardItem.payModeFull,
        createdAt: now,
        updatedAt: now,
      ),
      CreditCardItem(
        id: 'c2',
        cardName: 'Swiggy Card',
        bankId: AppConstants.otherCategory,
        issuerName: 'Swiggy',
        defaultSettlementBankId: 'hdfc',
        monthlyLimit: 50000,
        billGenDay: 20,
        dueDay: 8,
        autoPayEnabled: false,
        autoPayMode: CreditCardItem.payModeFull,
        createdAt: now,
        updatedAt: now,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: CreditCardWalletView(
              cards: cards,
              expenses: const [],
              emiPlans: const [],
              totalOutstanding: 0,
              inr: NumberFormat.currency(
                locale: AppConstants.englishIndiaLocale,
                symbol: AppConstants.rupeesSymbol,
                decimalDigits: 0,
              ),
              ledgerResolver: (c) => CreditCardLedger.computeForCard(
                card: c,
                expenses: const [],
              ),
              bankNameResolver: (id) => id.toUpperCase(),
              onPayCard: (_) {},
              onEditCard: (_) {},
              onDeleteCard: (_) {},
              onAddCard: () {},
              onOpenEmisTab: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final firstCard = find.byKey(const ValueKey('wallet_card_c1'));
    expect(find.text('Swipe card • 1/2'), findsOneWidget);
    expect(find.text('INFO LIMIT'), findsOneWidget);
    expect(find.text('RECENT'), findsOneWidget);
    expect(
      find.descendant(of: firstCard, matching: find.text('Pay now')),
      findsOneWidget,
    );

    // Flip active front card -> back shows Edit & Delete, NO Pay now on back
    await tester.tap(
      find.descendant(of: firstCard, matching: find.text('Tap card to flip')),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: firstCard, matching: find.text('Edit')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: firstCard, matching: find.text('Delete')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: firstCard, matching: find.text('Pay now')),
      findsNothing,
    );

    // Swiping down moves card into wallet and switches to card 2/2
    await tester.drag(firstCard, const Offset(0, 130));
    await tester.pumpAndSettle();
    expect(find.text('Swipe card • 2/2'), findsOneWidget);

    // Swiping up smoothly brings card 1/2 back from wallet
    await tester.drag(find.byKey(const ValueKey('wallet_card_c2')), const Offset(0, -130));
    await tester.pumpAndSettle();
    expect(find.text('Swipe card • 1/2'), findsOneWidget);
  });

  test('AccountBackupService performs lossless round-trip of all collections and Timestamps', () {
    final now = DateTime(2026, 12, 5, 10, 30);
    final rawCollections = <String, Map<String, Map<String, dynamic>>>{
      FirebaseConstants.userBankCollection: {
        'bank_1': {
          'bankId': 'hdfc',
          'bankName': 'HDFC Bank',
          'isPrimary': true,
          'timestamp': Timestamp.fromDate(now),
        },
      },
      FirebaseConstants.creditCardsCollection: {
        'cc_1': {
          'cardName': 'Axis Ace',
          'bankId': 'axis',
          'issuerName': 'Axis Bank',
          'monthlyLimit': 150000.0,
          'billGenDay': 15,
          'dueDay': 5,
          'autoPayEnabled': true,
          'autoPayMode': 'full',
          'settledMonths': {
            '2026-12': {
              'amount': 4500.0,
              'early': true,
              'paidAt': Timestamp.fromDate(now),
            },
          },
          'createdAt': Timestamp.fromDate(now),
          'updatedAt': Timestamp.fromDate(now),
        },
      },
      FirebaseConstants.emiPlansCollection: {
        'emi_1': {
          'title': 'Trip EMI',
          'totalAmount': 30000.0,
          'monthlyAmount': 5000.0,
          'tenureMonths': 6,
          'paidInstallments': 1,
          'creditCardId': 'cc_1',
          'startDate': Timestamp.fromDate(now),
          'isActive': true,
        },
      },
      FirebaseConstants.expenseCollection: {
        'exp_1': {
          'amount': 2400.5,
          'bankId': 'hdfc',
          'expense': 'Goa Trip Hotel',
          'expenseCategory': 'trip',
          'transactionType': AppConstants.transactionTypeCreditExpense,
          'creditCardId': 'cc_1',
          'creditCardName': 'Axis Ace',
          'timestamp': Timestamp.fromDate(now),
        },
      },
      FirebaseConstants.salariesCollection: {
        'sal_1': {
          'title': 'Salary',
          'amount': 95000.0,
          'bankId': 'hdfc',
          'dayOfMonth': 1,
          'isActive': true,
          'createdAt': Timestamp.fromDate(now),
        },
      },
      FirebaseConstants.remindersCollection: {
        'rem_1': {
          'reminderName': 'Rent',
          'repetition': 'Monthly',
          'scheduledTime': Timestamp.fromDate(now),
          'isActive': true,
        },
      },
      FirebaseConstants.counterpartyCollection: {
        'cp_1': {'name': 'Rahul', 'phone': '9999999999'},
      },
    };

    final encoded = AccountBackupService.encodeBackupJson(
      sourceEmail: 'old@gmail.com',
      collections: rawCollections,
      preferences: {'selectedBankId': 'hdfc', 'themeMode': 'dark'},
      exportedAt: now,
    );

    final decoded = AccountBackupService.decodeBackupJson(encoded);
    expect(decoded.sourceEmail, 'old@gmail.com');
    expect(decoded.totalDocumentCount, 7);
    expect(decoded.preferences['selectedBankId'], 'hdfc');
    expect(decoded.preferences['themeMode'], 'dark');

    final restoredCard =
        decoded.collections[FirebaseConstants.creditCardsCollection]!['cc_1']!;
    expect(restoredCard['cardName'], 'Axis Ace');
    expect(restoredCard['createdAt'], isA<Timestamp>());
    expect(
      (restoredCard['createdAt'] as Timestamp).toDate(),
      now,
    );
    expect(
      ((restoredCard['settledMonths'] as Map)['2026-12'] as Map)['paidAt'],
      isA<Timestamp>(),
    );

    final restoredExp =
        decoded.collections[FirebaseConstants.expenseCollection]!['exp_1']!;
    expect(restoredExp['amount'], 2400.5);
    expect(restoredExp['creditCardId'], 'cc_1');

    expect(
      () => AccountBackupService.decodeBackupJson('{"format":"other"}'),
      throwsFormatException,
    );
  });
}
