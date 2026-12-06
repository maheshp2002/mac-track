import 'package:bot_toast/bot_toast.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:feather_icons/feather_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/credit_card_item.dart';
import 'package:mac_track/models/emi_plan.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/models/reminder_item.dart';
import 'package:mac_track/services/account_backup_service.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/accounts_page.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/common_app_bar.dart';
import 'package:mac_track/ui/components/floating_bottom_nav.dart';
import 'package:mac_track/ui/components/full_screen_modal.dart';
import 'package:mac_track/ui/components/set_reminder.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/delete_account_page.dart';
import 'package:mac_track/ui/dialogues/edit_emi_dialog.dart';
import 'package:mac_track/ui/homepage.dart';
import 'package:mac_track/ui/dialogues/expense_details_dialog.dart';
import 'package:mac_track/ui/dialogues/manage_salary_dialog.dart';
import 'package:mac_track/models/salary_schedule.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/calendar_range_picker_dialog.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:mac_track/ui/widgets/credit_card_wallet_view.dart';
import 'package:mac_track/ui/widgets/modern_time_picker_dialog.dart';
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

    await tester.tap(find.byIcon(FeatherIcons.plus));
    expect(added, isTrue);
  });

  testWidgets('SafeNetworkImage renders fallback silently for invalid URL',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SafeNetworkImage(
            url: '',
            fallback: Icon(FeatherIcons.briefcase),
          ),
        ),
      ),
    );

    expect(find.byIcon(FeatherIcons.briefcase), findsOneWidget);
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
    expect(find.byIcon(FeatherIcons.filter), findsNothing);
    // Bell icon IS outside in topbar
    expect(find.byIcon(FeatherIcons.bell), findsOneWidget);

    // Open More menu
    await tester.tap(find.byIcon(FeatherIcons.moreVertical));
    await tester.pumpAndSettle();

    expect(find.text('Filter Transactions'), findsOneWidget);
    expect(find.text('Clear All Filters'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Backup & Restore'), findsNothing);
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
    expect(ledgerAfter.paidCharges, isEmpty);
    expect(ledgerAfter.unpaidCharges.map((e) => e.id).toList(), ['cc_exp_1']);
    expect(ledgerAfter.remainingUnpaidByExpenseId['cc_exp_1'], 2000);
    expect(kDefaultCategories.contains(AppConstants.tripCategory), isTrue);
  });

  test('CreditCardLedger splits paid and unpaid charges FIFO for Recent vs Payments tabs', () {
    final created = DateTime(2026, 12, 1);
    final card = CreditCardItem(
      id: 'cc_fifo',
      cardName: 'Axis Ace',
      bankId: 'axis',
      issuerName: 'Axis Bank',
      defaultSettlementBankId: 'axis',
      monthlyLimit: 50000,
      billGenDay: 1,
      dueDay: 20,
      autoPayEnabled: false,
      autoPayMode: CreditCardItem.payModeFull,
      minPayPercent: 5,
      settledMonths: const {},
      createdAt: created,
      updatedAt: created,
    );

    final olderCharge = ExpenseItem(
      id: 'c_old',
      amount: 500,
      bankId: 'axis',
      title: 'Coffee',
      categoryId: 'food',
      categoryName: 'Food',
      transactionType: AppConstants.transactionTypeCreditExpense,
      timestamp: DateTime(2026, 12, 2, 10),
      creditCardId: 'cc_fifo',
      creditCardName: 'Axis Ace',
      raw: const {},
    );

    final newerCharge = ExpenseItem(
      id: 'c_new',
      amount: 2000,
      bankId: 'axis',
      title: 'Groceries',
      categoryId: 'shopping',
      categoryName: 'Shopping',
      transactionType: AppConstants.transactionTypeCreditExpense,
      timestamp: DateTime(2026, 12, 3, 12),
      creditCardId: 'cc_fifo',
      creditCardName: 'Axis Ace',
      raw: const {},
    );

    final partialPay = ExpenseItem(
      id: 'pay_partial',
      amount: 1000,
      bankId: 'axis',
      title: 'Axis Ace (Early Pay)',
      categoryId: 'utilities',
      categoryName: 'Utilities',
      transactionType: AppConstants.transactionTypeWithdraw,
      timestamp: DateTime(2026, 12, 4, 9),
      source: 'credit_card_bill_pay',
      creditCardId: 'cc_fifo',
      creditCardName: 'Axis Ace',
      raw: const {},
    );

    final partialLedger = CreditCardLedger.computeForCard(
      card: card,
      expenses: [newerCharge, olderCharge, partialPay],
    );
    expect(partialLedger.outstanding, 1500);
    expect(partialLedger.paidCharges.map((e) => e.id).toList(), ['c_old']);
    expect(partialLedger.unpaidCharges.map((e) => e.id).toList(), ['c_new']);
    expect(partialLedger.remainingUnpaidByExpenseId['c_new'], 1500);

    final fullPay = ExpenseItem(
      id: 'pay_rest',
      amount: 1500,
      bankId: 'axis',
      title: 'Axis Ace (Bill Pay)',
      categoryId: 'utilities',
      categoryName: 'Utilities',
      transactionType: AppConstants.transactionTypeWithdraw,
      timestamp: DateTime(2026, 12, 5, 9),
      source: 'credit_card_bill_pay',
      creditCardId: 'cc_fifo',
      creditCardName: 'Axis Ace',
      raw: const {},
    );

    final fullLedger = CreditCardLedger.computeForCard(
      card: card,
      expenses: [newerCharge, olderCharge, partialPay, fullPay],
    );
    expect(fullLedger.outstanding, 0);
    expect(fullLedger.unpaidCharges, isEmpty);
    expect(
      fullLedger.paidCharges.map((e) => e.id).toList(),
      ['c_new', 'c_old'],
    );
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

    CreditCardItem? editedCard;
    CreditCardItem? deletedCard;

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
              onEditCard: (c) => editedCard = c,
              onDeleteCard: (c) => deletedCard = c,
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
    expect(find.text('edit card'), findsOneWidget);
    expect(find.text('delete card'), findsOneWidget);
    expect(find.text('card setup'), findsNothing);
    expect(find.text('add card'), findsNothing);
    expect(
      find.descendant(of: firstCard, matching: find.text('Pay now')),
      findsOneWidget,
    );

    // Flip active front card -> back has NO Edit, Delete, or Pay now buttons
    await tester.tap(
      find.descendant(of: firstCard, matching: find.text('Tap card to flip')),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: firstCard, matching: find.text('Edit')),
      findsNothing,
    );
    expect(
      find.descendant(of: firstCard, matching: find.text('Delete')),
      findsNothing,
    );
    expect(
      find.descendant(of: firstCard, matching: find.text('Pay now')),
      findsNothing,
    );

    // Bottom quick actions edit & delete target active card
    await tester.tap(find.text('edit card'));
    await tester.pumpAndSettle();
    expect(editedCard?.id, 'c1');

    await tester.tap(find.text('delete card'));
    await tester.pumpAndSettle();
    expect(deletedCard?.id, 'c1');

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

  testWidgets('FullScreenModal keeps title empty with category placeholder in create mode and pre-fills note in edit mode',
      (WidgetTester tester) async {
    final appData = _FakeAppDataProvider(
      expenses: const [],
      userBanks: const [
        UserBankItem(
          documentId: 'b1',
          bankId: 'hdfc',
          name: 'HDFC Bank',
          image: '',
          isPrimary: true,
        ),
      ],
    );

    // Create mode
    await tester.pumpWidget(
      ChangeNotifierProvider<AppDataProvider>.value(
        value: appData,
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const FullScreenModal(expense: null, expenseId: null),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fieldsCreate = tester
        .widgetList<TextFormField>(find.byType(TextFormField))
        .toList();
    // 0: Amount, 1: Title / Particulars, 2: Note (Optional)
    expect(fieldsCreate[1].controller?.text ?? '', isEmpty);
    final textFieldsCreate = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    expect(textFieldsCreate[1].decoration?.hintText, 'Food');
    expect(textFieldsCreate[2].maxLength, 500);

    // Select another category in create mode -> title still stays empty, placeholder changes
    await tester.tap(find.text('Food').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Travel').last);
    await tester.pumpAndSettle();

    final fieldsAfterPick = tester
        .widgetList<TextFormField>(find.byType(TextFormField))
        .toList();
    final textFieldsAfterPick = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    expect(fieldsAfterPick[1].controller?.text ?? '', isEmpty);
    expect(textFieldsAfterPick[1].decoration?.hintText, 'Travel');

    // Edit mode keeps existing behavior + pre-fills note
    await tester.pumpWidget(
      ChangeNotifierProvider<AppDataProvider>.value(
        value: appData,
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: FullScreenModal(
            key: const ValueKey('edit_modal'),
            expenseId: 'e_edit',
            expense: {
              FirebaseConstants.amountField: 350,
              FirebaseConstants.bankIdField: 'hdfc',
              FirebaseConstants.expenseField: 'Team Lunch',
              FirebaseConstants.expenseCategoryField: 'food',
              FirebaseConstants.transactionTypeField:
                  AppConstants.transactionTypeWithdraw,
              FirebaseConstants.timestampField: DateTime(2026, 12, 5),
              FirebaseConstants.noteField: 'Split with 3 teammates',
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fieldsEdit = tester
        .widgetList<TextFormField>(find.byType(TextFormField))
        .toList();
    expect(fieldsEdit[1].controller?.text, 'Team Lunch');
    expect(fieldsEdit[2].controller?.text, 'Split with 3 teammates');
  });

  testWidgets('ExpenseDetailsDialog shows notes on back with Show more/less and keeps popup height fixed',
      (WidgetTester tester) async {
    final longNote = List.generate(
      14,
      (i) => 'Line detail note item #${i + 1} for monthly reimbursement audit.',
    ).join(' ');

    final exp = ExpenseItem.fromMap('exp_note', {
      FirebaseConstants.amountField: 1850,
      FirebaseConstants.bankIdField: 'hdfc',
      FirebaseConstants.expenseField: 'Team Offsite Dinner',
      FirebaseConstants.expenseCategoryField: 'Food',
      FirebaseConstants.transactionTypeField:
          AppConstants.transactionTypeWithdraw,
      FirebaseConstants.timestampField: DateTime(2026, 12, 5),
      FirebaseConstants.updatedAtField: DateTime(2026, 12, 5),
      FirebaseConstants.noteField: longNote,
    });
    expect(exp.note, longNote);

    final appData = _FakeAppDataProvider(expenses: [exp]);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppDataProvider>.value(
        value: appData,
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const ExpenseDetailsDialog(
            email: 'user@example.com',
            selectedExpenseId: 'exp_note',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Flip to back card
    await tester.tap(find.text('Tap card for details'));
    await tester.pumpAndSettle();

    expect(find.text('Note'), findsOneWidget);
    expect(find.text('Show more'), findsOneWidget);
    expect(find.text('Show less'), findsNothing);

    final dialogSizeBefore = tester.getSize(find.byType(AlertDialog));

    // Tap Show more -> stays on back card, shows Show less, popup height stays fixed
    await tester.tap(find.text('Show more'));
    await tester.pumpAndSettle();

    expect(find.text('Show less'), findsOneWidget);
    expect(find.text('Show more'), findsNothing);
    expect(tester.getSize(find.byType(AlertDialog)).height, dialogSizeBefore.height);

    // Scroll inside the fixed-height popup to reach Show less and tap it
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -220),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Show less'));
    await tester.pumpAndSettle();

    expect(find.text('Show more'), findsOneWidget);
    expect(find.text('Show less'), findsNothing);
    expect(tester.getSize(find.byType(AlertDialog)).height, dialogSizeBefore.height);
  });

  testWidgets('ModernTimePickerDialog applies preset and AM/PM toggle cleanly',
      (WidgetTester tester) async {
    TimeOfDay? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                picked = await showDialog<TimeOfDay>(
                  context: context,
                  builder: (_) => const ModernTimePickerDialog(
                    initialTime: TimeOfDay(hour: 9, minute: 0),
                  ),
                );
              },
              child: const Text('Pick Time'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Pick Time'));
    await tester.pumpAndSettle();
    expect(find.text('09 : 00'), findsOneWidget);

    await tester.tap(find.text('6:00 PM'));
    await tester.pumpAndSettle();
    expect(find.text('06 : 00'), findsOneWidget);

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(picked, const TimeOfDay(hour: 18, minute: 0));
  });

  testWidgets('SetReminderDialog shows single item reminder in Edit mode without All Reminders link',
      (WidgetTester tester) async {
    final now = DateTime.now();
    final existing = ReminderItem(
      id: 'exp_rent',
      expenseId: 'exp_rent',
      title: 'House Rent',
      frequency: AppConstants.reminderMonthly,
      hour: 10,
      minute: 30,
      startDate: now.add(const Duration(days: 1)),
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
    final appData = _FakeAppDataProvider(
      expenses: const [],
      reminders: [existing],
    );

    // Passing only documentId (no explicit existingReminder) auto-resolves item's 1 reminder
    await tester.pumpWidget(
      ChangeNotifierProvider<AppDataProvider>.value(
        value: appData,
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SetReminderDialog(
            documentId: 'exp_rent',
            reminderName: 'House Rent',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Edit Reminder'), findsOneWidget);
    expect(find.text('1 reminder linked to this item'), findsOneWidget);
    expect(find.text('Remove'), findsOneWidget);
    expect(find.textContaining('All Reminders'), findsNothing);

    // Tapping time button opens custom ModernTimePickerDialog (not generic picker)
    await tester.tap(find.byIcon(FeatherIcons.clock));
    await tester.pumpAndSettle();
    expect(find.text('Select Time'), findsOneWidget);
    expect(find.text('9:00 AM'), findsOneWidget);
  });

  testWidgets('FullScreenModal places Note below bank chips and supports Self Transfer source/target banks',
      (WidgetTester tester) async {
    final appData = _FakeAppDataProvider(
      expenses: const [],
      userBanks: const [
        UserBankItem(
          documentId: 'b1',
          bankId: 'hdfc',
          name: 'HDFC Bank',
          image: '',
          isPrimary: true,
        ),
        UserBankItem(
          documentId: 'b2',
          bankId: 'sbi',
          name: 'SBI',
          image: '',
          isPrimary: false,
        ),
      ],
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppDataProvider>.value(
        value: appData,
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const FullScreenModal(expense: null, expenseId: null),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Note field is positioned below the Bank Account chips
    final bankLabelDy = tester.getTopLeft(find.text('Bank Account')).dy;
    final noteFieldDy = tester.getTopLeft(find.text('Note (Optional)')).dy;
    expect(noteFieldDy, greaterThan(bankLabelDy));

    // Selecting Self Transfer category renames Bank Account -> Source Bank Account
    // and shows Target Bank Account
    await tester.tap(find.text('Food').first);
    await tester.pumpAndSettle();
    final selfTransferFinder = find.text(AppConstants.selfTransferCategory);
    await tester.scrollUntilVisible(
      selfTransferFinder,
      120,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(selfTransferFinder.last);
    await tester.pumpAndSettle();

    expect(find.text('Source Bank Account'), findsOneWidget);
    expect(find.text('Target Bank Account'), findsOneWidget);
  });

  testWidgets('ManageSalaryDialog filters schedules by selectedBankId',
      (WidgetTester tester) async {
    final now = DateTime(2026, 12, 5);
    final appData = _FakeAppDataProvider(
      expenses: const [],
      userBanks: const [
        UserBankItem(
          documentId: 'b1',
          bankId: 'hdfc',
          name: 'HDFC Bank',
          image: '',
          isPrimary: true,
        ),
        UserBankItem(
          documentId: 'b2',
          bankId: 'sbi',
          name: 'SBI',
          image: '',
          isPrimary: false,
        ),
      ],
      salaries: [
        SalarySchedule(
          id: 'sal_hdfc',
          title: 'Tech Corp Salary',
          amount: 80000,
          bankId: 'hdfc',
          dayOfMonth: 1,
          hour: 9,
          minute: 0,
          isActive: true,
          createdAt: now,
          updatedAt: now,
        ),
        SalarySchedule(
          id: 'sal_sbi',
          title: 'Consulting Retainer',
          amount: 30000,
          bankId: 'sbi',
          dayOfMonth: 5,
          hour: 10,
          minute: 0,
          isActive: false,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppDataProvider>.value(
        value: appData,
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const ManageSalaryDialog(
            email: 'u@example.com',
            isTransactionMode: true,
            selectedBankId: 'sbi',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Consulting Retainer'), findsOneWidget);
    expect(find.text('Tech Corp Salary'), findsNothing);
  });

  testWidgets('DeleteAccountPage requires typing delete before enabling deletion button',
      (WidgetTester tester) async {
    final appData = _FakeAppDataProvider(expenses: const []);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeManager>(create: (_) => ThemeManager()),
          ChangeNotifierProvider<AppDataProvider>.value(value: appData),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const DeleteAccountPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final buttonFinder = find.widgetWithText(
      ElevatedButton,
      'Delete Account',
    );
    expect(tester.widget<ElevatedButton>(buttonFinder).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'delete');
    await tester.pump();
    expect(tester.widget<ElevatedButton>(buttonFinder).onPressed, isNotNull);
  });

  testWidgets('AppTheme.getBackgroundDecoration follows ThemeMode.system brightness',
      (WidgetTester tester) async {
    BoxDecoration? lightDeco;
    BoxDecoration? darkDeco;

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(
      MaterialApp(
        themeMode: ThemeMode.system,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: Builder(
          builder: (ctx) {
            lightDeco = AppTheme.getBackgroundDecoration(ThemeMode.system, ctx);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(lightDeco?.color, AppColors.backgroundLight);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('system_dark'),
        themeMode: ThemeMode.system,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: Builder(
          builder: (ctx) {
            darkDeco = AppTheme.getBackgroundDecoration(ThemeMode.system, ctx);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(darkDeco?.color, AppColors.backgroundDark);
  });

  testWidgets('AccountsPage EMIs confirm Post/Pause/Resume and Edit EMI saves changes',
      (WidgetTester tester) async {
    final activeEmi = EmiPlan(
      id: 'emi_1',
      title: 'Phone EMI',
      totalAmount: 60000,
      monthlyAmount: 5000,
      tenureMonths: 12,
      paidInstallments: 2,
      dayOfMonth: 10,
      startDate: DateTime(2026, 10, 10),
      categoryId: 'bills',
      categoryName: 'Bills',
      bankId: 'hdfc',
      isActive: true,
      createdAt: DateTime(2026, 10, 1),
      updatedAt: DateTime(2026, 10, 1),
    );
    final pausedEmi = activeEmi.copyWith(
      id: 'emi_2',
      title: 'Laptop EMI',
      isActive: false,
    );
    final appData = _FakeAppDataProvider(
      expenses: const [],
      userBanks: const [
        UserBankItem(
          documentId: 'b1',
          bankId: 'hdfc',
          name: 'HDFC Bank',
          image: '',
          isPrimary: true,
        ),
      ],
      emiPlans: [activeEmi, pausedEmi],
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeManager>(create: (_) => ThemeManager()),
          ChangeNotifierProvider<AppDataProvider>.value(value: appData),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          builder: BotToastInit(),
          home: const AccountsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Switch to EMIs tab
    await tester.tap(find.text('EMIs'));
    await tester.pumpAndSettle();

    expect(find.text('Phone EMI'), findsOneWidget);

    // 1. Post Next EMI requires confirmation dialog
    await tester.tap(find.text('Post Next EMI').first);
    await tester.pumpAndSettle();
    expect(find.text('Post EMI Installment'), findsOneWidget);
    expect(appData.postedEmis, isEmpty);
    await tester.tap(find.text('Post EMI'));
    await tester.pumpAndSettle();
    expect(appData.postedEmis, ['emi_1']);

    // 2. Pause EMI requires confirmation dialog
    await tester.tap(find.byIcon(FeatherIcons.pauseCircle).first);
    await tester.pumpAndSettle();
    expect(find.text('Pause EMI Plan'), findsOneWidget);
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(appData.toggledEmis, [('emi_1', false)]);

    // 3. Resume EMI requires confirmation dialog
    await tester.tap(find.byIcon(FeatherIcons.playCircle).first);
    await tester.pumpAndSettle();
    expect(find.text('Resume EMI Plan'), findsOneWidget);
    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(appData.toggledEmis.last, ('emi_2', true));

    // 4. Edit EMI opens EditEmiDialog and saves updated plan
    await tester.tap(find.byIcon(FeatherIcons.edit2).first);
    await tester.pumpAndSettle();
    expect(find.byType(EditEmiDialog), findsOneWidget);
    expect(find.text('Edit EMI Plan'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'EMI Plan Title'),
      'iPhone 17 EMI',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(appData.updatedEmis, hasLength(1));
    expect(appData.updatedEmis.first.title, 'iPhone 17 EMI');
  });

  testWidgets('Bank-dependent actions are disabled when userBanks is empty',
      (WidgetTester tester) async {
    final appData = _FakeAppDataProvider(expenses: const []);
    bool fabTapped = false;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeManager>(create: (_) => ThemeManager()),
          ChangeNotifierProvider<AppDataProvider>.value(value: appData),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: const AccountsPage(),
            bottomNavigationBar: FloatingBottomNav(
              currentIndex: 3,
              addEnabled: false,
              onTap: (_) {},
              onAdd: () => fabTapped = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Disabled + FAB ignores taps
    await tester.tap(
      find.descendant(
        of: find.byType(FloatingBottomNav),
        matching: find.byIcon(FeatherIcons.plus),
      ),
    );
    await tester.pump();
    expect(fabTapped, isFalse);

    // Credit Cards tab -> Add Card is disabled
    await tester.tap(find.text('Credit Cards'));
    await tester.pumpAndSettle();
    final addCardBtn = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Add Card'),
    );
    expect(addCardBtn.onPressed, isNull);

    // EMIs tab -> New EMI is disabled
    await tester.tap(find.text('EMIs'));
    await tester.pumpAndSettle();
    final newEmiBtn = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'New EMI'),
    );
    expect(newEmiBtn.onPressed, isNull);
  });

  testWidgets('HomePage lifts Add Bank button above FAB and disables Manage Salary when no banks',
      (WidgetTester tester) async {
    final appData = _FakeAppDataProvider(expenses: const []);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeManager>(create: (_) => ThemeManager()),
          ChangeNotifierProvider<AppDataProvider>.value(value: appData),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            extendBody: true,
            body: const HomePage(),
            bottomNavigationBar: FloatingBottomNav(
              currentIndex: 0,
              addEnabled: false,
              onTap: (_) {},
              onAdd: null,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Manage Salary button is disabled
    final salaryBtn = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Add a bank first'),
        matching: find.byType(IconButton),
      ),
    );
    expect(salaryBtn.onPressed, isNull);

    // Add Bank Account button sits cleanly above the FloatingBottomNav top edge
    final addBankRect = tester.getRect(
      find.widgetWithText(ElevatedButton, 'Add Bank Account'),
    );
    final navRect = tester.getRect(find.byType(FloatingBottomNav));
    expect(addBankRect.bottom, lessThan(navRect.top));
  });
}

class _FakeAppDataProvider extends ChangeNotifier implements AppDataProvider {
  @override
  final List<ExpenseItem> expenses;

  @override
  final List<UserBankItem> userBanks;

  @override
  final List<ReminderItem> reminders;

  @override
  final List<SalarySchedule> salaries;

  @override
  final List<CreditCardItem> creditCards = const [];

  @override
  final List<EmiPlan> emiPlans;

  final List<String> postedEmis = [];
  final List<(String, bool)> toggledEmis = [];
  final List<EmiPlan> updatedEmis = [];

  @override
  final String userEmail = 'user@example.com';

  @override
  final String? selectedBankId = null;

  @override
  bool get isLoadingExpenses => false;

  @override
  double get totalCreditOutstanding => 0.0;

  @override
  UserBankItem? get selectedBank => null;

  _FakeAppDataProvider({
    required this.expenses,
    this.userBanks = const [],
    this.reminders = const [],
    this.salaries = const [],
    this.emiPlans = const [],
  });

  @override
  Future<void> postEmiInstallmentNow(EmiPlan plan) async {
    postedEmis.add(plan.id);
  }

  @override
  Future<void> toggleEmiActive(EmiPlan plan, bool active) async {
    toggledEmis.add((plan.id, active));
  }

  @override
  Future<void> updateEmiPlan(EmiPlan plan) async {
    updatedEmis.add(plan);
  }

  @override
  int get activeRemindersCount => reminders.where((r) => r.isActive).length;

  @override
  ReminderItem? reminderForExpense(String expenseId) {
    for (final r in reminders) {
      if (r.expenseId == expenseId || r.id == expenseId) return r;
    }
    return null;
  }

  @override
  List<String> get categoryNames => kDefaultCategories;

  @override
  Map<String, String> get categoryNameToId =>
      {for (final c in kDefaultCategories) c: c.toLowerCase()};

  @override
  Map<String, String> get categoryIdToName =>
      {for (final c in kDefaultCategories) c.toLowerCase(): c};

  @override
  UserBankItem? get primaryBank => userBanks.firstOrNull;

  @override
  CreditCardItem? creditCardById(String? id) =>
      creditCards.where((c) => c.id == id).firstOrNull;

  @override
  String bankDisplayName(String bankId) {
    final hit = userBanks.where((b) => b.bankId == bankId).firstOrNull;
    return hit?.name ?? bankId.toUpperCase();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
