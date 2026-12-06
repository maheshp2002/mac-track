import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/emi_plan.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/app_dropdown_field.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:provider/provider.dart';

class EditEmiDialog extends StatefulWidget {
  final EmiPlan emi;

  const EditEmiDialog({super.key, required this.emi});

  @override
  State<EditEmiDialog> createState() => _EditEmiDialogState();
}

class _EditEmiDialogState extends State<EditEmiDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _totalController;
  late final TextEditingController _monthlyController;

  late int _tenureMonths;
  late int _dayOfMonth;
  late String _categoryName;
  late String _bankId;
  late bool _assignToCard;
  String? _creditCardId;
  late bool _autoPost;
  bool _isSaving = false;

  String _formatAmount(double value) {
    if (value <= 0) return '';
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
  }

  String _ordinalDay(int day) {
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

  @override
  void initState() {
    super.initState();
    final e = widget.emi;
    _titleController = TextEditingController(text: e.title);
    _totalController = TextEditingController(text: _formatAmount(e.totalAmount));
    _monthlyController =
        TextEditingController(text: _formatAmount(e.monthlyAmount));
    _tenureMonths = math.max(1, e.tenureMonths);
    _dayOfMonth = e.dayOfMonth.clamp(1, 31);
    _categoryName = e.categoryName;
    _bankId = e.bankId;
    _assignToCard = e.isCreditCardEmi;
    _creditCardId = e.creditCardId;
    _autoPost = e.autoPost;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _totalController.dispose();
    _monthlyController.dispose();
    super.dispose();
  }

  void _syncMonthlyFromTotal() {
    final total = double.tryParse(_totalController.text.trim()) ?? 0;
    if (total > 0 && _tenureMonths > 0) {
      _monthlyController.text = (total / _tenureMonths).toStringAsFixed(0);
    }
  }

  Future<void> _save(AppDataProvider appData) async {
    if (_isSaving) return;
    final title = _titleController.text.trim();
    final monthly = double.tryParse(_monthlyController.text.trim()) ?? 0;
    final parsedTotal = double.tryParse(_totalController.text.trim()) ?? 0;
    final total = parsedTotal > 0 ? parsedTotal : monthly * _tenureMonths;

    if (title.isEmpty) {
      showToast('Enter an EMI plan title.', isSuccess: false);
      return;
    }
    if (monthly <= 0) {
      showToast('Enter a valid monthly EMI amount.', isSuccess: false);
      return;
    }
    if (_tenureMonths < widget.emi.paidInstallments) {
      showToast(
        'Tenure cannot be less than ${widget.emi.paidInstallments} paid installments.',
        isSuccess: false,
      );
      return;
    }

    final selectedCard =
        _assignToCard ? appData.creditCardById(_creditCardId) : null;
    if (_assignToCard && selectedCard == null) {
      showToast('Select a credit card.', isSuccess: false);
      return;
    }

    final resolvedBankId = _assignToCard && selectedCard != null
        ? (_bankId.isNotEmpty
            ? _bankId
            : selectedCard.defaultSettlementBankId)
        : _bankId;
    if (resolvedBankId.isEmpty) {
      showToast('Select a bank account.', isSuccess: false);
      return;
    }

    setState(() => _isSaving = true);
    try {
      final catId = appData.categoryNameToId[_categoryName] ??
          _categoryName.toLowerCase();
      final updated = widget.emi.copyWith(
        title: title,
        totalAmount: total,
        monthlyAmount: monthly,
        tenureMonths: _tenureMonths,
        dayOfMonth: _dayOfMonth,
        categoryId: catId,
        categoryName: _categoryName,
        bankId: resolvedBankId,
        creditCardId: selectedCard?.id,
        creditCardName: selectedCard?.cardName,
        clearCreditCard: !_assignToCard,
        autoPost: _autoPost,
        updatedAt: DateTime.now(),
      );
      await appData.updateEmiPlan(updated);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      showToast('EMI plan updated');
    } catch (_) {
      if (mounted) {
        setState(() => _isSaving = false);
      }
      showToast('Failed to update EMI plan', isSuccess: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final appData = context.watch<AppDataProvider>();

    final minTenure = math.max(1, widget.emi.paidInstallments);
    final tenureOptions = <int>{
      3,
      6,
      9,
      12,
      18,
      24,
      36,
      _tenureMonths,
    }.where((m) => m >= minTenure).toList()
      ..sort();

    final categories = appData.categoryNames
        .where((c) => c != AppConstants.selfTransferCategory)
        .toList();
    if (!categories.contains(_categoryName) && _categoryName.isNotEmpty) {
      categories.insert(0, _categoryName);
    }
    final safeCategory =
        categories.contains(_categoryName) ? _categoryName : categories.first;

    final userBanks = appData.userBanks;
    final safeBankId = userBanks.any((b) => b.bankId == _bankId)
        ? _bankId
        : (userBanks.isNotEmpty ? userBanks.first.bankId : '');

    final cards = appData.creditCards;
    final safeCardId = cards.any((c) => c.id == _creditCardId)
        ? _creditCardId
        : (cards.isNotEmpty ? cards.first.id : null);
    if (_assignToCard && _creditCardId != safeCardId) {
      _creditCardId = safeCardId;
    }

    return CommonDialog(
      title: 'Edit EMI Plan',
      primaryActionText: _isSaving ? 'Saving...' : 'Save',
      cancelText: 'Cancel',
      onPrimaryAction: _isSaving ? null : () => _save(appData),
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _titleController,
              maxLength: 40,
              decoration: const InputDecoration(
                labelText: 'EMI Plan Title',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _totalController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Total Price',
                      prefixText: '${AppConstants.rupeesSymbol} ',
                    ),
                    onChanged: (_) => setState(_syncMonthlyFromTotal),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _monthlyController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Monthly EMI',
                      prefixText: '${AppConstants.rupeesSymbol} ',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppDropdownField<int>(
                    label: 'Tenure',
                    value: _tenureMonths,
                    items: tenureOptions
                        .map((m) => AppDropdownItem(value: m, label: '$m Mo'))
                        .toList(),
                    onChanged: (m) => setState(() {
                      _tenureMonths = m;
                      _syncMonthlyFromTotal();
                    }),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppDropdownField<int>(
                    label: 'EMI Day',
                    value: _dayOfMonth,
                    items: List.generate(
                      31,
                      (i) => AppDropdownItem(
                        value: i + 1,
                        label: _ordinalDay(i + 1),
                      ),
                    ),
                    onChanged: (d) => setState(() => _dayOfMonth = d),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AppDropdownField<String>(
              label: 'Category',
              value: safeCategory,
              maxMenuHeight: 260,
              items: categories
                  .map(
                    (c) => AppDropdownItem<String>(
                      value: c,
                      label: c,
                      leading: CategoryIconBadge(categoryName: c, size: 22),
                    ),
                  )
                  .toList(),
              onChanged: (c) => setState(() => _categoryName = c),
            ),
            if (!_assignToCard && userBanks.isNotEmpty) ...[
              const SizedBox(height: 12),
              AppDropdownField<String>(
                label: 'Bank Account',
                value: safeBankId,
                items: userBanks
                    .map(
                      (b) => AppDropdownItem<String>(
                        value: b.bankId,
                        label: b.name,
                        leading: BankBadge(bankName: b.name, size: 22),
                      ),
                    )
                    .toList(),
                onChanged: (b) => setState(() => _bankId = b),
              ),
            ],
            const SizedBox(height: 12),
            Material(
              color: custom?.chipBackgroundColor ?? theme.cardColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: custom?.cardBorderColor ?? Colors.grey,
                  width: 0.7,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Column(
                  children: [
                    if (cards.isNotEmpty)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Assign against Credit Card'),
                        value: _assignToCard,
                        activeThumbColor: AppColors.secondaryGreen,
                        onChanged: (v) => setState(() {
                          _assignToCard = v;
                          if (v &&
                              (_creditCardId == null ||
                                  _creditCardId!.isEmpty) &&
                              cards.isNotEmpty) {
                            _creditCardId = cards.first.id;
                          }
                        }),
                      ),
                    if (_assignToCard && safeCardId != null) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppDropdownField<String>(
                          label: 'Credit Card',
                          value: safeCardId,
                          items: cards
                              .map(
                                (c) => AppDropdownItem<String>(
                                  value: c.id,
                                  label: '${c.cardName} (${c.issuerName})',
                                ),
                              )
                              .toList(),
                          onChanged: (id) =>
                              setState(() => _creditCardId = id),
                        ),
                      ),
                    ],
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Auto-post monthly EMI'),
                      value: _autoPost,
                      activeThumbColor: AppColors.secondaryGreen,
                      onChanged: (v) => setState(() => _autoPost = v),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Paid: ${widget.emi.paidInstallments} / $_tenureMonths installments',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
