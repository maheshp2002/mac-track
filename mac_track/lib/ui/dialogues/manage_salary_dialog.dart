import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/salary_schedule.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/curved_toggle_button.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/app_dropdown_field.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:provider/provider.dart';

class ManageSalaryDialog extends StatefulWidget {
  final String email;
  final String selectedBankId;
  final bool isTransactionMode;

  const ManageSalaryDialog({
    super.key,
    required this.email,
    required this.isTransactionMode,
    required this.selectedBankId,
  });

  @override
  ManageSalaryDialogState createState() => ManageSalaryDialogState();
}

class ManageSalaryDialogState extends State<ManageSalaryDialog> {
  int _tabIndex = 0; // 0 = Schedules, 1 = History
  final Set<String> _busyIds = {};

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

  String _formatTime(int hour, int minute) {
    final dt = DateTime(2026, 1, 1, hour, minute);
    return DateFormat('hh:mm a').format(dt);
  }

  Future<void> _openSalaryEditor({SalarySchedule? existing}) async {
    final appData = context.read<AppDataProvider>();
    await showDialog(
      context: context,
      builder: (_) => _SalaryEditorDialog(
        existing: existing,
        defaultBankId: widget.selectedBankId,
        hasActiveSalary: appData.activeSalary != null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final appData = context.watch<AppDataProvider>();
    final now = DateTime.now();

    final schedules = appData.salaries
        .where((s) => s.bankId == widget.selectedBankId)
        .toList();
    final selectedBankName = appData.bankDisplayName(widget.selectedBankId);
    final salaryEntries = appData.expenses.where((entry) {
      if (entry.bankId != widget.selectedBankId) return false;
      if (!entry.isSalary) return false;
      if (widget.isTransactionMode) {
        return entry.timestamp.month == now.month &&
            entry.timestamp.year == now.year;
      }
      return true;
    }).toList();

    final inr = NumberFormat.currency(
      locale: AppConstants.englishIndiaLocale,
      symbol: AppConstants.rupeesSymbol,
      decimalDigits: 0,
    );

    return CommonDialog(
      title: 'Manage Salary',
      showCloseButton: true,
      cancelText: 'Close',
      primaryActionText: '+ Add Salary',
      onPrimaryAction: () => _openSalaryEditor(),
      body: SizedBox(
        width: double.maxFinite,
        height: 380,
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: custom?.chipBackgroundColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: custom?.cardBorderColor ?? Colors.grey,
                    width: 0.7,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BankBadge(bankName: selectedBankName, size: 20),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        selectedBankName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            CurvedToggleButton(
              selectedIndex: _tabIndex,
              labels: [
                'Schedules (${schedules.length})',
                'History (${salaryEntries.length})',
              ],
              onChanged: (i) => setState(() => _tabIndex = i),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 380),
                child: _tabIndex == 0
                    ? _buildSchedulesList(
                        theme, custom, appData, schedules, inr, now)
                    : _buildHistoryList(theme, appData, salaryEntries, inr),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSchedulesList(
    ThemeData theme,
    AppThemeExtension? custom,
    AppDataProvider appData,
    List<SalarySchedule> schedules,
    NumberFormat inr,
    DateTime now,
  ) {
    if (schedules.isEmpty) {
      return Center(
        key: const ValueKey('empty_schedules'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.event_repeat_rounded,
                size: 40,
                color: AppColors.secondaryGreen,
              ),
              const SizedBox(height: 10),
              Text(
                'No monthly salary configured for ${appData.bankDisplayName(widget.selectedBankId)}',
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Add one or more salary profiles with a day & time. Only one active salary auto-deposits every month.',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final currentMonthKey = SalarySchedule.monthKey(now);

    return ListView.separated(
      key: const ValueKey('schedules_list'),
      itemCount: schedules.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final s = schedules[index];
        final isBusy = _busyIds.contains(s.id);
        final creditedThisMonth = s.lastCreditedMonth == currentMonthKey;
        final nextDate = s.nextOccurrence(now);

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: custom?.chipBackgroundColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: s.isActive
                  ? AppColors.secondaryGreen.withValues(alpha: 0.7)
                  : (custom?.cardBorderColor ?? Colors.grey),
              width: s.isActive ? 1.3 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  BankBadge(
                    bankName: appData.bankDisplayName(s.bankId),
                    size: 32,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${inr.format(s.amount)} • ${appData.bankDisplayName(s.bankId)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.secondaryGreen,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: s.isActive,
                    activeThumbColor: AppColors.secondaryGreen,
                    onChanged: isBusy
                        ? null
                        : (val) async {
                            if (!val) {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => CommonDialog(
                                  title: 'Pause Salary Schedule',
                                  isDestructive: true,
                                  primaryActionText: 'Pause',
                                  cancelText: 'Cancel',
                                  body: Text(
                                    'Pause "${s.title}"? Monthly salary auto-deposits will stop until resumed.',
                                    style: theme.textTheme.bodyLarge,
                                  ),
                                  onPrimaryAction: () =>
                                      Navigator.of(ctx).pop(true),
                                ),
                              );
                              if (confirmed != true || !mounted) return;
                            }
                            setState(() => _busyIds.add(s.id));
                            try {
                              await appData.setSalaryActive(s.id, val);
                              showToast(
                                val
                                    ? '${s.title} is now active'
                                    : '${s.title} paused',
                              );
                            } catch (_) {
                              showToast('Failed to update status',
                                  isSuccess: false);
                            } finally {
                              if (mounted) {
                                setState(() => _busyIds.remove(s.id));
                              }
                            }
                          },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.schedule_rounded, size: 14),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'Every ${_ordinal(s.dayOfMonth)} at ${_formatTime(s.hour, s.minute)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: (s.isActive
                              ? AppColors.secondaryGreen
                              : Colors.grey)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      s.isActive
                          ? (creditedThisMonth
                              ? 'Credited (${DateFormat('MMM').format(now)})'
                              : 'Next: ${DateFormat('dd MMM').format(nextDate)}')
                          : 'Inactive',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: s.isActive
                            ? AppColors.secondaryGreen
                            : custom?.mutedTextColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (!creditedThisMonth)
                    TextButton.icon(
                      onPressed: isBusy
                          ? null
                          : () async {
                              setState(() => _busyIds.add(s.id));
                              try {
                                await appData.creditSalaryManuallyNow(s);
                                showToast(
                                  'Deposited ${inr.format(s.amount)} to ${appData.bankDisplayName(s.bankId)}',
                                );
                              } catch (_) {
                                showToast('Deposit failed', isSuccess: false);
                              } finally {
                                if (mounted) {
                                  setState(() => _busyIds.remove(s.id));
                                }
                              }
                            },
                      icon: const Icon(Icons.bolt_rounded, size: 16),
                      label: const Text('Credit Now'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: AppColors.secondaryGreen,
                      ),
                    ),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 19),
                    tooltip: 'Edit',
                    visualDensity: VisualDensity.compact,
                    onPressed:
                        isBusy ? null : () => _openSalaryEditor(existing: s),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: AppColors.danger,
                    ),
                    tooltip: 'Delete',
                    visualDensity: VisualDensity.compact,
                    onPressed: isBusy
                        ? null
                        : () {
                            showDialog(
                              context: context,
                              builder: (ctx) => CommonDialog(
                                title: 'Delete Salary Profile',
                                isDestructive: true,
                                body: Text(
                                  'Delete "${s.title}" schedule? Past credited deposits will stay in your history.',
                                  style: theme.textTheme.bodyLarge,
                                ),
                                primaryActionText: 'Delete',
                                cancelText: 'Cancel',
                                onPrimaryAction: () async {
                                  Navigator.pop(ctx);
                                  setState(() => _busyIds.add(s.id));
                                  try {
                                    await appData.deleteSalarySchedule(s.id);
                                    showToast('Salary schedule deleted');
                                  } catch (_) {
                                    showToast('Delete failed',
                                        isSuccess: false);
                                  } finally {
                                    if (mounted) {
                                      setState(() => _busyIds.remove(s.id));
                                    }
                                  }
                                },
                              ),
                            );
                          },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHistoryList(
    ThemeData theme,
    AppDataProvider appData,
    List<dynamic> salaryEntries,
    NumberFormat inr,
  ) {
    if (salaryEntries.isEmpty) {
      return Center(
        key: const ValueKey('empty_history'),
        child: Text(
          widget.isTransactionMode
              ? "No salary credited this month."
              : "No salary records found.",
          style: theme.textTheme.bodyMedium,
        ),
      );
    }

    return ListView.separated(
      key: const ValueKey('history_list'),
      itemCount: salaryEntries.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final entry = salaryEntries[index];
        final formattedDate =
            DateFormat('MMM dd, yyyy • hh:mm a').format(entry.timestamp);
        final isDeleting = _busyIds.contains(entry.id);

        return ListTile(
          key: ValueKey(entry.id),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          leading: const CategoryIconBadge(
            categoryName: AppConstants.salaryCategory,
            size: 36,
          ),
          title: Text(
            inr.format(entry.amount),
            style: theme.textTheme.titleLarge?.copyWith(
              color: AppColors.secondaryGreen,
            ),
          ),
          subtitle: Text(
            '${entry.title} • $formattedDate',
            style: theme.textTheme.bodySmall,
          ),
          trailing: isDeleting
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.danger,
                  ),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => CommonDialog(
                        title: 'Delete Salary Entry',
                        isDestructive: true,
                        body: Text(
                          'Are you sure you want to delete this salary deposit?',
                          style: theme.textTheme.bodyLarge,
                        ),
                        primaryActionText: 'Delete',
                        cancelText: 'Cancel',
                        onPrimaryAction: () async {
                          Navigator.of(ctx).pop();
                          setState(() => _busyIds.add(entry.id));
                          try {
                            await appData.deleteExpense(entry.id);
                            showToast('Salary entry deleted');
                          } catch (_) {
                            showToast('Delete failed!', isSuccess: false);
                          } finally {
                            if (mounted) {
                              setState(() => _busyIds.remove(entry.id));
                            }
                          }
                        },
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

class _SalaryEditorDialog extends StatefulWidget {
  final SalarySchedule? existing;
  final String defaultBankId;
  final bool hasActiveSalary;

  const _SalaryEditorDialog({
    required this.existing,
    required this.defaultBankId,
    required this.hasActiveSalary,
  });

  @override
  State<_SalaryEditorDialog> createState() => _SalaryEditorDialogState();
}

class _SalaryEditorDialogState extends State<_SalaryEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _amountController;
  late String _bankId;
  late int _dayOfMonth;
  late TimeOfDay _timeOfDay;
  late bool _isActive;
  bool _creditThisMonthIfPassed = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleController = TextEditingController(
      text: e?.title ?? 'Monthly Salary',
    );
    _amountController = TextEditingController(
      text: e != null ? e.amount.toStringAsFixed(0) : '',
    );
    _bankId = e?.bankId ?? widget.defaultBankId;
    _dayOfMonth = e?.dayOfMonth ?? 1;
    _timeOfDay = TimeOfDay(
      hour: e?.hour ?? 9,
      minute: e?.minute ?? 0,
    );
    _isActive = e?.isActive ?? !widget.hasActiveSalary;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  bool get _hasThisMonthSchedulePassed {
    final now = DateTime.now();
    final temp = SalarySchedule(
      id: widget.existing?.id ?? 'temp',
      title: '',
      amount: 1,
      bankId: _bankId,
      dayOfMonth: _dayOfMonth,
      hour: _timeOfDay.hour,
      minute: _timeOfDay.minute,
      isActive: true,
      lastCreditedMonth: widget.existing?.lastCreditedMonth,
      createdAt: now,
      updatedAt: now,
    );
    return temp.isDueAt(now);
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      showToast('Enter a valid salary amount', isSuccess: false);
      return;
    }

    setState(() => _isSaving = true);
    try {
      final now = DateTime.now();
      final e = widget.existing;
      final schedule = SalarySchedule(
        id: e?.id ?? 'sal_${now.microsecondsSinceEpoch}',
        title: _titleController.text.trim(),
        amount: amount,
        bankId: _bankId,
        dayOfMonth: _dayOfMonth,
        hour: _timeOfDay.hour,
        minute: _timeOfDay.minute,
        isActive: _isActive,
        lastCreditedMonth: e?.lastCreditedMonth,
        createdAt: e?.createdAt ?? now,
        updatedAt: now,
      );

      await context.read<AppDataProvider>().saveSalarySchedule(
            schedule,
            creditImmediatelyIfDue: _isActive && _creditThisMonthIfPassed,
          );

      if (!mounted) return;
      showToast(e != null ? 'Salary updated' : 'Salary added');
      Navigator.pop(context);
    } catch (_) {
      showToast('Failed to save salary schedule', isSuccess: false);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appData = context.watch<AppDataProvider>();
    final banks = appData.userBanks;

    final validBankIds = banks.map((b) => b.bankId).toSet();
    if (!validBankIds.contains(_bankId) && banks.isNotEmpty) {
      _bankId = banks.first.bankId;
    }

    final showCatchupOption = _isActive && _hasThisMonthSchedulePassed;

    return CommonDialog(
      title: widget.existing != null ? 'Edit Salary' : 'Add Salary',
      primaryActionText: _isSaving ? 'Saving...' : 'Save',
      cancelText: 'Cancel',
      onPrimaryAction: _isSaving ? null : _save,
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _titleController,
                maxLength: 30,
                decoration: const InputDecoration(
                  labelText: 'Salary Label',
                  counterText: '',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Enter a salary label'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Monthly Amount',
                  prefixText: '₹ ',
                ),
                validator: (v) {
                  final n = num.tryParse((v ?? '').trim());
                  if (n == null || n <= 0) return 'Enter a valid amount';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              if (banks.isNotEmpty)
                AppDropdownField<String>(
                  label: 'Deposit Bank Account',
                  value: _bankId,
                  items: banks
                      .map((b) => AppDropdownItem<String>(
                            value: b.bankId,
                            label: b.name,
                            leading: BankBadge(bankName: b.name, size: 22),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _bankId = v),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: AppDropdownField<int>(
                      label: 'Day of Month',
                      value: _dayOfMonth,
                      items: List.generate(31, (i) {
                        final day = i + 1;
                        return AppDropdownItem<int>(
                          value: day,
                          label: day >= 29 ? 'Day $day (month end)' : 'Day $day',
                        );
                      }),
                      onChanged: (v) => setState(() => _dayOfMonth = v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _timeOfDay,
                        );
                        if (picked != null && mounted) {
                          setState(() => _timeOfDay = picked);
                        }
                      },
                      icon: const Icon(Icons.access_time_rounded, size: 18),
                      label: Text(_timeOfDay.format(context)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppColors.secondaryGreen,
                title: Text(
                  'Active (Auto-deposit)',
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Only one salary can be active at a time. Automatically credits as Deposit every month.',
                  style: theme.textTheme.bodySmall,
                ),
                value: _isActive,
                onChanged: (v) => setState(() => _isActive = v),
              ),
              if (showCatchupOption)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: AppColors.secondaryGreen,
                  title: Text(
                    'Credit for ${DateFormat('MMMM yyyy').format(DateTime.now())} now',
                    style: theme.textTheme.bodyMedium,
                  ),
                  subtitle: Text(
                    'Selected day & time for this month already passed.',
                    style: theme.textTheme.bodySmall,
                  ),
                  value: _creditThisMonthIfPassed,
                  onChanged: (v) => setState(
                    () => _creditThisMonthIfPassed = v ?? false,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
