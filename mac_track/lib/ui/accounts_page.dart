import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/credit_card_item.dart';
import 'package:mac_track/models/emi_plan.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/animated_entrance.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/common_app_bar.dart';
import 'package:mac_track/ui/components/curved_toggle_button.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/dialogues/add_bank.dart';
import 'package:mac_track/ui/dialogues/credit_card_dialogs.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:provider/provider.dart';

class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key});

  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  int _sectionIndex = 0; // 0 = Banks, 1 = Credit Cards, 2 = EMIs
  bool _isMutating = false;

  String _ordinal(int day) {
    if (day >= 11 && day <= 13) return '${day}th';
    switch (day % 10) {
      case 1:
        return '${day}st';
      case 2:
        return '${day}nd';
      case 3:
        return '${day}rd';
      default:
        return '${day}th';
    }
  }

  Future<void> _setPrimary(AppDataProvider appData, UserBankItem bank) async {
    if (_isMutating || bank.isPrimary) return;
    setState(() => _isMutating = true);
    try {
      await appData.setPrimaryBank(bank.documentId);
      appData.selectBank(bank.bankId);
      showToast('${bank.name} set as primary');
    } catch (_) {
      showToast('Failed to update primary bank', isSuccess: false);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _confirmDeleteBank(
    AppDataProvider appData,
    UserBankItem bank,
  ) async {
    final theme = Theme.of(context);
    if (bank.isPrimary && appData.userBanks.length > 1) {
      showDialog(
        context: context,
        builder: (ctx) => CommonDialog(
          title: 'Action Not Allowed',
          primaryActionText: 'OK',
          cancelText: null,
          onPrimaryAction: () => Navigator.of(ctx).pop(),
          body: Text(
            'You cannot delete the primary bank while other banks exist. Please make another bank primary first.',
            style: theme.textTheme.bodyLarge,
          ),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => CommonDialog(
        title: 'Delete Bank Account',
        primaryActionText: 'Delete',
        cancelText: 'Cancel',
        body: Text(
          'Delete "${bank.name}" and all its associated transactions? This cannot be undone.',
          style: theme.textTheme.bodyLarge,
        ),
        onPrimaryAction: () async {
          Navigator.of(ctx).pop();
          setState(() => _isMutating = true);
          try {
            await appData.deleteBank(bank);
            showToast('${bank.name} deleted');
          } catch (_) {
            showToast('Failed to delete bank', isSuccess: false);
          } finally {
            if (mounted) setState(() => _isMutating = false);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = Provider.of<ThemeManager>(context).themeMode;
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final appData = context.watch<AppDataProvider>();

    final inr = NumberFormat.currency(
      locale: AppConstants.englishIndiaLocale,
      symbol: AppConstants.rupeesSymbol,
      decimalDigits: 0,
    );

    // Aggregate per bank in one pass (credit card expenses do not deduct cash balance)
    final bankBalances = <String, double>{};
    final bankTxnCounts = <String, int>{};
    double netWorth = 0;

    for (final tx in appData.expenses) {
      final delta = tx.bankBalanceDelta;
      bankBalances[tx.bankId] = (bankBalances[tx.bankId] ?? 0) + delta;
      bankTxnCounts[tx.bankId] = (bankTxnCounts[tx.bankId] ?? 0) + 1;
      netWorth += delta;
    }

    return Scaffold(
      appBar: const CommonAppBar(title: 'Banks & Cards'),
      body: Container(
        decoration: AppTheme.getBackgroundDecoration(themeMode),
        child: Stack(
          children: [
            ListView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
              children: [
                Center(
                  child: CurvedToggleButton(
                    selectedIndex: _sectionIndex,
                    labels: const ['Banks', 'Credit Cards', 'EMIs'],
                    onChanged: (idx) => setState(() => _sectionIndex = idx),
                  ),
                ),
                const SizedBox(height: 14),
                if (_sectionIndex == 0)
                  ..._buildBanksSection(
                    theme,
                    custom,
                    appData,
                    inr,
                    netWorth,
                    bankBalances,
                    bankTxnCounts,
                  )
                else if (_sectionIndex == 1)
                  ..._buildCreditCardsSection(theme, custom, appData, inr)
                else
                  ..._buildEmiSection(theme, custom, appData, inr),
              ],
            ),
            if (_isMutating)
              Container(
                color: Colors.black.withValues(alpha: 0.25),
                child: const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.secondaryGreen,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBanksSection(
    ThemeData theme,
    AppThemeExtension? custom,
    AppDataProvider appData,
    NumberFormat inr,
    double netWorth,
    Map<String, double> bankBalances,
    Map<String, int> bankTxnCounts,
  ) {
    return [
      AnimatedEntrance(
        delay: const Duration(milliseconds: 100),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Consolidated Net Balance',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    inr.format(netWorth),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${appData.userBanks.length} linked account${appData.userBanks.length == 1 ? '' : 's'}',
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (_) => AddBankDialog(
                      userBanks: appData.userBanks
                          .map((b) => b.toLegacyMap())
                          .toList(),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondaryGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Bank'),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      if (appData.userBanks.isEmpty)
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: custom?.cardBackgroundColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: custom?.cardBorderColor ?? Colors.grey,
              width: 0.7,
            ),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.account_balance_outlined,
                size: 40,
                color: AppColors.secondaryGreen,
              ),
              const SizedBox(height: 10),
              Text('No banks linked yet', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Add HDFC, ICICI, SBI, Kotak, Federal, Canara, or any custom bank.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        )
      else
        ...appData.userBanks.asMap().entries.map((mapEntry) {
          final idx = mapEntry.key;
          final bank = mapEntry.value;
          final balance = bankBalances[bank.bankId] ?? 0.0;
          final count = bankTxnCounts[bank.bankId] ?? 0;

          return ScrollRevealItem(
            key: ValueKey('bank_${bank.documentId}'),
            index: idx,
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: custom?.cardBackgroundColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: bank.isPrimary
                      ? AppColors.secondaryGreen.withValues(alpha: 0.6)
                      : (custom?.cardBorderColor ?? Colors.grey),
                  width: bank.isPrimary ? 1.2 : 0.7,
                ),
              ),
              child: Row(
                children: [
                  BankBadge(bankName: bank.name, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                bank.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleLarge,
                              ),
                            ),
                            if (bank.isPrimary) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.secondaryGreen
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'Primary',
                                  style: TextStyle(
                                    color: AppColors.secondaryGreen,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Balance: ${inr.format(balance)} • $count txns',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    color: theme.dialogTheme.backgroundColor,
                    onSelected: (action) {
                      if (action == 'primary') {
                        _setPrimary(appData, bank);
                      } else if (action == 'select') {
                        appData.selectBank(bank.bankId);
                        showToast('Switched active bank to ${bank.name}');
                      } else if (action == 'delete') {
                        _confirmDeleteBank(appData, bank);
                      }
                    },
                    itemBuilder: (_) => [
                      if (!bank.isPrimary)
                        const PopupMenuItem(
                          value: 'primary',
                          child: Text('Set as Primary'),
                        ),
                      const PopupMenuItem(
                        value: 'select',
                        child: Text('Use as Active Bank'),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          'Delete Bank',
                          style: TextStyle(color: AppColors.danger),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
    ];
  }

  List<Widget> _buildCreditCardsSection(
    ThemeData theme,
    AppThemeExtension? custom,
    AppDataProvider appData,
    NumberFormat inr,
  ) {
    final now = DateTime.now();
    return [
      AnimatedEntrance(
        delay: const Duration(milliseconds: 100),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              colors: [Color(0xFF312E81), Color(0xFF4338CA)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Total Credit Outstanding',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    inr.format(appData.totalCreditOutstanding),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${appData.creditCards.length} credit card${appData.creditCards.length == 1 ? '' : 's'}',
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const AddCreditCardDialog(),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondaryGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.add_card_rounded, size: 18),
                label: const Text('Add Card'),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      if (appData.creditCards.isEmpty)
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: custom?.cardBackgroundColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: custom?.cardBorderColor ?? Colors.grey,
              width: 0.7,
            ),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.credit_card_outlined,
                size: 40,
                color: AppColors.purple,
              ),
              const SizedBox(height: 10),
              Text('No credit cards added yet', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Add bank credit cards, Swiggy cards, or fuel cards with bill gen & due dates.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        )
      else
        ...appData.creditCards.asMap().entries.map((entry) {
          final idx = entry.key;
          final card = entry.value;
          final ledger = appData.cardLedger(card);
          final dueDate = card.dueDateForMonth(now.year, now.month);
          final dueKey = CreditCardItem.monthKey(dueDate);
          final isEarlyPaid = card.isCycleEarlyPaid(dueKey);
          final isSettled = card.isCycleSettled(dueKey);

          return ScrollRevealItem(
            key: ValueKey('cc_${card.id}'),
            index: idx,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _FlipCreditCardTile(
                card: card,
                cardIndex: idx,
                outstanding: ledger.outstanding,
                dueDate: dueDate,
                isSettled: isSettled,
                isEarlyPaid: isEarlyPaid,
                settlementBankName: card.defaultSettlementBankId.isNotEmpty
                    ? appData.bankDisplayName(card.defaultSettlementBankId)
                    : 'Auto-matched Bank',
                inr: inr,
                ordinalFormatter: _ordinal,
                onPayPressed: () => showDialog(
                  context: context,
                  builder: (_) => PayCreditCardDialog(card: card),
                ),
                onEditPressed: () => showDialog(
                  context: context,
                  builder: (_) => AddCreditCardDialog(existing: card),
                ),
                onDeletePressed: () => _confirmDeleteCard(appData, card),
              ),
            ),
          );
        }),
    ];
  }

  List<Widget> _buildEmiSection(
    ThemeData theme,
    AppThemeExtension? custom,
    AppDataProvider appData,
    NumberFormat inr,
  ) {
    final activeMonthlyTotal = appData.emiPlans
        .where((e) => e.isActive && !e.isCompleted)
        .fold<double>(0.0, (sum, e) => sum + e.monthlyAmount);

    return [
      AnimatedEntrance(
        delay: const Duration(milliseconds: 100),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              colors: [Color(0xFF065F46), Color(0xFF059669)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Active Monthly EMIs',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    inr.format(activeMonthlyTotal),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${appData.emiPlans.where((e) => e.isActive).length} active plan${appData.emiPlans.where((e) => e.isActive).length == 1 ? '' : 's'}',
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => const CreateEmiPlanDialog(),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF065F46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New EMI'),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      if (appData.emiPlans.isEmpty)
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: custom?.cardBackgroundColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: custom?.cardBorderColor ?? Colors.grey,
              width: 0.7,
            ),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.event_repeat_rounded,
                size: 40,
                color: AppColors.secondaryGreen,
              ),
              const SizedBox(height: 10),
              Text('No EMI plans created', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Create normal bank EMIs or assign EMIs against any credit card.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        )
      else
        ...appData.emiPlans.asMap().entries.map((entry) {
          final idx = entry.key;
          final emi = entry.value;
          final progress = (emi.paidInstallments / emi.tenureMonths).clamp(0.0, 1.0);
          final sourceLabel = emi.isCreditCardEmi
              ? 'Card: ${emi.creditCardName ?? 'Credit Card'}'
              : 'Bank: ${appData.bankDisplayName(emi.bankId)}';

          return ScrollRevealItem(
            key: ValueKey('emi_${emi.id}'),
            index: idx,
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: custom?.cardBackgroundColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: custom?.cardBorderColor ?? Colors.grey,
                  width: 0.7,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CategoryIconBadge(categoryName: emi.categoryName, size: 38),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(emi.title, style: theme.textTheme.titleLarge),
                            Text(
                              '$sourceLabel • ${_ordinal(emi.dayOfMonth)} monthly',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${inr.format(emi.monthlyAmount)}/mo',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${emi.paidInstallments}/${emi.tenureMonths} EMIs paid',
                        style: theme.textTheme.bodySmall,
                      ),
                      Text(
                        emi.isCompleted
                            ? 'Completed'
                            : 'Remaining: ${inr.format(emi.remainingAmount)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: emi.isCompleted
                              ? AppColors.secondaryGreen
                              : null,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor:
                          AppColors.secondaryGreen.withValues(alpha: 0.14),
                      valueColor: const AlwaysStoppedAnimation(
                        AppColors.secondaryGreen,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (!emi.isCompleted)
                        OutlinedButton(
                          onPressed: () async {
                            try {
                              await appData.postEmiInstallmentNow(emi);
                              showToast('EMI installment recorded');
                            } catch (_) {
                              showToast('Failed to record EMI', isSuccess: false);
                            }
                          },
                          child: const Text('Post Next EMI'),
                        ),
                      const Spacer(),
                      if (!emi.isCompleted)
                        IconButton(
                          tooltip: emi.isActive ? 'Pause EMI' : 'Resume EMI',
                          icon: Icon(
                            emi.isActive
                                ? Icons.pause_circle_outline_rounded
                                : Icons.play_circle_outline_rounded,
                          ),
                          onPressed: () =>
                              appData.toggleEmiActive(emi, !emi.isActive),
                        ),
                      IconButton(
                        tooltip: 'Delete EMI',
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: AppColors.danger,
                        ),
                        onPressed: () => _confirmDeleteEmi(appData, emi),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
    ];
  }

  Future<void> _confirmDeleteCard(
    AppDataProvider appData,
    CreditCardItem card,
  ) async {
    showDialog(
      context: context,
      builder: (ctx) => CommonDialog(
        title: 'Delete Credit Card',
        primaryActionText: 'Delete',
        cancelText: 'Cancel',
        body: Text(
          'Remove "${card.cardName}"? Existing transactions remain in history.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        onPrimaryAction: () async {
          Navigator.of(ctx).pop();
          await appData.deleteCreditCard(card.id);
          showToast('${card.cardName} deleted');
        },
      ),
    );
  }

  Future<void> _confirmDeleteEmi(
    AppDataProvider appData,
    EmiPlan emi,
  ) async {
    showDialog(
      context: context,
      builder: (ctx) => CommonDialog(
        title: 'Delete EMI Plan',
        primaryActionText: 'Delete',
        cancelText: 'Cancel',
        body: Text(
          'Delete EMI "${emi.title}"? Posted installments remain in history.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        onPrimaryAction: () async {
          Navigator.of(ctx).pop();
          await appData.deleteEmiPlan(emi.id);
          showToast('${emi.title} deleted');
        },
      ),
    );
  }
}

class _FlipCreditCardTile extends StatefulWidget {
  final CreditCardItem card;
  final int cardIndex;
  final double outstanding;
  final DateTime dueDate;
  final bool isSettled;
  final bool isEarlyPaid;
  final String settlementBankName;
  final NumberFormat inr;
  final String Function(int day) ordinalFormatter;
  final VoidCallback onPayPressed;
  final VoidCallback onEditPressed;
  final VoidCallback onDeletePressed;

  const _FlipCreditCardTile({
    required this.card,
    required this.cardIndex,
    required this.outstanding,
    required this.dueDate,
    required this.isSettled,
    required this.isEarlyPaid,
    required this.settlementBankName,
    required this.inr,
    required this.ordinalFormatter,
    required this.onPayPressed,
    required this.onEditPressed,
    required this.onDeletePressed,
  });

  @override
  State<_FlipCreditCardTile> createState() => _FlipCreditCardTileState();
}

class _FlipCreditCardTileState extends State<_FlipCreditCardTile> {
  bool _isFlipped = false;

  static const _gradients = <List<Color>>[
    [Color(0xFF1E1B4B), Color(0xFF3730A3)],
    [Color(0xFF0F172A), Color(0xFF1E293B)],
    [Color(0xFF064E3B), Color(0xFF0F766E)],
    [Color(0xFF4C1D95), Color(0xFF6D28D9)],
  ];

  @override
  Widget build(BuildContext context) {
    final palette = _gradients[widget.cardIndex % _gradients.length];
    final hasLimit = widget.card.monthlyLimit > 0;
    final ratio = hasLimit
        ? (widget.outstanding / widget.card.monthlyLimit).clamp(0.0, 1.0)
        : 0.0;

    return GestureDetector(
      onTap: () => setState(() => _isFlipped = !_isFlipped),
      child: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 620),
        curve: Curves.easeInOutCubic,
        tween: Tween<double>(begin: 0.0, end: _isFlipped ? 1.0 : 0.0),
        builder: (context, value, _) {
          final angle = value * 3.14159265;
          final showBack = angle > 1.570796;

          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(angle),
            child: Container(
              width: double.infinity,
              height: 204,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  colors: palette,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.14),
                  width: 0.7,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: showBack
                  ? Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.rotationY(3.14159265),
                      child: _buildBack(context),
                    )
                  : _buildFront(context, hasLimit, ratio),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFront(BuildContext context, bool hasLimit, double ratio) {
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Gold EMV chip accent
              Container(
                width: 34,
                height: 24,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFDE68A), Color(0xFFD97706)],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.wifi_rounded,
                size: 18,
                color: Colors.white.withValues(alpha: 0.65),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.card.issuerName.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              if (widget.isSettled)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.mintAccent.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    widget.isEarlyPaid
                        ? '${DateFormat('MMM').format(widget.dueDate)} Early Paid'
                        : '${DateFormat('MMM').format(widget.dueDate)} Paid',
                    style: const TextStyle(
                      color: AppColors.mintAccent,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              else
                const Text(
                  'Tap to flip',
                  style: TextStyle(color: Colors.white54, fontSize: 11),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            widget.card.cardName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
          const Spacer(),
          if (hasLimit) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 4.5,
                backgroundColor: Colors.white.withValues(alpha: 0.16),
                valueColor: AlwaysStoppedAnimation(
                  ratio > 0.8 ? AppColors.neonCoral : AppColors.neonInflow,
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasLimit
                          ? 'Used • Info Limit ${widget.inr.format(widget.card.monthlyLimit)}'
                          : 'Current Outstanding',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.inr.format(widget.outstanding),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: widget.onPayPressed,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.24),
                      width: 0.7,
                    ),
                  ),
                  child: const Text(
                    'Pay / Early',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBack(BuildContext context) {
    final autoLabel = widget.card.autoPayEnabled
        ? 'Auto (${widget.card.autoPayMode == CreditCardItem.payModeMin ? 'Min ${widget.card.minPayPercent.toStringAsFixed(0)}%' : 'Full Pay'})'
        : 'Manual Pay';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          height: 28,
          color: Colors.black.withValues(alpha: 0.48),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _backMeta(
                        'Bill Gen Date',
                        '${widget.ordinalFormatter(widget.card.billGenDay)} Monthly',
                      ),
                    ),
                    Expanded(
                      child: _backMeta(
                        'Last / Due Date',
                        '${widget.ordinalFormatter(widget.card.dueDay)} Monthly',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _backMeta(
                        'Settlement Bank',
                        widget.settlementBankName,
                      ),
                    ),
                    Expanded(
                      child: _backMeta('Repayment Mode', autoLabel),
                    ),
                  ],
                ),
                const Spacer(),
                Row(
                  children: [
                    InkWell(
                      onTap: widget.onPayPressed,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondaryGreen,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Pay / Early Pay',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: widget.onEditPressed,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Edit',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: widget.onDeletePressed,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.danger.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Delete',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    const Text(
                      'Flip',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _backMeta(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white60, fontSize: 10.5),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

