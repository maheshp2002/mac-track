import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/theme.dart';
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
  final Set<String> _deletingIds = {};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appData = context.watch<AppDataProvider>();
    final now = DateTime.now();

    final salaryEntries = appData.expenses.where((entry) {
      if (entry.bankId != widget.selectedBankId) return false;
      if (!entry.isSalary) return false;
      if (widget.isTransactionMode) {
        return entry.timestamp.month == now.month &&
            entry.timestamp.year == now.year;
      }
      return true;
    }).toList();

    return CommonDialog(
      title: 'Manage Salary',
      showCloseButton: true,
      cancelText: 'Close',
      body: SizedBox(
        width: double.maxFinite,
        height: 300,
        child: salaryEntries.isEmpty
            ? Center(
                child: Text(
                  widget.isTransactionMode
                      ? "No salary added this month."
                      : "No salary records found.",
                  style: theme.textTheme.bodyLarge,
                ),
              )
            : ListView.separated(
                itemCount: salaryEntries.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final entry = salaryEntries[index];
                  final formattedDate =
                      DateFormat('MMM dd, yyyy').format(entry.timestamp);
                  final formattedAmount = NumberFormat.currency(
                    locale: AppConstants.englishIndiaLocale,
                    symbol: AppConstants.rupeesSymbol,
                    decimalDigits: 0,
                  ).format(entry.amount);
                  final isDeleting = _deletingIds.contains(entry.id);

                  return ListTile(
                    key: ValueKey(entry.id),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    title: Text(
                      formattedAmount,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: AppColors.primaryGreen,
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
                                  title: 'Delete Salary',
                                  body: Text(
                                    'Are you sure you want to delete this salary entry?',
                                    style: theme.textTheme.bodyLarge,
                                  ),
                                  primaryActionText: 'Delete',
                                  cancelText: 'Cancel',
                                  onPrimaryAction: () async {
                                    Navigator.of(ctx).pop();
                                    setState(() => _deletingIds.add(entry.id));
                                    try {
                                      await appData.deleteExpense(entry.id);
                                      showToast('Salary entry deleted');
                                    } catch (_) {
                                      showToast('Delete failed!', isSuccess: false);
                                    } finally {
                                      if (mounted) {
                                        setState(() => _deletingIds.remove(entry.id));
                                      }
                                    }
                                  },
                                ),
                              );
                            },
                          ),
                  );
                },
              ),
      ),
    );
  }
}
