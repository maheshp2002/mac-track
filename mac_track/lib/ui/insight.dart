import 'package:feather_icons/feather_icons.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/animated_entrance.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/common_app_bar.dart';
import 'package:mac_track/ui/components/curved_toggle_button.dart';
import 'package:mac_track/ui/components/graph.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/app_dropdown_field.dart';
import 'package:mac_track/utils/report_analytics.dart';
import 'package:provider/provider.dart';

class Insight extends StatefulWidget {
  const Insight({super.key});

  @override
  InsightState createState() => InsightState();
}

class InsightState extends State<Insight> {
  int _periodIndex = 1; // 0 = Weekly, 1 = Monthly, 2 = Quarterly, 3 = Yearly
  String _selectedBankFilter = AppConstants.allItem;
  String _selectedCardFilter = AppConstants.allItem;

  static const String _cashOnlyFilter = '__cash_only__';

  Widget _badgeIcon(IconData icon, Color color) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(icon, size: 12, color: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = Provider.of<ThemeManager>(context).themeMode;
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final appData = context.watch<AppDataProvider>();

    final validBankIds = {
      AppConstants.allItem,
      ...appData.userBanks.map((b) => b.bankId),
    };
    if (!validBankIds.contains(_selectedBankFilter)) {
      _selectedBankFilter = AppConstants.allItem;
    }

    final validCardIds = {
      AppConstants.allItem,
      _cashOnlyFilter,
      ...appData.creditCards.map((c) => c.id),
    };
    if (!validCardIds.contains(_selectedCardFilter)) {
      _selectedCardFilter = AppConstants.allItem;
    }

    final now = DateTime.now();
    final bankFiltered = appData.expenses.where((e) {
      if (_selectedBankFilter != AppConstants.allItem &&
          e.bankId != _selectedBankFilter) {
        return false;
      }
      if (_selectedCardFilter == _cashOnlyFilter) {
        return !e.isCreditExpense && !e.isCardBillSettlement;
      }
      if (_selectedCardFilter != AppConstants.allItem) {
        return e.creditCardId == _selectedCardFilter;
      }
      return true;
    }).toList();

    final periodFiltered = bankFiltered.where((e) {
      if (_periodIndex == 0) {
        final weekAgo = DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 6));
        return !e.timestamp.isBefore(weekAgo);
      } else if (_periodIndex == 1) {
        return e.timestamp.month == now.month && e.timestamp.year == now.year;
      } else if (_periodIndex == 2) {
        final qStartMonth = ((now.month - 1) ~/ 3) * 3 + 1;
        final qStart = DateTime(now.year, qStartMonth, 1);
        final qEnd = DateTime(now.year, qStartMonth + 3, 0, 23, 59, 59);
        return !e.timestamp.isBefore(qStart) && !e.timestamp.isAfter(qEnd);
      } else {
        return e.timestamp.year == now.year;
      }
    }).toList();

    final summary = ReportSummary.compute(
      periodFiltered,
      bankNameResolver: appData.bankDisplayName,
    );

    final inr = NumberFormat.currency(
      locale: AppConstants.englishIndiaLocale,
      symbol: AppConstants.rupeesSymbol,
      decimalDigits: 0,
    );

    return Scaffold(
      appBar: const CommonAppBar(title: 'Insights'),
      body: Container(
        decoration: AppTheme.getBackgroundDecoration(themeMode, context),
        child: ListView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          children: [
            Center(
              child: CurvedToggleButton(
                selectedIndex: _periodIndex,
                labels: const ['Weekly', 'Monthly', 'Quarterly', 'Yearly'],
                onChanged: (idx) => setState(() => _periodIndex = idx),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppDropdownField<String>(
                    label: 'Bank',
                    compact: true,
                    value: _selectedBankFilter,
                    items: [
                      AppDropdownItem(
                        value: AppConstants.allItem,
                        label: 'All Banks',
                        leading: _badgeIcon(
                          FeatherIcons.briefcase,
                          AppColors.secondaryGreen,
                        ),
                      ),
                      ...appData.userBanks.map(
                        (bank) => AppDropdownItem(
                          value: bank.bankId,
                          label: bank.name,
                          leading: BankBadge(bankName: bank.name, size: 20),
                        ),
                      ),
                    ],
                    onChanged: (val) =>
                        setState(() => _selectedBankFilter = val),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppDropdownField<String>(
                    label: 'Credit Card',
                    compact: true,
                    value: _selectedCardFilter,
                    items: [
                      AppDropdownItem(
                        value: AppConstants.allItem,
                        label: 'All Cards',
                        leading: _badgeIcon(
                          FeatherIcons.creditCard,
                          AppColors.purple,
                        ),
                      ),
                      AppDropdownItem(
                        value: _cashOnlyFilter,
                        label: 'Bank / Cash Only',
                        leading: _badgeIcon(
                          FeatherIcons.dollarSign,
                          AppColors.secondary,
                        ),
                      ),
                      ...appData.creditCards.map(
                        (card) => AppDropdownItem(
                          value: card.id,
                          label: card.cardName,
                          leading: _badgeIcon(
                            FeatherIcons.creditCard,
                            AppColors.purple,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (val) =>
                        setState(() => _selectedCardFilter = val),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            AnimatedEntrance(
              delay: const Duration(milliseconds: 100),
              child: Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: 'Outflow',
                      numericValue: summary.totalOutflow,
                      isPercent: false,
                      inr: inr,
                      sub: '${summary.outflowCount} debits',
                      accent: AppColors.danger,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      label: 'Inflow',
                      numericValue: summary.totalInflow,
                      isPercent: false,
                      inr: inr,
                      sub: '${summary.inflowCount} credits',
                      accent: AppColors.secondaryGreen,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      label: 'Savings',
                      numericValue: summary.savingsRatePercent,
                      isPercent: true,
                      inr: inr,
                      sub: inr.format(summary.netCashflow),
                      accent: summary.netCashflow >= 0
                          ? AppColors.secondaryGreen
                          : AppColors.danger,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AnimatedEntrance(
              delay: const Duration(milliseconds: 220),
              child: Container(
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
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Cashflow Trend', style: theme.textTheme.titleLarge),
                      Row(
                        children: [
                          _LegendDot(
                            color: theme.brightness == Brightness.dark
                                ? AppColors.neonInflow
                                : AppColors.secondaryGreen,
                            label: 'In',
                          ),
                          const SizedBox(width: 10),
                          _LegendDot(
                            color: theme.brightness == Brightness.dark
                                ? AppColors.neonOutflow
                                : const Color(0xFFEA580C),
                            label: 'Out',
                          ),
                        ],
                      ),
                    ],
                  ),
                  ExpenseGraph(
                    expenses: bankFiltered,
                    periodIndex: _periodIndex,
                  ),
                ],
              ),
            ),
            ),
            const SizedBox(height: 16),
            AnimatedEntrance(
              delay: const Duration(milliseconds: 340),
              child: Container(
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
                  Text('Spending by Category', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 12),
                  if (summary.categoryBreakdown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Center(
                        child: Text(
                          'No expenses recorded for this period.',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    )
                  else
                    ...summary.categoryBreakdown.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final cat = entry.value;
                      final visual = AppIcons.categoryVisual(cat.categoryName);
                      final targetFraction =
                          (cat.percentage / 100).clamp(0.0, 1.0);
                      final durationMs = 1100 + (idx.clamp(0, 6) * 140);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey(
                            'prog_${cat.categoryName}_${_periodIndex}_${_selectedBankFilter}_${_selectedCardFilter}_${cat.amount}',
                          ),
                          duration: Duration(milliseconds: durationMs),
                          curve: Curves.easeOutCubic,
                          tween: Tween<double>(begin: 0.0, end: 1.0),
                          builder: (context, t, _) {
                            final animatedPct = (cat.percentage * t);
                            final animatedAmt = (cat.amount * t);

                            return Column(
                              children: [
                                Row(
                                  children: [
                                    CategoryIconBadge(
                                      categoryName: cat.categoryName,
                                      size: 32,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        cat.categoryName,
                                        style: theme.textTheme.bodyLarge
                                            ?.copyWith(
                                                fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                    Text(
                                      '${inr.format(animatedAmt)} (${animatedPct.toStringAsFixed(0)}%)',
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                              fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: targetFraction * t,
                                    minHeight: 7,
                                    backgroundColor:
                                        visual.color.withValues(alpha: 0.12),
                                    valueColor:
                                        AlwaysStoppedAnimation(visual.color),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      );
                    }),
                ],
              ),
            ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String label;
  final double numericValue;
  final bool isPercent;
  final NumberFormat inr;
  final String sub;
  final Color accent;

  const _MetricCard({
    required this.label,
    required this.numericValue,
    required this.isPercent,
    required this.inr,
    required this.sub,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: custom?.cardBackgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: custom?.cardBorderColor ?? Colors.grey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: TweenAnimationBuilder<double>(
              duration: const Duration(milliseconds: 1100),
              curve: Curves.easeOutCubic,
              tween: Tween<double>(begin: 0.0, end: numericValue),
              builder: (context, val, _) {
                final text = isPercent
                    ? '${val.toStringAsFixed(0)}%'
                    : inr.format(val);
                return Text(
                  text,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
