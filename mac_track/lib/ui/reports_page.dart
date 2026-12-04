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
  ) async {
    if (_isExportingPdf || transactions.isEmpty) {
      if (transactions.isEmpty) {
        showToast('No transactions in the selected report range.', isSuccess: false);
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
  ) async {
    if (_isExportingExcel || transactions.isEmpty) {
      if (transactions.isEmpty) {
        showToast('No transactions in the selected report range.', isSuccess: false);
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

    final range = _resolveRange();
    final periodLabel = _periodDisplayLabel(range);
    final bankLabel = _selectedBankId == AppConstants.allItem
        ? 'All Banks'
        : appData.bankDisplayName(_selectedBankId);

    final filtered = appData.expenses.where((tx) {
      if (_selectedBankId != AppConstants.allItem &&
          tx.bankId != _selectedBankId) {
        return false;
      }
      if (_selectedType != AppConstants.allItem &&
          tx.transactionType != _selectedType) {
        return false;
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

    final inr = NumberFormat.currency(
      locale: AppConstants.englishIndiaLocale,
      symbol: AppConstants.rupeesSymbol,
      decimalDigits: 0,
    );

    return Scaffold(
      appBar: const CommonAppBar(title: 'Financial Reports'),
      body: Container(
        decoration: AppTheme.getBackgroundDecoration(themeMode),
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
                    ],
                    onChanged: (v) => setState(() => _selectedType = v),
                  ),
                ),
              ],
            ),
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
                        : const Icon(Icons.picture_as_pdf_rounded, size: 19),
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
                        : const Icon(Icons.table_view_rounded, size: 19),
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
                ],
              ),
            ),
            ),
            const SizedBox(height: 14),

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
                                      '${DateFormat('dd MMM yy').format(tx.timestamp)} • ${tx.categoryName} • ${appData.bankDisplayName(tx.bankId)}',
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
                                      : AppColors.danger,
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

