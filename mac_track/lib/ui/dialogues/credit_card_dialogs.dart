import 'dart:math' as math;

import 'package:feather_icons/feather_icons.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/credit_card_item.dart';
import 'package:mac_track/models/emi_plan.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/animated_chip.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/curved_toggle_button.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/app_dropdown_field.dart';
import 'package:mac_track/ui/widgets/calendar_range_picker_dialog.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:provider/provider.dart';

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

/// Dialog for creating or editing a Credit Card / Fuel Card / Co-branded Card.
class AddCreditCardDialog extends StatefulWidget {
  final CreditCardItem? existing;

  const AddCreditCardDialog({super.key, this.existing});

  @override
  State<AddCreditCardDialog> createState() => _AddCreditCardDialogState();
}

class _AddCreditCardDialogState extends State<AddCreditCardDialog> {
  final _formKey = GlobalKey<FormState>();
  final _cardNameController = TextEditingController();
  final _customIssuerController = TextEditingController();
  final _limitController = TextEditingController();
  final _minPctController = TextEditingController(text: '5');

  String? _selectedBankOrOther;
  String? _defaultSettlementBankId;
  int _billGenDay = 15;
  int _dueDay = 5;
  bool _autoPayEnabled = true;
  String _autoPayMode = CreditCardItem.payModeFull;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _cardNameController.text = e.cardName;
      _selectedBankOrOther =
          e.bankId.isNotEmpty ? e.bankId : AppConstants.otherCategory;
      if (_selectedBankOrOther == AppConstants.otherCategory) {
        _customIssuerController.text = e.issuerName;
      }
      if (e.monthlyLimit > 0) {
        _limitController.text = e.monthlyLimit.toStringAsFixed(0);
      }
      _minPctController.text = e.minPayPercent.toStringAsFixed(0);
      _defaultSettlementBankId = e.defaultSettlementBankId;
      _billGenDay = e.billGenDay;
      _dueDay = e.dueDay;
      _autoPayEnabled = e.autoPayEnabled;
      _autoPayMode = e.autoPayMode;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appData = context.read<AppDataProvider>();
    _defaultSettlementBankId ??=
        appData.selectedBankId ?? appData.primaryBank?.bankId;
    if (_selectedBankOrOther == null && appData.userBanks.isNotEmpty) {
      _selectedBankOrOther = appData.userBanks.first.bankId;
    }
  }

  @override
  void dispose() {
    _cardNameController.dispose();
    _customIssuerController.dispose();
    _limitController.dispose();
    _minPctController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final appData = context.read<AppDataProvider>();
    if (appData.userBanks.isEmpty) {
      showToast('Please add a bank account first', isSuccess: false);
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final bankOrOther = _selectedBankOrOther ?? AppConstants.otherCategory;
    final issuerName = bankOrOther == AppConstants.otherCategory
        ? _customIssuerController.text.trim()
        : appData.bankDisplayName(bankOrOther);

    final limit = double.tryParse(_limitController.text.trim()) ?? 0.0;
    final minPct =
        (double.tryParse(_minPctController.text.trim()) ?? 5.0).clamp(1.0, 100.0);
    final now = DateTime.now();

    final card = CreditCardItem(
      id: widget.existing?.id ?? 'cc_${now.microsecondsSinceEpoch}',
      cardName: _cardNameController.text.trim(),
      bankId: bankOrOther,
      issuerName: issuerName.isNotEmpty ? issuerName : 'Credit Card',
      defaultSettlementBankId: _defaultSettlementBankId ??
          appData.primaryBank?.bankId ??
          '',
      monthlyLimit: limit,
      billGenDay: _billGenDay,
      dueDay: _dueDay,
      autoPayEnabled: _autoPayEnabled,
      autoPayMode: _autoPayMode,
      minPayPercent: minPct,
      settledMonths: widget.existing?.settledMonths ?? const {},
      createdAt: widget.existing?.createdAt ?? now,
      updatedAt: now,
    );

    setState(() => _isSaving = true);
    try {
      await appData.saveCreditCard(card);
      if (!mounted) return;
      showToast(
        widget.existing == null ? 'Credit card added' : 'Credit card updated',
      );
      Navigator.of(context).pop<CreditCardItem>(card);
    } catch (_) {
      showToast('Failed to save credit card.', isSuccess: false);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final appData = context.watch<AppDataProvider>();

    final issuerItems = <AppDropdownItem<String>>[
      ...appData.availableMasterBanks.entries.map(
        (e) => AppDropdownItem<String>(
          value: e.key,
          label: (e.value[FirebaseConstants.nameField] ?? e.key).toString(),
          leading: BankBadge(
            bankName: (e.value[FirebaseConstants.nameField] ?? e.key).toString(),
            size: 22,
          ),
        ),
      ),
      const AppDropdownItem<String>(
        value: AppConstants.otherCategory,
        label: 'Other (Swiggy / Fuel / Store Card)',
        leading: Icon(FeatherIcons.creditCard, size: 20),
      ),
    ];

    final effectiveIssuer = issuerItems.any((i) => i.value == _selectedBankOrOther)
        ? _selectedBankOrOther
        : AppConstants.otherCategory;

    final dayItems = List.generate(
      31,
      (i) => AppDropdownItem<int>(
        value: i + 1,
        label: _ordinalDay(i + 1),
      ),
    );

    return CommonDialog(
      title: widget.existing == null ? 'Add Credit Card' : 'Edit Credit Card',
      cancelText: 'Cancel',
      primaryActionText: _isSaving
          ? 'Saving...'
          : (widget.existing == null ? 'Save Card' : 'Update'),
      onPrimaryAction:
          (_isSaving || appData.userBanks.isEmpty) ? null : _save,
      body: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _cardNameController,
                maxLength: 36,
                decoration: const InputDecoration(
                  labelText: 'Card Name (e.g. HDFC Millennia, Swiggy Card)',
                  counterText: '',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Enter a card name'
                    : null,
              ),
              const SizedBox(height: 12),
              AppDropdownField<String>(
                label: 'Card Issuer / Bank',
                value: effectiveIssuer,
                maxMenuHeight: 300,
                items: issuerItems,
                onChanged: (val) => setState(() => _selectedBankOrOther = val),
              ),
              if (effectiveIssuer == AppConstants.otherCategory) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _customIssuerController,
                  maxLength: 30,
                  decoration: const InputDecoration(
                    labelText: 'Custom Card Issuer (e.g. Swiggy, IndianOil)',
                    counterText: '',
                  ),
                  validator: (v) => effectiveIssuer == AppConstants.otherCategory &&
                          (v == null || v.trim().isEmpty)
                      ? 'Enter card issuer or brand name'
                      : null,
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _limitController,
                keyboardType: TextInputType.number,
                maxLength: 10,
                decoration: const InputDecoration(
                  labelText: 'Monthly Card Limit (Info Only)',
                  prefixText: '₹ ',
                  helperText: 'Displayed for reference; excluded from cash balance',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: AppDropdownField<int>(
                      label: 'Bill Gen Day',
                      value: _billGenDay,
                      maxMenuHeight: 260,
                      items: dayItems,
                      onChanged: (d) => setState(() => _billGenDay = d),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppDropdownField<int>(
                      label: 'Last / Due Day',
                      value: _dueDay,
                      maxMenuHeight: 260,
                      items: dayItems,
                      onChanged: (d) => setState(() => _dueDay = d),
                    ),
                  ),
                ],
              ),
              if (appData.userBanks.isNotEmpty) ...[
                const SizedBox(height: 12),
                AppDropdownField<String>(
                  label: 'Default Settlement Bank',
                  value: appData.userBanks
                          .any((b) => b.bankId == _defaultSettlementBankId)
                      ? _defaultSettlementBankId
                      : appData.userBanks.first.bankId,
                  items: appData.userBanks
                      .map(
                        (b) => AppDropdownItem<String>(
                          value: b.bankId,
                          label: b.name,
                          leading: BankBadge(bankName: b.name, size: 20),
                        ),
                      )
                      .toList(),
                  onChanged: (val) =>
                      setState(() => _defaultSettlementBankId = val),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: custom?.chipBackgroundColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: custom?.cardBorderColor ?? Colors.grey,
                    width: 0.7,
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Repeat Auto-Pay on Due Date',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Auto-deducts selected bank & restores card',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _autoPayEnabled,
                          activeThumbColor: AppColors.secondaryGreen,
                          onChanged: (v) => setState(() => _autoPayEnabled = v),
                        ),
                      ],
                    ),
                    if (_autoPayEnabled) ...[
                      const SizedBox(height: 8),
                      CurvedToggleButton(
                        selectedIndex:
                            _autoPayMode == CreditCardItem.payModeMin ? 1 : 0,
                        labels: const ['Full Pay', 'Minimum Pay'],
                        onChanged: (idx) {
                          setState(() {
                            _autoPayMode = idx == 1
                                ? CreditCardItem.payModeMin
                                : CreditCardItem.payModeFull;
                          });
                        },
                      ),
                      if (_autoPayMode == CreditCardItem.payModeMin) ...[
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _minPctController,
                          keyboardType: TextInputType.number,
                          maxLength: 3,
                          decoration: const InputDecoration(
                            labelText: 'Minimum Pay % of Due',
                            suffixText: '%',
                            counterText: '',
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dialog for paying a credit card bill (on-time or early for a specific month),
/// supporting Full Pay, Minimum Pay, or Custom Amount.
class PayCreditCardDialog extends StatefulWidget {
  final CreditCardItem card;

  const PayCreditCardDialog({super.key, required this.card});

  @override
  State<PayCreditCardDialog> createState() => _PayCreditCardDialogState();
}

class _PayCreditCardDialogState extends State<PayCreditCardDialog> {
  final _amountController = TextEditingController();
  late List<DateTime> _cycleDueMonths;
  late String _selectedCycleKey;
  int _payModeIndex = 0; // 0 = Full, 1 = Minimum, 2 = Custom
  String? _selectedBankOverride; // null = auto-match expense banks
  bool _isPaying = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _cycleDueMonths = [
      for (int m = 0; m < 3; m++)
        DateTime(now.year, now.month + m, 1),
    ];
    final nextDue = widget.card.nextDueDate(now);
    _selectedCycleKey = CreditCardItem.monthKey(nextDue);
    if (!_cycleDueMonths.any((d) => CreditCardItem.monthKey(d) == _selectedCycleKey)) {
      _selectedCycleKey = CreditCardItem.monthKey(_cycleDueMonths.first);
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  double _suggestedAmount(double outstanding) {
    if (_payModeIndex == 1) {
      return widget.card.computeMinimumPayAmount(outstanding);
    }
    return outstanding;
  }

  Future<void> _submitPayment(double outstanding) async {
    if (_isPaying) return;
    final payAmt = _payModeIndex == 2
        ? (double.tryParse(_amountController.text.trim()) ?? 0.0)
        : _suggestedAmount(outstanding);

    if (payAmt <= 0) {
      showToast('No payment amount due.', isSuccess: false);
      return;
    }

    final parts = _selectedCycleKey.split('-');
    final y = int.parse(parts[0]);
    final m = int.parse(parts[1]);
    final cycleDueDate = widget.card.dueDateForMonth(y, m);
    final today = DateTime.now();
    final isEarly = DateTime(today.year, today.month, today.day)
        .isBefore(cycleDueDate);

    final mode = _payModeIndex == 1
        ? CreditCardItem.payModeMin
        : (_payModeIndex == 2 ? 'custom' : CreditCardItem.payModeFull);

    setState(() => _isPaying = true);
    try {
      await context.read<AppDataProvider>().payCreditCardBill(
            card: widget.card,
            cycleMonthKey: _selectedCycleKey,
            payAmount: math.min(payAmt, outstanding),
            payMode: mode,
            isEarly: isEarly,
            overrideBankId: _selectedBankOverride,
          );
      if (!mounted) return;
      showToast(
        isEarly
            ? 'Early payment recorded — auto-pay skipped for $_selectedCycleKey'
            : 'Credit card bill paid',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      showToast(
        e.toString().replaceFirst('Bad state: ', ''),
        isSuccess: false,
      );
    } finally {
      if (mounted) setState(() => _isPaying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final appData = context.watch<AppDataProvider>();
    final ledger = appData.cardLedger(widget.card);
    final inr = NumberFormat.currency(
      locale: AppConstants.englishIndiaLocale,
      symbol: AppConstants.rupeesSymbol,
      decimalDigits: 0,
    );

    final activeAmt = _payModeIndex == 2
        ? (double.tryParse(_amountController.text.trim()) ?? 0.0)
        : _suggestedAmount(ledger.outstanding);

    if (_payModeIndex != 2 &&
        _amountController.text != activeAmt.toStringAsFixed(0)) {
      _amountController.text = activeAmt.toStringAsFixed(0);
    }

    final cycleItems = _cycleDueMonths.map((dt) {
      final key = CreditCardItem.monthKey(dt);
      final due = widget.card.dueDateForMonth(dt.year, dt.month);
      final paidEarly = widget.card.isCycleEarlyPaid(key);
      final paid = widget.card.isCycleSettled(key);
      final suffix = paidEarly
          ? ' (Paid Early - Auto-Pay Skipped)'
          : (paid ? ' (Bill Paid)' : '');
      return AppDropdownItem<String>(
        value: key,
        label: '${DateFormat('dd MMM yyyy').format(due)}$suffix',
      );
    }).toList();

    final bankItems = <AppDropdownItem<String>>[
      const AppDropdownItem<String>(
        value: '__auto__',
        label: 'Auto-match Expense Banks',
      ),
      ...appData.userBanks.map(
        (b) => AppDropdownItem<String>(
          value: b.bankId,
          label: b.name,
          leading: BankBadge(bankName: b.name, size: 20),
        ),
      ),
    ];

    return CommonDialog(
      title: 'Pay ${widget.card.cardName}',
      cancelText: 'Cancel',
      primaryActionText: _isPaying ? 'Paying...' : 'Confirm Pay',
      onPrimaryAction:
          (_isPaying || ledger.outstanding <= 0) ? null : () => _submitPayment(ledger.outstanding),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: custom?.chipBackgroundColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: custom?.cardBorderColor ?? Colors.grey,
                  width: 0.7,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Card Outstanding', style: theme.textTheme.bodySmall),
                      const SizedBox(height: 2),
                      Text(
                        inr.format(ledger.outstanding),
                        style: theme.textTheme.displayMedium,
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Min Due (${widget.card.minPayPercent.toStringAsFixed(0)}%)',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        inr.format(widget.card.computeMinimumPayAmount(ledger.outstanding)),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppColors.secondaryGreen,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppDropdownField<String>(
              label: 'Billing Month / Due Date',
              value: _selectedCycleKey,
              items: cycleItems,
              onChanged: (val) => setState(() => _selectedCycleKey = val),
            ),
            const SizedBox(height: 6),
            Text(
              'Paying before the due date marks this month early-paid and skips scheduled auto-pay.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            CurvedToggleButton(
              selectedIndex: _payModeIndex,
              labels: const ['Full Pay', 'Min Pay', 'Custom'],
              onChanged: (idx) {
                setState(() {
                  _payModeIndex = idx;
                  if (idx != 2) {
                    _amountController.text =
                        _suggestedAmount(ledger.outstanding).toStringAsFixed(0);
                  }
                });
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _amountController,
              enabled: _payModeIndex == 2,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Payment Amount',
                prefixText: '₹ ',
              ),
            ),
            const SizedBox(height: 12),
            AppDropdownField<String>(
              label: 'Deduct From Bank',
              value: _selectedBankOverride ?? '__auto__',
              items: bankItems,
              onChanged: (val) {
                setState(() {
                  _selectedBankOverride = val == '__auto__' ? null : val;
                });
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Dialog wrapper for creating an EMI plan from Accounts/EMIs tab.
class CreateEmiPlanDialog extends StatefulWidget {
  const CreateEmiPlanDialog({super.key});

  @override
  State<CreateEmiPlanDialog> createState() => _CreateEmiPlanDialogState();
}

class _CreateEmiPlanDialogState extends State<CreateEmiPlanDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _totalAmountController = TextEditingController();
  final _monthlyAmountController = TextEditingController();

  int _tenureMonths = 6;
  int _dayOfMonth = DateTime.now().day.clamp(1, 28);
  DateTime _startDate = DateTime.now();
  String? _selectedCategory;
  String? _selectedBankId;
  bool _assignToCard = false;
  String? _selectedCreditCardId;
  bool _autoPost = true;
  bool _postFirstNow = true;
  bool _isSaving = false;
  bool _initDone = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initDone) return;
    _initDone = true;
    final appData = context.read<AppDataProvider>();
    if (appData.categoryNames.isNotEmpty) {
      _selectedCategory = appData.categoryNames.contains('Shopping')
          ? 'Shopping'
          : appData.categoryNames.first;
    }
    _selectedBankId = appData.selectedBankId ??
        appData.primaryBank?.bankId ??
        (appData.userBanks.isNotEmpty ? appData.userBanks.first.bankId : null);
    if (appData.creditCards.isNotEmpty) {
      _selectedCreditCardId = appData.creditCards.first.id;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _totalAmountController.dispose();
    _monthlyAmountController.dispose();
    super.dispose();
  }

  void _recalcMonthly() {
    final total = double.tryParse(_totalAmountController.text.trim()) ?? 0.0;
    if (total > 0 && _tenureMonths > 0) {
      _monthlyAmountController.text = (total / _tenureMonths).toStringAsFixed(0);
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final appData = context.read<AppDataProvider>();
    if (_selectedBankId == null || _selectedBankId!.isEmpty) {
      showToast('Select a bank account.', isSuccess: false);
      return;
    }
    if (_assignToCard && (_selectedCreditCardId == null || _selectedCreditCardId!.isEmpty)) {
      showToast('Select a credit card for this EMI.', isSuccess: false);
      return;
    }

    final monthly = double.tryParse(_monthlyAmountController.text.trim()) ?? 0.0;
    final total = double.tryParse(_totalAmountController.text.trim()) ??
        (monthly * _tenureMonths);
    if (monthly <= 0) {
      showToast('Enter a valid monthly EMI.', isSuccess: false);
      return;
    }

    final catName = _selectedCategory ?? AppConstants.otherCategory;
    final catId = appData.categoryNameToId[catName] ?? catName.toLowerCase();
    final card = _assignToCard ? appData.creditCardById(_selectedCreditCardId) : null;
    final now = DateTime.now();

    final plan = EmiPlan(
      id: 'emi_${now.microsecondsSinceEpoch}',
      title: _titleController.text.trim(),
      totalAmount: total > 0 ? total : monthly * _tenureMonths,
      monthlyAmount: monthly,
      tenureMonths: _tenureMonths,
      paidInstallments: 0,
      dayOfMonth: _dayOfMonth,
      startDate: _startDate,
      categoryId: catId,
      categoryName: catName,
      bankId: _selectedBankId!,
      creditCardId: card?.id,
      creditCardName: card?.cardName,
      autoPost: _autoPost,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );

    setState(() => _isSaving = true);
    try {
      await appData.saveEmiPlan(plan, postFirstInstallmentNow: _postFirstNow);
      if (!mounted) return;
      showToast('EMI plan created');
      Navigator.of(context).pop(true);
    } catch (_) {
      showToast('Failed to create EMI plan.', isSuccess: false);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appData = context.watch<AppDataProvider>();

    return CommonDialog(
      title: 'Create EMI Plan',
      cancelText: 'Cancel',
      primaryActionText: _isSaving ? 'Saving...' : 'Create EMI',
      onPrimaryAction:
          (_isSaving || appData.userBanks.isEmpty) ? null : _save,
      body: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titleController,
                maxLength: 36,
                decoration: const InputDecoration(
                  labelText: 'EMI Name (e.g. Laptop EMI, Bike Loan)',
                  counterText: '',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter an EMI title' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _totalAmountController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Total Amount',
                        prefixText: '₹ ',
                      ),
                      onChanged: (_) => _recalcMonthly(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _monthlyAmountController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Monthly EMI',
                        prefixText: '₹ ',
                      ),
                      validator: (v) {
                        final n = double.tryParse(v?.trim() ?? '');
                        return (n == null || n <= 0) ? 'Invalid' : null;
                      },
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
                      items: const [3, 6, 9, 12, 18, 24, 36]
                          .map((m) => AppDropdownItem(value: m, label: '$m Months'))
                          .toList(),
                      onChanged: (m) {
                        setState(() => _tenureMonths = m);
                        _recalcMonthly();
                      },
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
                value: _selectedCategory,
                maxMenuHeight: 280,
                items: appData.categoryNames
                    .map(
                      (c) => AppDropdownItem<String>(
                        value: c,
                        label: c,
                        leading: CategoryIconBadge(categoryName: c, size: 22),
                      ),
                    )
                    .toList(),
                onChanged: (val) => setState(() => _selectedCategory = val),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDialog<DateTime>(
                    context: context,
                    builder: (_) => CalendarDatePickerDialog(
                      title: 'EMI Start Date',
                      initialDate: _startDate,
                      firstDate: DateTime(2000, 1, 1),
                      lastDate: DateTime(2050, 12, 31),
                    ),
                  );
                  if (picked != null && mounted) {
                    setState(() => _startDate = picked);
                  }
                },
                icon: const Icon(FeatherIcons.calendar, size: 16),
                label: Text('Start: ${DateFormat('dd MMM yyyy').format(_startDate)}'),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Assign against Credit Card'),
                subtitle: Text(
                  _assignToCard
                      ? 'Posts EMI onto Credit Card instead of immediate bank debit'
                      : 'Normal EMI deducted directly from bank each month',
                  style: theme.textTheme.bodySmall,
                ),
                value: _assignToCard,
                activeThumbColor: AppColors.secondaryGreen,
                onChanged: (v) => setState(() => _assignToCard = v),
              ),
              if (_assignToCard) ...[
                if (appData.creditCards.isEmpty)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final added = await showDialog<CreditCardItem>(
                        context: context,
                        builder: (_) => const AddCreditCardDialog(),
                      );
                      if (added != null && mounted) {
                        setState(() => _selectedCreditCardId = added.id);
                      }
                    },
                    icon: const Icon(FeatherIcons.creditCard, size: 18),
                    label: const Text('Add Credit Card First'),
                  )
                else
                  AppDropdownField<String>(
                    label: 'Credit Card',
                    value: appData.creditCards
                            .any((c) => c.id == _selectedCreditCardId)
                        ? _selectedCreditCardId
                        : appData.creditCards.first.id,
                    items: appData.creditCards
                        .map(
                          (c) => AppDropdownItem<String>(
                            value: c.id,
                            label: '${c.cardName} (${c.issuerName})',
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _selectedCreditCardId = v),
                  ),
                const SizedBox(height: 10),
              ],
              Text('Bank Account', style: theme.textTheme.labelSmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: appData.userBanks.map((bank) {
                  final selected = _selectedBankId == bank.bankId;
                  return AppAnimatedChip(
                    label: bank.name,
                    selected: selected,
                    onTap: () => setState(() => _selectedBankId = bank.bankId),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Auto-post monthly EMI'),
                value: _autoPost,
                activeThumbColor: AppColors.secondaryGreen,
                onChanged: (v) => setState(() => _autoPost = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Post 1st EMI installment now'),
                value: _postFirstNow,
                activeThumbColor: AppColors.secondaryGreen,
                onChanged: (v) => setState(() => _postFirstNow = v),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

