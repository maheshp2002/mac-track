import 'package:feather_icons/feather_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/animated_chip.dart';
import 'package:mac_track/ui/components/animated_entrance.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/common_app_bar.dart';
import 'package:mac_track/ui/components/curved_toggle_button.dart';
import 'package:mac_track/ui/components/full_screen_modal.dart';
import 'package:mac_track/ui/components/list_card.dart';
import 'package:mac_track/ui/components/set_reminder.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/dialogues/add_bank.dart';
import 'package:mac_track/ui/dialogues/expense_details_dialog.dart';
import 'package:mac_track/ui/dialogues/manage_salary_dialog.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/calendar_range_picker_dialog.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:mac_track/ui/widgets/filter_container.dart';
import 'package:provider/provider.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  HomePageState createState() => HomePageState();
}

class HomePageState extends State<HomePage> {
  int _currentToggleIndex = 0; // 0 = This Month, 1 = Overall Balance
  bool _isFlipped = false;
  String? _selectedFilterType;

  bool _isSelectionMode = false;
  Set<String> _selectedExpenseIds = {};

  bool _isSearchMode = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  Set<String> _selectedCategories = {};
  DateTimeRange? _selectedDateRange;
  int? _selectedQuarter; // 1..4
  int _selectedQuarterYear = DateTime.now().year;

  DateTimeRange _quarterRange(int year, int quarter) {
    final startMonth = (quarter - 1) * 3 + 1;
    return DateTimeRange(
      start: DateTime(year, startMonth, 1),
      end: DateTime(year, startMonth + 3, 0, 23, 59, 59),
    );
  }

  String _quarterShortLabel(int quarter) {
    switch (quarter) {
      case 1:
        return 'Q1 (Jan-Mar)';
      case 2:
        return 'Q2 (Apr-Jun)';
      case 3:
        return 'Q3 (Jul-Sep)';
      default:
        return 'Q4 (Oct-Dec)';
    }
  }

