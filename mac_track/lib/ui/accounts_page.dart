import 'package:feather_icons/feather_icons.dart';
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
import 'package:mac_track/ui/dialogues/edit_emi_dialog.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:mac_track/ui/widgets/credit_card_wallet_view.dart';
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
        isDestructive: true,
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
        decoration: AppTheme.getBackgroundDecoration(themeMode, context),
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
                  CreditCardWalletView(
                    cards: appData.creditCards,
                    expenses: appData.expenses,
                    emiPlans: appData.emiPlans,
                    totalOutstanding: appData.totalCreditOutstanding,
                    isLoading: appData.isLoadingExpenses && appData.expenses.isEmpty,
                    inr: inr,
                    ledgerResolver: (c) => appData.cardLedger(c),
                    bankNameResolver: appData.bankDisplayName,
                    onPayCard: (card) => showDialog(
                      context: context,
                      builder: (_) => PayCreditCardDialog(card: card),
                    ),
                    onEditCard: (card) => showDialog(
                      context: context,
                      builder: (_) => AddCreditCardDialog(existing: card),
                    ),
                    onDeleteCard: (card) => _confirmDeleteCard(appData, card),
                    onAddCard: appData.userBanks.isNotEmpty
                        ? () => showDialog(
                              context: context,
                              builder: (_) => const AddCreditCardDialog(),
                            )
                        : null,
                    onOpenEmisTab: () => setState(() => _sectionIndex = 2),
                  )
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
                icon: const Icon(FeatherIcons.plus, size: 18),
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
                FeatherIcons.briefcase,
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
                onPressed: appData.userBanks.isEmpty
                    ? null
                    : () => showDialog(
                          context: context,
                          builder: (_) => const CreateEmiPlanDialog(),
                        ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF065F46),
                  disabledBackgroundColor: Colors.white.withValues(alpha: 0.28),
                  disabledForegroundColor: Colors.white70,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(FeatherIcons.plus, size: 18),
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
                FeatherIcons.repeat,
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
                          onPressed: _isMutating
                              ? null
                              : () => _confirmPostNextEmi(
                                    appData,
                                    emi,
                                    inr,
                                    sourceLabel,
                                  ),
                          child: const Text('Post Next EMI'),
                        ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Edit EMI',
                        icon: const Icon(FeatherIcons.edit2, size: 19),
                        onPressed: _isMutating
                            ? null
                            : () => showDialog(
                                  context: context,
                                  builder: (_) => EditEmiDialog(emi: emi),
                                ),
                      ),
                      if (!emi.isCompleted)
                        IconButton(
                          tooltip: emi.isActive ? 'Pause EMI' : 'Resume EMI',
                          icon: Icon(
                            emi.isActive
                                ? FeatherIcons.pauseCircle
                                : FeatherIcons.playCircle,
                          ),
                          onPressed: _isMutating
                              ? null
                              : () => _confirmToggleEmi(appData, emi),
                        ),
                      IconButton(
                        tooltip: 'Delete EMI',
                        icon: const Icon(
                          FeatherIcons.trash2,
                          color: AppColors.danger,
                        ),
                        onPressed: _isMutating
                            ? null
                            : () => _confirmDeleteEmi(appData, emi),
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

  Future<void> _confirmPostNextEmi(
    AppDataProvider appData,
    EmiPlan emi,
    NumberFormat inr,
    String sourceLabel,
  ) async {
    final nextNumber = emi.paidInstallments + 1;
    await showDialog<void>(
      context: context,
      builder: (ctx) => CommonDialog(
        title: 'Post EMI Installment',
        primaryActionText: 'Post EMI',
        cancelText: 'Cancel',
        body: Text(
          'Post installment #$nextNumber of ${emi.tenureMonths} (${inr.format(emi.monthlyAmount)}) for "${emi.title}" under $sourceLabel?',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        onPrimaryAction: () async {
          Navigator.of(ctx).pop();
          setState(() => _isMutating = true);
          try {
            await appData.postEmiInstallmentNow(emi);
            showToast('EMI installment recorded');
          } catch (_) {
            showToast('Failed to record EMI', isSuccess: false);
          } finally {
            if (mounted) setState(() => _isMutating = false);
          }
        },
      ),
    );
  }

  Future<void> _confirmToggleEmi(
    AppDataProvider appData,
    EmiPlan emi,
  ) async {
    final willPause = emi.isActive;
    await showDialog<void>(
      context: context,
      builder: (ctx) => CommonDialog(
        title: willPause ? 'Pause EMI Plan' : 'Resume EMI Plan',
        isDestructive: willPause,
        primaryActionText: willPause ? 'Pause' : 'Resume',
        cancelText: 'Cancel',
        body: Text(
          willPause
              ? 'Pause "${emi.title}"? Monthly installments will stop auto-posting until you resume it.'
              : 'Resume "${emi.title}"? Monthly installments will resume auto-posting on schedule.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        onPrimaryAction: () async {
          Navigator.of(ctx).pop();
          setState(() => _isMutating = true);
          try {
            await appData.toggleEmiActive(emi, !willPause);
            showToast('${emi.title} ${willPause ? 'paused' : 'resumed'}');
          } catch (_) {
            showToast(
              'Failed to ${willPause ? 'pause' : 'resume'} EMI',
              isSuccess: false,
            );
          } finally {
            if (mounted) setState(() => _isMutating = false);
          }
        },
      ),
    );
  }

  Future<void> _confirmDeleteCard(
    AppDataProvider appData,
    CreditCardItem card,
  ) async {
    showDialog(
      context: context,
      builder: (ctx) => CommonDialog(
        title: 'Delete Credit Card',
        isDestructive: true,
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
        isDestructive: true,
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

