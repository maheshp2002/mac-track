import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/common_app_bar.dart';
import 'package:mac_track/ui/components/curved_toggle_button.dart';
import 'package:mac_track/ui/components/graph.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/utils/report_analytics.dart';
import 'package:provider/provider.dart';

class Insight extends StatefulWidget {
  const Insight({super.key});

  @override
  InsightState createState() => InsightState();
}

class InsightState extends State<Insight> {
  int _periodIndex = 1; // 0 = Weekly, 1 = Monthly, 2 = Yearly
  String _selectedBankFilter = AppConstants.allItem;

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

    final now = DateTime.now();
    final bankFiltered = appData.expenses.where((e) {
      if (_selectedBankFilter == AppConstants.allItem) return true;
      return e.bankId == _selectedBankFilter;
    }).toList();

    final periodFiltered = bankFiltered.where((e) {
      if (_periodIndex == 0) {
        final weekAgo = DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 6));
        return !e.timestamp.isBefore(weekAgo);
      } else if (_periodIndex == 1) {
        return e.timestamp.month == now.month && e.timestamp.year == now.year;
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
        decoration: AppTheme.getBackgroundDecoration(themeMode),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CurvedToggleButton(
                  selectedIndex: _periodIndex,
                  labels: const ['Weekly', 'Monthly', 'Yearly'],
                  onChanged: (idx) => setState(() => _periodIndex = idx),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: custom?.cardBackgroundColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: custom?.cardBorderColor ?? Colors.grey,
                      ),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedBankFilter,
                        isExpanded: true,
                        dropdownColor: theme.dialogTheme.backgroundColor,
                        items: [
                          DropdownMenuItem(
                            value: AppConstants.allItem,
                            child: Text('All Banks',
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium),
                          ),
                          ...appData.userBanks.map((bank) {
                            return DropdownMenuItem(
                              value: bank.bankId,
                              child: Text(
                                bank.name,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium,
                              ),
                            );
                          }),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedBankFilter = val);
                          }
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _MetricCard(
                    label: 'Outflow',
                    value: inr.format(summary.totalOutflow),
                    sub: '${summary.outflowCount} debits',
                    accent: AppColors.danger,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricCard(
                    label: 'Inflow',
                    value: inr.format(summary.totalInflow),
                    sub: '${summary.inflowCount} credits',
                    accent: AppColors.secondaryGreen,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricCard(
                    label: 'Savings',
                    value: '${summary.savingsRatePercent.toStringAsFixed(0)}%',
                    sub: inr.format(summary.netCashflow),
                    accent: summary.netCashflow >= 0
                        ? AppColors.secondaryGreen
                        : AppColors.danger,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: custom?.cardBackgroundColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: custom?.cardBorderColor ?? Colors.grey,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Cashflow Trend', style: theme.textTheme.titleLarge),
                      const Row(
                        children: [
                          _LegendDot(color: AppColors.secondaryGreen, label: 'In'),
                          SizedBox(width: 10),
                          _LegendDot(color: AppColors.danger, label: 'Out'),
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
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: custom?.cardBackgroundColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: custom?.cardBorderColor ?? Colors.grey,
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
                    ...summary.categoryBreakdown.map((cat) {
                      final visual = AppIcons.categoryVisual(cat.categoryName);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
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
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                Text(
                                  '${inr.format(cat.amount)} (${cat.percentage.toStringAsFixed(0)}%)',
                                  style: theme.textTheme.bodyMedium
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: (cat.percentage / 100).clamp(0.0, 1.0),
                                minHeight: 6,
                                backgroundColor:
                                    visual.color.withValues(alpha: 0.12),
                                valueColor: AlwaysStoppedAnimation(visual.color),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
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
  final String value;
  final String sub;
  final Color accent;

  const _MetricCard({
    required this.label,
    required this.value,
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
            child: Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                color: accent,
                fontWeight: FontWeight.w700,
              ),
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
