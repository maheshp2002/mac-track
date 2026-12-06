import 'package:feather_icons/feather_icons.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/services/report_export_service.dart';
import 'package:mac_track/ui/components/animated_chip.dart';
import 'package:mac_track/ui/components/animated_entrance.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/common_app_bar.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/app_dropdown_field.dart';
import 'package:mac_track/ui/widgets/calendar_range_picker_dialog.dart';
import 'package:mac_track/utils/report_analytics.dart';
import 'package:provider/provider.dart';

enum ReportPeriodPreset {
  thisMonth('This Month'),
  lastMonth('Last Month'),
  thisQuarter('This Quarter'),
  lastQuarter('Last Quarter'),
  last3Months('Last 3 Months'),
  thisYear('This Year'),
  allTime('All Time'),
  custom('Custom');

  final String label;
  const ReportPeriodPreset(this.label);
}

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  final ReportExportService _exportService = ReportExportService();

  ReportPeriodPreset _periodPreset = ReportPeriodPreset.thisMonth;
  DateTimeRange? _customRange;
  String _selectedBankId = AppConstants.allItem;
  String _selectedType = AppConstants.allItem;
  String _selectedCardFilter = AppConstants.allItem;

  static const String _cashOnlyFilter = '__cash_only__';

  bool _isExportingPdf = false;
  bool _isExportingExcel = false;

  DateTimeRange? _resolveRange() {
    final now = DateTime.now();
    switch (_periodPreset) {
      case ReportPeriodPreset.thisMonth:
        return DateTimeRange(
          start: DateTime(now.year, now.month, 1),
          end: DateTime(now.year, now.month + 1, 0, 23, 59, 59),
        );
      case ReportPeriodPreset.lastMonth:
        final prevStart = DateTime(now.year, now.month - 1, 1);
        final prevEnd = DateTime(now.year, now.month, 0, 23, 59, 59);
        return DateTimeRange(start: prevStart, end: prevEnd);
      case ReportPeriodPreset.thisQuarter:
        final qStartMonth = ((now.month - 1) ~/ 3) * 3 + 1;
        return DateTimeRange(
          start: DateTime(now.year, qStartMonth, 1),
          end: DateTime(now.year, qStartMonth + 3, 0, 23, 59, 59),
        );
      case ReportPeriodPreset.lastQuarter:
        final curQStart = ((now.month - 1) ~/ 3) * 3 + 1;
        final prevQStart = DateTime(now.year, curQStart - 3, 1);
        final prevQEnd = DateTime(prevQStart.year, prevQStart.month + 3, 0, 23, 59, 59);
        return DateTimeRange(start: prevQStart, end: prevQEnd);
      case ReportPeriodPreset.last3Months:
        final start = DateTime(now.year, now.month - 2, 1);
        return DateTimeRange(
          start: start,
          end: DateTime(now.year, now.month + 1, 0, 23, 59, 59),
        );
      case ReportPeriodPreset.thisYear:
        return DateTimeRange(
          start: DateTime(now.year, 1, 1),
          end: DateTime(now.year, 12, 31, 23, 59, 59),
        );
      case ReportPeriodPreset.allTime:
        return null;
      case ReportPeriodPreset.custom:
        return _customRange;
    }
  }

  String _periodDisplayLabel(DateTimeRange? range) {
    if (_periodPreset == ReportPeriodPreset.allTime) return 'All Time';
    if (range == null) return _periodPreset.label;
    final fmt = DateFormat('dd MMM yyyy');
    return '${fmt.format(range.start)} - ${fmt.format(range.end)}';
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDialog<DateTimeRange>(
      context: context,
      builder: (_) => CalendarRangePickerDialog(
        initialRange: _customRange ??
            DateTimeRange(
              start: DateTime(now.year, now.month, 1),
              end: now,
            ),
        firstDate: DateTime(2000, 1, 1),
        lastDate: DateTime(2050, 12, 31),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _periodPreset = ReportPeriodPreset.custom;
      });
    }
  }

  Future<void> _handleExportPdf(
    AppDataProvider appData,
    List<ExpenseItem> transactions,
    ReportSummary summary,
    String periodLabel,
    String bankLabel,
    List<CreditCardReportRow> creditCardRows,
    List<EmiReportRow> emiRows,
    String? cardFilterLabel,
  ) async {
    if (_isExportingPdf ||
        (transactions.isEmpty && creditCardRows.isEmpty && emiRows.isEmpty)) {
      if (transactions.isEmpty && creditCardRows.isEmpty && emiRows.isEmpty) {
        showToast('No report data in the selected range.', isSuccess: false);
      }
      return;
    }

    setState(() => _isExportingPdf = true);
    try {
      final bytes = await _exportService.generatePdfReportBytes(
        transactions: transactions,
        summary: summary,
        periodLabel: periodLabel,
        bankLabel: bankLabel,
        userEmail: appData.userEmail,
        bankNameResolver: appData.bankDisplayName,
        creditCardRows: creditCardRows,
        emiRows: emiRows,
        cardFilterLabel: cardFilterLabel,
      );

      final path = await _exportService.saveOrShareReport(
        bytes: bytes,
        baseFileName: 'MacTrack_Report',
        extension: 'pdf',
        mimeType: 'application/pdf',
        subject: 'MacTrack Financial Report ($periodLabel)',
      );
      showToast('PDF report ready: ${path.split(RegExp(r'[\\/]')).last}');
    } catch (e) {
      showToast('PDF export failed: $e', isSuccess: false);
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  Future<void> _handleExportExcel(
    AppDataProvider appData,
    List<ExpenseItem> transactions,
    ReportSummary summary,
    String periodLabel,
    String bankLabel,
    List<CreditCardReportRow> creditCardRows,
    List<EmiReportRow> emiRows,
    String? cardFilterLabel,
  ) async {
    if (_isExportingExcel ||
        (transactions.isEmpty && creditCardRows.isEmpty && emiRows.isEmpty)) {
      if (transactions.isEmpty && creditCardRows.isEmpty && emiRows.isEmpty) {
        showToast('No report data in the selected range.', isSuccess: false);
      }
      return;
    }

    setState(() => _isExportingExcel = true);
    try {
      final bytes = _exportService.generateExcelReportBytes(
        transactions: transactions,
        summary: summary,
        periodLabel: periodLabel,
        bankLabel: bankLabel,
        userEmail: appData.userEmail,
        bankNameResolver: appData.bankDisplayName,
        creditCardRows: creditCardRows,
        emiRows: emiRows,
        cardFilterLabel: cardFilterLabel,
      );

      final path = await _exportService.saveOrShareReport(
        bytes: bytes,
        baseFileName: 'MacTrack_Report',
        extension: 'xlsx',
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        subject: 'MacTrack Excel Statement ($periodLabel)',
      );
      showToast('Excel report ready: ${path.split(RegExp(r'[\\/]')).last}');
    } catch (e) {
      showToast('Excel export failed: $e', isSuccess: false);
    } finally {
      if (mounted) setState(() => _isExportingExcel = false);
    }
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
    if (!validBankIds.contains(_selectedBankId)) {
      _selectedBankId = AppConstants.allItem;
    }

    final validCardIds = {
      AppConstants.allItem,
      _cashOnlyFilter,
      ...appData.creditCards.map((c) => c.id),
    };
    if (!validCardIds.contains(_selectedCardFilter)) {
      _selectedCardFilter = AppConstants.allItem;
    }

    final range = _resolveRange();
    final periodLabel = _periodDisplayLabel(range);
    final bankLabel = _selectedBankId == AppConstants.allItem
        ? 'All Banks'
        : appData.bankDisplayName(_selectedBankId);
    final String? cardFilterLabel = _selectedCardFilter == AppConstants.allItem
        ? null
        : (_selectedCardFilter == _cashOnlyFilter
            ? 'Bank / Cash Only'
            : (appData.creditCardById(_selectedCardFilter)?.cardName ??
                'Credit Card'));

    final filtered = appData.expenses.where((tx) {
      if (_selectedBankId != AppConstants.allItem &&
          tx.bankId != _selectedBankId) {
        return false;
      }
      if (_selectedType != AppConstants.allItem &&
          tx.transactionType != _selectedType) {
        return false;
      }
      if (_selectedCardFilter == _cashOnlyFilter) {
        if (tx.isCreditExpense || tx.isCardBillSettlement) return false;
      } else if (_selectedCardFilter != AppConstants.allItem) {
        if (tx.creditCardId != _selectedCardFilter) return false;
      }
      if (range != null) {
        if (tx.timestamp.isBefore(range.start) ||
            tx.timestamp.isAfter(range.end)) {
          return false;
        }
      }
      return true;
    }).toList();

    final summary = ReportSummary.compute(
      filtered,
      bankNameResolver: appData.bankDisplayName,
    );

    final creditCardRows = _selectedCardFilter == _cashOnlyFilter
        ? const <CreditCardReportRow>[]
        : appData.creditCards.where((card) {
            if (_selectedCardFilter != AppConstants.allItem &&
                card.id != _selectedCardFilter) {
              return false;
            }
            if (_selectedBankId != AppConstants.allItem &&
                card.defaultSettlementBankId != _selectedBankId &&
                card.bankId != _selectedBankId) {
              return filtered.any((tx) => tx.creditCardId == card.id);
            }
            return true;
          }).map((card) {
            final ledger = appData.cardLedger(card);
            final periodSpend = filtered
                .where((tx) => tx.creditCardId == card.id && tx.isCreditExpense)
                .fold<double>(0.0, (s, tx) => s + tx.amount);
            return CreditCardReportRow(
              cardId: card.id,
              cardName: card.cardName,
              issuerName: card.issuerName,
              monthlyLimit: card.monthlyLimit,
              periodSpend: periodSpend,
              outstanding: ledger.outstanding,
              dueDay: card.dueDay,
              autoPayEnabled: card.autoPayEnabled,
            );
          }).toList();

    final emiRows = appData.emiPlans.where((emi) {
      if (_selectedBankId != AppConstants.allItem &&
          emi.bankId != _selectedBankId) {
        return false;
      }
      if (_selectedCardFilter == _cashOnlyFilter && emi.isCreditCardEmi) {
        return false;
      }
      if (_selectedCardFilter != AppConstants.allItem &&
          _selectedCardFilter != _cashOnlyFilter &&
          emi.creditCardId != _selectedCardFilter) {
        return false;
      }
      return true;
    }).map((emi) {
      final accountLabel = emi.isCreditCardEmi
          ? (emi.creditCardName?.isNotEmpty == true
              ? emi.creditCardName!
              : 'Credit Card')
          : appData.bankDisplayName(emi.bankId);
      return EmiReportRow(
        emiId: emi.id,
        title: emi.title,
        accountLabel: accountLabel,
        monthlyAmount: emi.monthlyAmount,
        totalAmount: emi.totalAmount,
        paidInstallments: emi.paidInstallments,
        tenureMonths: emi.tenureMonths,
        remainingAmount: emi.remainingAmount,
        isActive: emi.isActive,
        isCreditCardEmi: emi.isCreditCardEmi,
      );
    }).toList();

    final inr = NumberFormat.currency(
      locale: AppConstants.englishIndiaLocale,
      symbol: AppConstants.rupeesSymbol,
      decimalDigits: 0,
    );

    return Scaffold(
      appBar: const CommonAppBar(title: 'Financial Reports'),
      body: Container(
        decoration: AppTheme.getBackgroundDecoration(themeMode, context),
        child: ListView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          children: [
            // Period selector chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ReportPeriodPreset.values.map((preset) {
                  final isSelected = _periodPreset == preset;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: AppAnimatedChip(
                      label: preset.label,
                      selected: isSelected,
                      onTap: () {
                        if (preset == ReportPeriodPreset.custom) {
                          _pickCustomRange();
                        } else {
                          setState(() => _periodPreset = preset);
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),

            // Bank & Type dropdowns
            Row(
              children: [
                Expanded(
                  child: AppDropdownField<String>(
                    label: 'Bank',
                    compact: true,
                    value: _selectedBankId,
                    items: [
                      const AppDropdownItem(
                        value: AppConstants.allItem,
                        label: 'All Banks',
                      ),
                      ...appData.userBanks.map((b) => AppDropdownItem(
                            value: b.bankId,
                            label: b.name,
                            leading: BankBadge(bankName: b.name, size: 20),
                          )),
                    ],
                    onChanged: (v) => setState(() => _selectedBankId = v),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppDropdownField<String>(
                    label: 'Type',
                    compact: true,
                    value: _selectedType,
                    items: const [
                      AppDropdownItem(
                        value: AppConstants.allItem,
                        label: 'All Types',
                      ),
                      AppDropdownItem(
                        value: AppConstants.transactionTypeWithdraw,
                        label: 'Withdraw',
                      ),
                      AppDropdownItem(
                        value: AppConstants.transactionTypeDeposit,
                        label: 'Deposit',
                      ),
                      AppDropdownItem(
                        value: AppConstants.transactionTypeTransfer,
                        label: 'Transfer',
                      ),
                      AppDropdownItem(
                        value: AppConstants.transactionTypeCreditExpense,
                        label: 'Credit Expense',
                      ),
                    ],
                    onChanged: (v) => setState(() => _selectedType = v),
                  ),
                ),
              ],
            ),
            if (appData.creditCards.isNotEmpty) ...[
              const SizedBox(height: 10),
              AppDropdownField<String>(
                label: 'Credit Card',
                compact: true,
                value: _selectedCardFilter,
                items: [
                  const AppDropdownItem(
                    value: AppConstants.allItem,
                    label: 'All Cards & Accounts',
                  ),
                  const AppDropdownItem(
                    value: _cashOnlyFilter,
                    label: 'Bank / Cash Only',
                  ),
                  ...appData.creditCards.map(
                    (c) => AppDropdownItem(
                      value: c.id,
                      label: '${c.cardName} (${c.issuerName})',
                      leading: const Icon(
                        FeatherIcons.creditCard,
                        size: 18,
                        color: AppColors.purple,
                      ),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _selectedCardFilter = v),
              ),
            ],
            const SizedBox(height: 14),

            // Export Buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isExportingPdf
                        ? null
                        : () => _handleExportPdf(
                              appData,
                              filtered,
                              summary,
                              periodLabel,
                              bankLabel,
                              creditCardRows,
                              emiRows,
                              cardFilterLabel,
                            ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E293B),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _isExportingPdf
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(FeatherIcons.fileText, size: 19),
                    label: const Text(
                      'Export PDF',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isExportingExcel
                        ? null
                        : () => _handleExportExcel(
                              appData,
                              filtered,
                              summary,
                              periodLabel,
                              bankLabel,
                              creditCardRows,
                              emiRows,
                              cardFilterLabel,
                            ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondaryGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _isExportingExcel
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(FeatherIcons.grid, size: 19),
                    label: const Text(
                      'Export Excel',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Statement Summary Header Card
            AnimatedEntrance(
              delay: const Duration(milliseconds: 120),
              child: Container(
              padding: const EdgeInsets.all(16),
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
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Statement Summary',
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$bankLabel • $periodLabel',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondaryGreen.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${summary.transactionCount} txns',
                          style: const TextStyle(
                            color: AppColors.secondaryGreen,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: _ReportStatTile(
                          label: 'Total Inflow',
                          value: inr.format(summary.totalInflow),
                          valueColor: AppColors.secondaryGreen,
                        ),
                      ),
                      Expanded(
                        child: _ReportStatTile(
                          label: 'Total Outflow',
                          value: inr.format(summary.totalOutflow),
                          valueColor: AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _ReportStatTile(
                          label: 'Net Cashflow',
                          value: inr.format(summary.netCashflow),
                          valueColor: summary.netCashflow >= 0
                              ? AppColors.secondaryGreen
                              : AppColors.danger,
                        ),
                      ),
                      Expanded(
                        child: _ReportStatTile(
                          label: 'Savings Rate',
                          value:
                              '${summary.savingsRatePercent.toStringAsFixed(1)}%',
                          valueColor: theme.textTheme.titleLarge?.color,
                        ),
                      ),
                    ],
                  ),
                  if (creditCardRows.isNotEmpty ||
                      emiRows.isNotEmpty ||
                      summary.totalCreditSpend > 0 ||
                      summary.totalEmiSpend > 0) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _ReportStatTile(
                            label: 'Credit Card Spend',
                            value: inr.format(summary.totalCreditSpend),
                            valueColor: AppColors.purple,
                          ),
                        ),
                        Expanded(
                          child: _ReportStatTile(
                            label: 'EMI Installments',
                            value: inr.format(summary.totalEmiSpend),
                            valueColor: AppColors.amber,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            ),
            const SizedBox(height: 14),

            // Credit Cards Overview
            if (creditCardRows.isNotEmpty) ...[
              _buildCreditCardsReportCard(
                theme,
                custom,
                creditCardRows,
                inr,
              ),
              const SizedBox(height: 14),
            ],

            // EMI Plans Overview
            if (emiRows.isNotEmpty) ...[
              _buildEmiReportCard(
                theme,
                custom,
                emiRows,
                inr,
              ),
              const SizedBox(height: 14),
            ],

            // Category Breakdown Table Card
            if (summary.categoryBreakdown.isNotEmpty) ...[
              AnimatedEntrance(
                delay: const Duration(milliseconds: 240),
                child: Container(
                padding: const EdgeInsets.all(16),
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
                    Text('Category Allocation', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 12),
                    ...summary.categoryBreakdown.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final c = entry.value;
                      final visual = AppIcons.categoryVisual(c.categoryName);
                      final targetFraction =
                          (c.percentage / 100).clamp(0.0, 1.0);
                      final durationMs = 1100 + (idx.clamp(0, 6) * 120);

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey(
                            'rep_prog_${c.categoryName}_${_periodPreset.name}_${_selectedBankId}_${c.amount}',
                          ),
                          duration: Duration(milliseconds: durationMs),
                          curve: Curves.easeOutCubic,
                          tween: Tween<double>(begin: 0.0, end: 1.0),
                          builder: (context, t, _) {
                            return Column(
                              children: [
                                Row(
                                  children: [
                                    CategoryIconBadge(
                                      categoryName: c.categoryName,
                                      size: 32,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            c.categoryName,
                                            style: theme.textTheme.bodyLarge
                                                ?.copyWith(
                                                    fontWeight: FontWeight.w600),
                                          ),
                                          Text(
                                            '${c.count} txn${c.count == 1 ? '' : 's'}',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          inr.format(c.amount * t),
                                          style: theme.textTheme.bodyLarge
                                              ?.copyWith(
                                                  fontWeight: FontWeight.w700),
                                        ),
                                        Text(
                                          '${(c.percentage * t).toStringAsFixed(1)}%',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(5),
                                  child: LinearProgressIndicator(
                                    value: targetFraction * t,
                                    minHeight: 5.5,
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
              const SizedBox(height: 14),
            ],

            // Bank Summary (if multiple banks in report)
            if (summary.bankBreakdown.length > 1) ...[
              Container(
                padding: const EdgeInsets.all(16),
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
                    Text('Bank-wise Breakdown', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 12),
                    ...summary.bankBreakdown.map((b) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            BankBadge(bankName: b.bankName, size: 32),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    b.bankName,
                                    style: theme.textTheme.bodyLarge
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    'In: ${inr.format(b.inflow)} • Out: ${inr.format(b.outflow)}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              inr.format(b.net),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: b.net >= 0
                                    ? AppColors.secondaryGreen
                                    : AppColors.danger,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Ledger Preview
            Container(
              padding: const EdgeInsets.all(16),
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
                      Text('Ledger Preview', style: theme.textTheme.titleLarge),
                      if (filtered.length > 15)
                        Text(
                          'Showing 15 of ${filtered.length}',
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: Text(
                          'No transactions match the selected filters.',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    )
                  else
                    ...() {
                      final previewItems = filtered.take(15).toList();
                      return previewItems.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final tx = entry.value;
                        final showDivider =
                            previewItems.length > 1 && idx < previewItems.length - 1;

                        return Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: showDivider
                              ? BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                      color: (custom?.cardBorderColor ??
                                              Colors.grey)
                                          .withValues(alpha: 0.5),
                                      width: 0.6,
                                    ),
                                  ),
                                )
                              : null,
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tx.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodyLarge
                                          ?.copyWith(
                                              fontWeight: FontWeight.w600),
                                    ),
                                    Text(
                                      '${DateFormat('dd MMM yy').format(tx.timestamp)} • ${tx.categoryName} • ${appData.bankDisplayName(tx.bankId)}${(tx.creditCardName != null && tx.creditCardName!.isNotEmpty) ? ' • ${tx.creditCardName}' : ''}${(tx.emiPlanId != null && tx.emiPlanId!.isNotEmpty) ? ' • EMI' : ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${tx.isDeposit ? '+' : '-'}${inr.format(tx.amount)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: tx.isDeposit
                                      ? AppColors.secondaryGreen
                                      : (tx.isCreditExpense
                                          ? AppColors.purple
                                          : AppColors.danger),
                                ),
                              ),
                            ],
                          ),
                        );
                      });
                    }(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildCreditCardsReportCard(
    ThemeData theme,
    AppThemeExtension? custom,
    List<CreditCardReportRow> rows,
    NumberFormat inr,
  ) {
    final totalOutstanding =
        rows.fold<double>(0.0, (s, c) => s + c.outstanding);
    final totalPeriodSpend =
        rows.fold<double>(0.0, (s, c) => s + c.periodSpend);

    return AnimatedEntrance(
      delay: const Duration(milliseconds: 180),
      child: Container(
        padding: const EdgeInsets.all(16),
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
                Text('Credit Cards Summary', style: theme.textTheme.titleLarge),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.purple.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Due: ${inr.format(totalOutstanding)}',
                    style: const TextStyle(
                      color: AppColors.purple,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Period Card Spend: ${inr.format(totalPeriodSpend)}',
              style: theme.textTheme.bodySmall,
            ),
            const Divider(height: 20),
            ...rows.map((c) {
              final utilFrac = c.monthlyLimit > 0
                  ? (c.outstanding / c.monthlyLimit).clamp(0.0, 1.0)
                  : 0.0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: AppColors.purple.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: const Icon(
                            FeatherIcons.creditCard,
                            color: AppColors.purple,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${c.cardName} (${c.issuerName})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyLarge
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              Text(
                                'Due Day ${c.dueDay} • ${c.autoPayEnabled ? 'Auto-Pay' : 'Manual'} • Period: ${inr.format(c.periodSpend)}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              inr.format(c.outstanding),
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: c.outstanding > 0
                                    ? AppColors.purple
                                    : AppColors.secondaryGreen,
                              ),
                            ),
                            if (c.monthlyLimit > 0)
                              Text(
                                'of ${inr.format(c.monthlyLimit)}',
                                style: theme.textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ],
                    ),
                    if (c.monthlyLimit > 0) ...[
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: utilFrac,
                          minHeight: 5,
                          backgroundColor:
                              AppColors.purple.withValues(alpha: 0.12),
                          valueColor: const AlwaysStoppedAnimation(
                            AppColors.purple,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildEmiReportCard(
    ThemeData theme,
    AppThemeExtension? custom,
    List<EmiReportRow> rows,
    NumberFormat inr,
  ) {
    final activeMonthly = rows
        .where((e) => e.isActive && e.paidInstallments < e.tenureMonths)
        .fold<double>(0.0, (s, e) => s + e.monthlyAmount);
    final totalRemaining =
        rows.fold<double>(0.0, (s, e) => s + e.remainingAmount);

    return AnimatedEntrance(
      delay: const Duration(milliseconds: 210),
      child: Container(
        padding: const EdgeInsets.all(16),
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
                Text('EMI Plans Summary', style: theme.textTheme.titleLarge),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.amber.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${inr.format(activeMonthly)}/mo',
                    style: const TextStyle(
                      color: AppColors.amber,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Remaining EMI Liability: ${inr.format(totalRemaining)}',
              style: theme.textTheme.bodySmall,
            ),
            const Divider(height: 20),
            ...rows.map((e) {
              final progress = e.tenureMonths > 0
                  ? (e.paidInstallments / e.tenureMonths).clamp(0.0, 1.0)
                  : 0.0;
              final completed = e.paidInstallments >= e.tenureMonths;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: (completed
                                    ? AppColors.secondaryGreen
                                    : AppColors.amber)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            e.isCreditCardEmi
                                ? FeatherIcons.creditCard
                                : FeatherIcons.repeat,
                            color: completed
                                ? AppColors.secondaryGreen
                                : AppColors.amber,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyLarge
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              Text(
                                '${e.accountLabel} • ${e.paidInstallments}/${e.tenureMonths} paid • ${completed ? 'Completed' : (e.isActive ? 'Active' : 'Paused')}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${inr.format(e.monthlyAmount)}/mo',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Left: ${inr.format(e.remainingAmount)}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 5,
                        backgroundColor:
                            AppColors.amber.withValues(alpha: 0.14),
                        valueColor: AlwaysStoppedAnimation(
                          completed
                              ? AppColors.secondaryGreen
                              : AppColors.amber,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _ReportStatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _ReportStatTile({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.titleLarge?.copyWith(
            color: valueColor,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