  String _periodHeadingLabel(DateTime now) {
    if (_selectedQuarter != null) {
      return '${_quarterShortLabel(_selectedQuarter!)} • $_selectedQuarterYear';
    }
    if (_selectedDateRange == null) {
      return 'This Month';
    }
    final start = DateTime(
      _selectedDateRange!.start.year,
      _selectedDateRange!.start.month,
      _selectedDateRange!.start.day,
    );
    final end = DateTime(
      _selectedDateRange!.end.year,
      _selectedDateRange!.end.month,
      _selectedDateRange!.end.day,
    );

    final thisMonthStart = DateTime(now.year, now.month, 1);
    final thisMonthEnd = DateTime(now.year, now.month + 1, 0);
    if (start == thisMonthStart && end == thisMonthEnd) {
      return 'This Month';
    }

    final lastMonthStart = DateTime(now.year, now.month - 1, 1);
    final lastMonthEnd = DateTime(now.year, now.month, 0);
    if (start == lastMonthStart && end == lastMonthEnd) {
      return 'Last Month';
    }

    final singleMonthStart = DateTime(start.year, start.month, 1);
    final singleMonthEnd = DateTime(start.year, start.month + 1, 0);
    if (start == singleMonthStart && end == singleMonthEnd) {
      return DateFormat('MMMM yyyy').format(start);
    }

    return '${DateFormat('dd MMM').format(start)} - ${DateFormat('dd MMM yy').format(end)}';
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedExpenseIds.contains(id)) {
        _selectedExpenseIds.remove(id);
        if (_selectedExpenseIds.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedExpenseIds.add(id);
      }
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _isSelectionMode = false;
      _selectedExpenseIds.clear();
    });
  }

  Future<void> _deleteSelectedExpenses(AppDataProvider appData) async {
    if (_selectedExpenseIds.isEmpty) return;
    final count = _selectedExpenseIds.length;
    final theme = Theme.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => CommonDialog(
        title: 'Delete Transactions',
        isDestructive: true,
        primaryActionText: 'Delete',
        cancelText: 'Cancel',
        body: Text(
          'Delete $count selected transaction${count == 1 ? '' : 's'}? This cannot be undone.',
          style: theme.textTheme.bodyLarge,
        ),
        onPrimaryAction: () => Navigator.of(ctx).pop(true),
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await appData.deleteExpensesBatch(_selectedExpenseIds);
      showToast('$count transaction${count == 1 ? '' : 's'} deleted');
      _exitSelectionMode();
    } catch (_) {
      showToast('Failed to delete selected transactions.', isSuccess: false);
    }
  }

  Future<void> _onDeleteExpense(
    AppDataProvider appData,
    String expenseId,
  ) async {
    try {
      await appData.deleteExpense(expenseId);
      showToast('Transaction deleted');
    } catch (_) {
      showToast('Failed to delete transaction.', isSuccess: false);
    }
  }

  void _showAddBankDialog(AppDataProvider appData) async {
    await showDialog(
      context: context,
      builder: (_) => AddBankDialog(
        userBanks: appData.userBanks.map((b) => b.toLegacyMap()).toList(),
      ),
    );
  }

  void _showBankSelectionDialog(ThemeData theme, AppDataProvider appData) {
    final userBanks = appData.userBanks;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return CommonDialog(
          title: 'Switch Bank Account',
          cancelText: 'Close',
          body: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (userBanks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'No bank accounts added yet.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 260),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: userBanks.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, index) {
                        final bank = userBanks[index];
                        final isSelected = bank.bankId == appData.selectedBankId;
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                          leading: BankBadge(bankName: bank.name, size: 36),
                          title: Text(bank.name, style: theme.textTheme.bodyLarge),
                          subtitle: bank.isPrimary
                              ? const Text(
                                  'Primary',
                                  style: TextStyle(
                                    color: AppColors.secondaryGreen,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                )
                              : null,
                          trailing: isSelected
                              ? const Icon(
                                  FeatherIcons.check,
                                  color: AppColors.secondaryGreen,
                                )
                              : null,
                          onTap: () {
                            appData.selectBank(bank.bankId);
                            Navigator.of(dialogCtx).pop();
                          },
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(dialogCtx).pop();
                      _showAddBankDialog(appData);
                    },
                    icon: const Icon(FeatherIcons.plus, size: 18),
                    label: const Text('Add New Bank'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openAdvancedFilterDialog(AppDataProvider appData) {
    final theme = Theme.of(context);
    final tempCategories = Set<String>.from(_selectedCategories);
    DateTimeRange? tempRange = _selectedDateRange;
    int? tempQuarter = _selectedQuarter;
    int tempQuarterYear = _selectedQuarterYear;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final hasAnyFilter = tempCategories.isNotEmpty ||
                tempRange != null ||
                tempQuarter != null ||
                _selectedFilterType != null;
            return CommonDialog(
              title: 'Filter Transactions',
              primaryActionText: 'Apply',
              cancelText: 'Cancel',
              secondaryActionText: 'Clear All',
              onSecondaryAction: hasAnyFilter
                  ? () {
                      setState(() {
                        _selectedCategories.clear();
                        _selectedDateRange = null;
                        _selectedQuarter = null;
                        _selectedFilterType = null;
                      });
                      Navigator.pop(dialogCtx);
                    }
                  : null,
              onPrimaryAction: () {
                setState(() {
                  _selectedCategories = tempCategories;
                  _selectedDateRange = tempRange;
                  _selectedQuarter = tempQuarter;
                  _selectedQuarterYear = tempQuarterYear;
                });
                Navigator.pop(dialogCtx);
              },
              body: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Date Range', style: theme.textTheme.labelSmall),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final range = await showDialog<DateTimeRange>(
                                context: context,
                                builder: (_) => CalendarRangePickerDialog(
                                  initialRange: tempRange,
                                  firstDate: DateTime(2000, 1, 1),
                                  lastDate: DateTime(2050, 12, 31),
                                ),
                              );
                              if (range != null) {
                                setDialogState(() {
                                  tempRange = range;
                                  tempQuarter = null;
                                });
                              }
                            },
                            icon: const Icon(FeatherIcons.calendar, size: 18),
                            label: Text(
                              tempRange == null
                                  ? 'All Dates'
                                  : '${DateFormat('dd MMM yy').format(tempRange!.start)} - ${DateFormat('dd MMM yy').format(tempRange!.end)}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        if (tempRange != null)
                          IconButton(
                            icon: const Icon(FeatherIcons.x),
                            onPressed: () => setDialogState(() {
                              tempRange = null;
                              tempQuarter = null;
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Quarterly Filter', style: theme.textTheme.labelSmall),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              onTap: () => setDialogState(() {
                                tempQuarterYear--;
                                if (tempQuarter != null) {
                                  tempRange = _quarterRange(
                                    tempQuarterYear,
                                    tempQuarter!,
                                  );
                                }
                              }),
                              borderRadius: BorderRadius.circular(8),
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: Icon(FeatherIcons.chevronLeft, size: 18),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                '$tempQuarterYear',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: () => setDialogState(() {
                                if (tempQuarterYear < 2050) {
                                  tempQuarterYear++;
                                  if (tempQuarter != null) {
                                    tempRange = _quarterRange(
                                      tempQuarterYear,
                                      tempQuarter!,
                                    );
                                  }
                                }
                              }),
                              borderRadius: BorderRadius.circular(8),
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: Icon(FeatherIcons.chevronRight, size: 18),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [1, 2, 3, 4].map((q) {
                        final isSelected = tempQuarter == q;
                        return AppAnimatedChip(
                          label: _quarterShortLabel(q),
                          selected: isSelected,
                          onTap: () {
                            setDialogState(() {
                              if (isSelected) {
                                tempQuarter = null;
                                tempRange = null;
                              } else {
                                tempQuarter = q;
                                tempRange = _quarterRange(tempQuarterYear, q);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Text('Categories', style: theme.textTheme.labelSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: appData.categoryNames.map((catName) {
                        final isSelected = tempCategories.contains(catName);
                        return AppAnimatedChip(
                          label: catName,
                          selected: isSelected,
                          onTap: () {
                            setDialogState(() {
                              if (isSelected) {
                                tempCategories.remove(catName);
                              } else {
                                tempCategories.add(catName);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _formatCompactIndian(double amount) {
    final absAmount = amount.abs();
    final sign = amount < 0 ? '-' : '';
    if (absAmount >= 10000000) {
      return '$sign${(absAmount / 10000000).toStringAsFixed(1)}Cr';
    } else if (absAmount >= 100000) {
      return '$sign${(absAmount / 100000).toStringAsFixed(1)}L';
    } else if (absAmount >= 1000) {
      return '$sign${(absAmount / 1000).toStringAsFixed(1)}k';
    }
    return amount.toStringAsFixed(0);
  }

  Widget _buildAccountCard(
    ThemeData theme,
    AppDataProvider appData, {
    required String frontLabel,
    required String frontAmount,
    required String backLabel,
    required String backAmount,
    required String secondaryMetric,
  }) {
    final selectedBank = appData.selectedBank;
    final bankDisplayName = selectedBank?.name ?? 'Add Bank Account';

    Widget buildHeader() {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          InkWell(
            onTap: () => appData.userBanks.isEmpty
                ? _showAddBankDialog(appData)
                : _showBankSelectionDialog(theme, appData),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BankBadge(
                    bankName: bankDisplayName,
                    size: 24,
                    onDarkSurface: true,
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 165),
                    child: Text(
                      bankDisplayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    FeatherIcons.chevronDown,
                    color: Colors.white70,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            icon: SvgPicture.asset(
              'assets/icons/wallet.svg',
              width: 20,
              height: 20,
              colorFilter: ColorFilter.mode(
                selectedBank != null
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.35),
                BlendMode.srcIn,
              ),
            ),
            tooltip: selectedBank != null ? 'Manage Salary' : 'Add a bank first',
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(
                alpha: selectedBank != null ? 0.12 : 0.06,
              ),
              disabledBackgroundColor: Colors.white.withValues(alpha: 0.06),
            ),
            onPressed: selectedBank != null
                ? () {
                    showDialog(
                      context: context,
                      builder: (_) => ManageSalaryDialog(
                        email: appData.userEmail,
                        isTransactionMode: _currentToggleIndex == 0,
                        selectedBankId: selectedBank.bankId,
                      ),
                    );
                  }
                : null,
          ),
        ],
      );
    }

    return GestureDetector(
      onTap: () => setState(() => _isFlipped = !_isFlipped),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 580),
        switchInCurve: Curves.easeInOutCubic,
        switchOutCurve: Curves.easeInOutCubic,
        transitionBuilder: (child, animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.06),
                end: Offset.zero,
              ).animate(animation),
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.94, end: 1.0).animate(animation),
                child: child,
              ),
            ),
          );
        },
        child: TweenAnimationBuilder<double>(
          key: ValueKey('card_${_currentToggleIndex}_${selectedBank?.bankId ?? 'none'}'),
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeInOutCubic,
          tween: Tween<double>(begin: 0, end: _isFlipped ? 1 : 0),
          builder: (context, value, _) {
            final angle = value * 3.1416;
            final isBack = angle > 1.5708;

            return Transform(
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.001)
                ..rotateY(angle),
              alignment: Alignment.center,
              child: Container(
                width: double.infinity,
                height: 164,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    colors: _currentToggleIndex == 0
                        ? const [Color(0xFF0F172A), Color(0xFF1E293B)]
                        : const [Color(0xFF064E3B), Color(0xFF047857)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: isBack
                    ? Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.rotationY(3.1416),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            buildHeader(),
                            const Spacer(),
                            Text(
                              backLabel,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  backAmount,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const Text(
                                  'Tap to flip',
                                  style: TextStyle(
                                    color: Colors.white54,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          buildHeader(),
                          const Spacer(),
                          Text(
                            frontLabel,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                frontAmount,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              Text(
                                secondaryMetric,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeManager = Provider.of<ThemeManager>(context);
    final themeMode = themeManager.themeMode;
    final theme = Theme.of(context);
    final appData = context.watch<AppDataProvider>();

    final now = DateTime.now();
    final selectedBankId = appData.selectedBankId;

    // Single pass aggregation & filtering for selected bank
    double totalDeposits = 0;
    double totalOutflows = 0;
    double monthInflows = 0;
    double monthOutflows = 0;

    final bankExpenses = <ExpenseItem>[];
    for (final item in appData.expenses) {
      if (selectedBankId != null && item.bankId != selectedBankId) continue;
      bankExpenses.add(item);

      final isThisMonth =
          item.timestamp.month == now.month && item.timestamp.year == now.year;

      if (item.isDeposit) {
        totalDeposits += item.amount;
        if (isThisMonth) monthInflows += item.amount;
      } else if (!item.isCreditExpense) {
        totalOutflows += item.amount;
        if (isThisMonth) monthOutflows += item.amount;
      }
    }

    final filteredExpenses = bankExpenses.where((item) {
      if (_selectedDateRange == null) {
        if (item.timestamp.month != now.month ||
            item.timestamp.year != now.year) {
          return false;
        }
      }

      if (_selectedFilterType != null &&
          item.transactionType != _selectedFilterType) {
        return false;
      }

      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchesTitle = item.title.toLowerCase().contains(q);
        final matchesCat = item.categoryName.toLowerCase().contains(q);
        final matchesAmt = item.amount.toString().contains(q);
        if (!matchesTitle && !matchesCat && !matchesAmt) return false;
      }

      if (_selectedCategories.isNotEmpty &&
          !_selectedCategories.contains(item.categoryName)) {
        return false;
      }

      if (_selectedDateRange != null) {
        final start = DateTime(
          _selectedDateRange!.start.year,
          _selectedDateRange!.start.month,
          _selectedDateRange!.start.day,
        );
        final end = DateTime(
          _selectedDateRange!.end.year,
          _selectedDateRange!.end.month,
          _selectedDateRange!.end.day,
          23,
          59,
          59,
        );
        if (item.timestamp.isBefore(start) || item.timestamp.isAfter(end)) {
          return false;
        }
      }

      return true;
    }).toList();

    final inr = NumberFormat.currency(
      locale: AppConstants.englishIndiaLocale,
      symbol: AppConstants.rupeesSymbol,
      decimalDigits: 0,
    );

    final totalBalance = totalDeposits - totalOutflows;
    final frontLabel =
        _currentToggleIndex == 0 ? 'Monthly Expense' : 'Total Balance';
    final frontAmount = _currentToggleIndex == 0
        ? inr.format(monthOutflows)
        : inr.format(totalBalance);
    final backLabel =
        _currentToggleIndex == 0 ? 'Monthly Income' : 'Total Outflow';
    final backAmount = _currentToggleIndex == 0
        ? inr.format(monthInflows)
        : inr.format(totalOutflows);
    final secondaryMetric = _currentToggleIndex == 0
        ? 'In: ${inr.format(monthInflows)}'
        : 'In: ${inr.format(totalDeposits)}';

    final hasAnyClearableFilter = _selectedCategories.isNotEmpty ||
        _selectedDateRange != null ||
        _selectedQuarter != null ||
        _selectedFilterType != null ||
        _searchQuery.isNotEmpty ||
        _isSearchMode;

    return Scaffold(
      extendBody: true,
      appBar: CommonAppBar(
        title: "MacTrack",
        isSelectionMode: _isSelectionMode,
        selectedCount: _selectedExpenseIds.length,
        totalCount: filteredExpenses.length,
        isSearchActive: _isSearchMode,
        onSearch: () {
          setState(() {
            _isSearchMode = !_isSearchMode;
            if (!_isSearchMode) {
              _searchController.clear();
              _searchQuery = '';
            }
          });
        },
        onAdvancedFilterDialog: () => _openAdvancedFilterDialog(appData),
        hasActiveFilters: hasAnyClearableFilter,
        onClearAllFilters: () {
          setState(() {
            _selectedCategories.clear();
            _selectedDateRange = null;
            _selectedQuarter = null;
            _selectedFilterType = null;
            _searchController.clear();
            _searchQuery = '';
            _isSearchMode = false;
          });
          showToast('All filters cleared');
        },
        onExitSelection: _exitSelectionMode,
        onToggleSelectAll: () {
          setState(() {
            if (_selectedExpenseIds.length == filteredExpenses.length) {
              _selectedExpenseIds.clear();
            } else {
              _selectedExpenseIds =
                  filteredExpenses.map((e) => e.id).toSet();
            }
          });
        },
        onDeleteSelected: () => _deleteSelectedExpenses(appData),
      ),
      body: Container(
        decoration: AppTheme.getBackgroundDecoration(themeMode, context),
        child: Column(
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              child: _isSearchMode
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: TextField(
                        controller: _searchController,
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: 'Search merchant, category, amount...',
                          prefixIcon: const Icon(FeatherIcons.search),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(FeatherIcons.x),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onChanged: (val) =>
                            setState(() => _searchQuery = val.trim()),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Column(
                children: [
                  AnimatedEntrance(
                    delay: const Duration(milliseconds: 60),
                    child: CurvedToggleButton(
                      selectedIndex: _currentToggleIndex,
                      labels: const [
                        AppConstants.transaction,
                        AppConstants.balance,
                      ],
                      onChanged: (index) {
                        setState(() {
                          _currentToggleIndex = index;
                          _isFlipped = false;
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  AnimatedEntrance(
                    delay: const Duration(milliseconds: 140),
                    child: _buildAccountCard(
                      theme,
                      appData,
                      frontLabel: frontLabel,
                      frontAmount: frontAmount,
                      backLabel: backLabel,
                      backAmount: backAmount,
                      secondaryMetric: secondaryMetric,
                    ),
                  ),
                  if (appData.userBanks.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    AnimatedEntrance(
                      delay: const Duration(milliseconds: 220),
                      child: LayoutBuilder(
                      builder: (context, constraints) {
                        final containerWidth = (constraints.maxWidth - 24) / 4;
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            SizedBox(
                              width: containerWidth,
                              child: FilterContainer(
                                icon: FeatherIcons.arrowDownLeft,
                                text: AppConstants.transactionTypeDeposit,
                                color: _selectedFilterType ==
                                            AppConstants.transactionTypeDeposit ||
                                        _selectedFilterType == null
                                    ? const Color(0xFF059669)
                                    : const Color(0xFF6B7280),
                                onTap: () {
                                  setState(() {
                                    _selectedFilterType = _selectedFilterType ==
                                            AppConstants.transactionTypeDeposit
                                        ? null
                                        : AppConstants.transactionTypeDeposit;
                                  });
                                },
                              ),
                            ),
                            SizedBox(
                              width: containerWidth,
                              child: FilterContainer(
                                icon: FeatherIcons.arrowUpRight,
                                text: AppConstants.transactionTypeWithdraw,
                                color: _selectedFilterType ==
                                            AppConstants.transactionTypeWithdraw ||
                                        _selectedFilterType == null
                                    ? const Color(0xFF1E293B)
                                    : const Color(0xFF6B7280),
                                onTap: () {
                                  setState(() {
                                    _selectedFilterType = _selectedFilterType ==
                                            AppConstants.transactionTypeWithdraw
                                        ? null
                                        : AppConstants.transactionTypeWithdraw;
                                  });
                                },
                              ),
                            ),
                            SizedBox(
                              width: containerWidth,
                              child: FilterContainer(
                                icon: FeatherIcons.creditCard,
                                text: 'Credit',
                                color: _selectedFilterType ==
                                            AppConstants.transactionTypeCreditExpense ||
                                        _selectedFilterType == null
                                    ? AppColors.purple
                                    : const Color(0xFF6B7280),
                                onTap: () {
                                  setState(() {
                                    _selectedFilterType = _selectedFilterType ==
                                            AppConstants.transactionTypeCreditExpense
                                        ? null
                                        : AppConstants.transactionTypeCreditExpense;
                                  });
                                },
                              ),
                            ),
                            SizedBox(
                              width: containerWidth,
                              child: FilterContainer(
                                icon: FeatherIcons.repeat,
                                text: AppConstants.transactionTypeTransfer,
                                color: _selectedFilterType ==
                                            AppConstants.transactionTypeTransfer ||
                                        _selectedFilterType == null
                                    ? const Color(0xFF0284C7)
                                    : const Color(0xFF6B7280),
                                onTap: () {
                                  setState(() {
                                    _selectedFilterType = _selectedFilterType ==
                                            AppConstants.transactionTypeTransfer
                                        ? null
                                        : AppConstants.transactionTypeTransfer;
                                  });
                                },
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _periodHeadingLabel(now),
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${filteredExpenses.length} txn${filteredExpenses.length == 1 ? '' : 's'}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: appData.isLoadingExpenses && appData.expenses.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.secondaryGreen,
                      ),
                    )
                  : appData.userBanks.isEmpty
                      ? Align(
                          alignment: Alignment.topCenter,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(24, 14, 24, 120),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  FeatherIcons.briefcase,
                                  size: 40,
                                  color: AppColors.secondaryGreen,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Add a bank account to start tracking',
                                  style: theme.textTheme.titleLarge,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 14),
                                ElevatedButton.icon(
                                  onPressed: () => _showAddBankDialog(appData),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.secondaryGreen,
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(FeatherIcons.plus),
                                  label: const Text('Add Bank Account'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : filteredExpenses.isEmpty
                          ? Center(
                              child: Text(
                                _selectedDateRange == null
                                    ? 'No transactions this month.\nTap + to add or import a statement.'
                                    : 'No matching transactions found.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium,
                              ),
                            )
                          : ListView.builder(
                              physics: const BouncingScrollPhysics(
                                parent: AlwaysScrollableScrollPhysics(),
                              ),
                              padding: const EdgeInsets.only(bottom: 110, top: 4),
                              itemCount: filteredExpenses.length,
                              itemBuilder: (context, index) {
                                final item = filteredExpenses[index];
                                final isSelected =
                                    _selectedExpenseIds.contains(item.id);
                                final amountColor = item.isDeposit
                                    ? AppColors.secondaryGreen
                                    : item.isCreditExpense
                                        ? AppColors.purple
                                        : theme.textTheme.headlineLarge?.color;

                                return ScrollRevealItem(
                                  key: ValueKey('reveal_${item.id}'),
                                  index: index,
                                  child: GestureDetector(
                                  onLongPress: () {
                                    setState(() {
                                      _isSelectionMode = true;
                                      _selectedExpenseIds.add(item.id);
                                    });
                                  },
                                  onTap: () {
                                    if (_isSelectionMode) {
                                      _toggleSelection(item.id);
                                      return;
                                    }
                                    showDialog(
                                      context: context,
                                      builder: (_) => ExpenseDetailsDialog(
                                        email: appData.userEmail,
                                        selectedExpenseId: item.id,
                                      ),
                                    );
                                  },
                                  child: Slidable(
                                    key: ValueKey(item.id),
                                    enabled: !_isSelectionMode,
                                    endActionPane: ActionPane(
                                      motion: const DrawerMotion(),
                                      extentRatio: 0.42,
                                      children: [
                                        SlidableAction(
                                          onPressed: (_) {
                                            openFullScreenModal(
                                              context,
                                              item.id,
                                              item.raw,
                                            );
                                          },
                                          backgroundColor: AppColors.linkColor,
                                          foregroundColor: Colors.white,
                                          icon: FeatherIcons.edit2,
                                        ),
                                        SlidableAction(
                                          onPressed: (_) {
                                            showDialog(
                                              context: context,
                                              builder: (ctx) => CommonDialog(
                                                title: 'Delete Transaction',
                                                isDestructive: true,
                                                body: Text(
                                                  'Delete "${item.title}"?',
                                                  style:
                                                      theme.textTheme.bodyLarge,
                                                ),
                                                primaryActionText: 'Delete',
                                                onPrimaryAction: () {
                                                  Navigator.pop(ctx);
                                                  _onDeleteExpense(
                                                    appData,
                                                    item.id,
                                                  );
                                                },
                                              ),
                                            );
                                          },
                                          backgroundColor: AppColors.danger,
                                          foregroundColor: Colors.white,
                                          icon: FeatherIcons.trash2,
                                        ),
                                        SlidableAction(
                                          onPressed: (_) {
                                            final existing = appData
                                                .reminderForExpense(item.id);
                                            showDialog(
                                              context: context,
                                              builder: (_) => SetReminderDialog(
                                                documentId: item.id,
                                                reminderName: item.title,
                                                existingReminder: existing,
                                              ),
                                            );
                                          },
                                          backgroundColor: appData
                                                      .reminderForExpense(
                                                          item.id) !=
                                                  null
                                              ? AppColors.secondaryGreen
                                              : AppColors.amber,
                                          foregroundColor: Colors.white,
                                          icon: FeatherIcons.clock,
                                        ),
                                      ],
                                    ),
                                    child: ListCard(
                                      isSelected: isSelected,
                                      image: _isSelectionMode
                                          ? Checkbox(
                                              value: isSelected,
                                              activeColor:
                                                  AppColors.secondaryGreen,
                                              onChanged: (_) =>
                                                  _toggleSelection(item.id),
                                            )
                                          : CategoryIconBadge(
                                              categoryName: item.categoryName,
                                              size: 42,
                                            ),
                                      title: item.title,
                                      subTitle: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            item.isDeposit
                                                ? FeatherIcons.arrowDownLeft
                                                : item.isCreditExpense
                                                    ? FeatherIcons.creditCard
                                                    : item.isTransfer
                                                        ? FeatherIcons.repeat
                                                        : FeatherIcons.arrowUpRight,
                                            size: 13,
                                            color: item.isDeposit
                                                ? AppColors.secondaryGreen
                                                : item.isCreditExpense
                                                    ? AppColors.purple
                                                    : item.isTransfer
                                                        ? AppColors.secondary
                                                        : AppColors.danger,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            item.categoryName,
                                            style: theme.textTheme.bodySmall,
                                          ),
                                          if (appData.reminderForExpense(item.id)
                                              case final rem?
                                              when rem.isActive &&
                                                  !rem.isExpiredAt(
                                                      DateTime.now())) ...[
                                            const SizedBox(width: 6),
                                            const Icon(
                                              FeatherIcons.bell,
                                              size: 13,
                                              color: AppColors.secondaryGreen,
                                            ),
                                          ],
                                          if (item.isCreditExpense) ...[
                                            const SizedBox(width: 6),
                                            ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                maxWidth: 110,
                                              ),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 1.5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: AppColors.purple
                                                      .withValues(alpha: 0.14),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  item.creditCardName
                                                              ?.isNotEmpty ==
                                                          true
                                                      ? item.creditCardName!
                                                      : 'Credit Card',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppColors.purple,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      suffix: Text(
                                        '${item.isDeposit ? '+' : '-'}₹${_formatCompactIndian(item.amount)}',
                                        style: theme.textTheme.headlineLarge
                                            ?.copyWith(color: amountColor),
                                      ),
                                      footer: Text(
                                        '• ${DateFormat('dd MMM yy').format(item.timestamp)}',
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ),
                                  ),
                                  ),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
