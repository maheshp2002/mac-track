import 'package:feather_icons/feather_icons.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/credit_card_item.dart';
import 'package:mac_track/models/emi_plan.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/services/csv_transaction_importer.dart';
import 'package:mac_track/ui/components/animated_chip.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/curved_toggle_button.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/dialogues/credit_card_dialogs.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/app_dropdown_field.dart';
import 'package:mac_track/ui/widgets/calendar_range_picker_dialog.dart';
import 'package:mac_track/utils/bank_statement_parser.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

class FullScreenModal extends StatefulWidget {
  final Map<String, dynamic>? expense;
  final String? expenseId;

  const FullScreenModal({
    super.key,
    required this.expense,
    required this.expenseId,
  });

  @override
  FullScreenModalState createState() => FullScreenModalState();
}

class FullScreenModalState extends State<FullScreenModal> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _expenseController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _emiTotalAmountController = TextEditingController();
  final TextEditingController _emiMonthlyAmountController = TextEditingController();

  late FocusNode _amountFocusNode;
  late FocusNode _expenseFocusNode;

  String? _selectedBankId;
  String? _selectedTargetBankId;
  String? _selectedCreditCardId;
  String? _selectedExpenseCategory;
  String? _selectedExpenseCategoryId;
  String _selectedTransactionType = AppConstants.transactionTypeWithdraw;
  DateTime _selectedDate = DateTime.now();

  String? _selectedContactName;
  String? _selectedContactPhone;

  int _entryModeIndex = 0; // 0 = Manual, 1 = EMI, 2 = Statement Import
  bool _isSaving = false;
  bool _initializedFromProvider = false;

  // EMI mode state
  int _emiTenureMonths = 6;
  int _emiDayOfMonth = DateTime.now().day.clamp(1, 28);
  bool _assignEmiToCard = false;
  bool _emiAutoPost = true;
  bool _emiPostFirstNow = true;

  // Statement import state
  PlatformFile? _pickedFile;
  BankStatementFormat _selectedStatementFormat = BankStatementFormat.autoDetect;
  StatementImportOutcome? _importPreview;
  String? _importError;
  bool _isParsingPreview = false;

  final List<String> _transactionTypes = const [
    AppConstants.transactionTypeWithdraw,
    AppConstants.transactionTypeDeposit,
    AppConstants.transactionTypeTransfer,
    AppConstants.transactionTypeCreditExpense,
  ];

  bool get _isEditMode =>
      widget.expenseId != null && widget.expense != null;

  bool get _isCreditExpenseSelected =>
      _selectedTransactionType == AppConstants.transactionTypeCreditExpense;

  bool get _isSalaryCategorySelected =>
      (_selectedExpenseCategory ?? '').toLowerCase() ==
      AppConstants.salaryCategory.toLowerCase();

  bool get _isSelfTransferSelected =>
      _entryModeIndex == 0 &&
      (_selectedExpenseCategory ?? '').toLowerCase() ==
          AppConstants.selfTransferCategory.toLowerCase();

  bool get _isManualFormValid {
    final amt = num.tryParse(_amountController.text.trim());
    if (amt == null || amt <= 0) return false;
    if (_selectedBankId == null || _selectedBankId!.isEmpty) return false;
    if (!_isEditMode &&
        _isSelfTransferSelected &&
        (_selectedTargetBankId == null ||
            _selectedTargetBankId!.isEmpty ||
            _selectedTargetBankId == _selectedBankId)) {
      return false;
    }
    if (_isCreditExpenseSelected &&
        (_selectedCreditCardId == null || _selectedCreditCardId!.isEmpty)) {
      return false;
    }
    if (_isEditMode &&
        _selectedExpenseCategory == AppConstants.otherCategory &&
        _expenseController.text.trim().isEmpty) {
      return false;
    }
    return true;
  }

  bool get _isEmiFormValid {
    final monthly = num.tryParse(_emiMonthlyAmountController.text.trim());
    if (monthly == null || monthly <= 0) return false;
    if ((_selectedExpenseCategory == null || _selectedExpenseCategory!.isEmpty) &&
        _expenseController.text.trim().isEmpty) {
      return false;
    }
    if (_selectedBankId == null || _selectedBankId!.isEmpty) return false;
    if (_assignEmiToCard &&
        (_selectedCreditCardId == null || _selectedCreditCardId!.isEmpty)) {
      return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    _amountFocusNode = FocusNode();
    _expenseFocusNode = FocusNode();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initializedFromProvider) return;
    _initializedFromProvider = true;

    final appData = context.read<AppDataProvider>();
    final categoryMap = appData.categoryNameToId;
    final categoryNames = appData.categoryNames;

    if (_isEditMode) {
      final exp = widget.expense!;
      _amountController.text =
          exp[FirebaseConstants.amountField]?.toString() ?? '';
      _expenseController.text =
          exp[FirebaseConstants.expenseField]?.toString() ?? '';
      _selectedBankId = exp[FirebaseConstants.bankIdField]?.toString();
      _selectedTransactionType =
          exp[FirebaseConstants.transactionTypeField]?.toString() ??
              AppConstants.transactionTypeWithdraw;
      _selectedDate =
          parseFirestoreDate(exp[FirebaseConstants.timestampField]);

      final catId =
          exp[FirebaseConstants.expenseCategoryField]?.toString() ?? '';
      _selectedExpenseCategoryId = catId;
      _selectedExpenseCategory = appData.categoryIdToName[catId] ??
          appData.categoryIdToName[catId.toLowerCase()] ??
          (categoryNames.contains(catId)
              ? catId
              : (categoryNames.isNotEmpty
                  ? categoryNames.first
                  : AppConstants.otherCategory));

      _selectedContactName =
          exp[FirebaseConstants.counterpartyNameField]?.toString();
      _selectedContactPhone =
          exp[FirebaseConstants.counterpartyPhoneField]?.toString();
      _selectedCreditCardId =
          exp[FirebaseConstants.creditCardIdField]?.toString();
      _selectedTargetBankId =
          exp[FirebaseConstants.targetBankIdField]?.toString();
      _noteController.text = exp[FirebaseConstants.noteField]?.toString() ?? '';
    } else {
      if (categoryNames.isNotEmpty) {
        _selectedExpenseCategory = categoryNames.first;
        _selectedExpenseCategoryId = categoryMap[categoryNames.first];
      }
      _selectedBankId = appData.selectedBankId ??
          appData.primaryBank?.bankId ??
          (appData.userBanks.isNotEmpty ? appData.userBanks.first.bankId : null);
      if (appData.creditCards.isNotEmpty) {
        _selectedCreditCardId = appData.creditCards.first.id;
      }
    }
  }

  @override
  void dispose() {
    _amountFocusNode.dispose();
    _expenseFocusNode.dispose();
    _amountController.dispose();
    _expenseController.dispose();
    _noteController.dispose();
    _emiTotalAmountController.dispose();
    _emiMonthlyAmountController.dispose();
    super.dispose();
  }

  String? _validateAmount(String? value) {
    if (value == null || value.trim().isEmpty) return 'Enter an amount';
    final n = num.tryParse(value.trim());
    if (n == null || n <= 0) return 'Enter a valid amount';
    return null;
  }

  String? _validateExpenseTitle(String? value) {
    if (_isEditMode &&
        _selectedExpenseCategory == AppConstants.otherCategory &&
        (value == null || value.trim().isEmpty)) {
      return 'Enter a description';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (_) => CalendarDatePickerDialog(
        title: 'Transaction Date',
        initialDate: _selectedDate,
        firstDate: DateTime(2000, 1, 1),
        lastDate: DateTime(2050, 12, 31),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _selectedDate.hour,
          _selectedDate.minute,
        );
      });
    }
  }

  Future<void> _submitManual() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_selectedBankId == null || _selectedBankId!.isEmpty) {
      showToast('Please select a bank account.', isSuccess: false);
      return;
    }

    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      showToast('Please enter a valid amount.', isSuccess: false);
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null || (user.email ?? '').isEmpty) {
      showToast('User not signed in.', isSuccess: false);
      return;
    }

    final title = _expenseController.text.trim().isNotEmpty
        ? _expenseController.text.trim()
        : (_selectedExpenseCategory ?? AppConstants.otherCategory);

    final categoryId = _selectedExpenseCategoryId ??
        _selectedExpenseCategory?.toLowerCase() ??
        AppConstants.otherCategory.toLowerCase();

    final appData = context.read<AppDataProvider>();
    final selectedCard = _isCreditExpenseSelected
        ? appData.creditCardById(_selectedCreditCardId)
        : null;
    if (_isCreditExpenseSelected && selectedCard == null) {
      showToast('Please select a credit card.', isSuccess: false);
      return;
    }

    final expenseData = <String, dynamic>{
      FirebaseConstants.amountField: amount,
      FirebaseConstants.bankIdField: _selectedBankId,
      FirebaseConstants.expenseField: title,
      FirebaseConstants.transactionTypeField: _selectedTransactionType,
      FirebaseConstants.expenseCategoryField: categoryId,
      FirebaseConstants.timestampField: _selectedDate,
      FirebaseConstants.updatedAtField: DateTime.now(),
      if (selectedCard != null) ...{
        FirebaseConstants.creditCardIdField: selectedCard.id,
        FirebaseConstants.creditCardNameField: selectedCard.cardName,
      },
    };
    if (!(_isCreditExpenseSelected) && _isEditMode) {
      expenseData[FirebaseConstants.creditCardIdField] = null;
      expenseData[FirebaseConstants.creditCardNameField] = null;
    }

    if (_selectedContactPhone != null && _selectedContactName != null) {
      expenseData[FirebaseConstants.counterpartyNameField] =
          _selectedContactName;
      expenseData[FirebaseConstants.counterpartyPhoneField] =
          _selectedContactPhone;
    } else if (_isEditMode) {
      expenseData[FirebaseConstants.counterpartyNameField] = null;
      expenseData[FirebaseConstants.counterpartyPhoneField] = null;
    }

    final trimmedNote = _noteController.text.trim();
    if (trimmedNote.isNotEmpty) {
      expenseData[FirebaseConstants.noteField] = trimmedNote;
    } else if (_isEditMode) {
      expenseData[FirebaseConstants.noteField] = null;
    }

    setState(() => _isSaving = true);
    try {
      if (!_isEditMode && _isSelfTransferSelected) {
        if (_selectedTargetBankId == null ||
            _selectedTargetBankId!.isEmpty ||
            _selectedTargetBankId == _selectedBankId) {
          showToast('Please select a different target bank account.',
              isSuccess: false);
          return;
        }
        final sourceBankName = appData.bankDisplayName(_selectedBankId!);
        final targetBankName = appData.bankDisplayName(_selectedTargetBankId!);
        final customTitle = _expenseController.text.trim();
        final now = DateTime.now();

        final sourceData = <String, dynamic>{
          FirebaseConstants.amountField: amount,
          FirebaseConstants.bankIdField: _selectedBankId,
          FirebaseConstants.expenseField:
              customTitle.isNotEmpty ? customTitle : 'Transfer to $targetBankName',
          FirebaseConstants.transactionTypeField:
              AppConstants.transactionTypeTransfer,
          FirebaseConstants.expenseCategoryField: categoryId,
          FirebaseConstants.timestampField: _selectedDate,
          FirebaseConstants.updatedAtField: now,
          FirebaseConstants.sourceField: 'self_transfer',
          FirebaseConstants.targetBankIdField: _selectedTargetBankId,
          if (trimmedNote.isNotEmpty) FirebaseConstants.noteField: trimmedNote,
        };

        final targetData = <String, dynamic>{
          FirebaseConstants.amountField: amount,
          FirebaseConstants.bankIdField: _selectedTargetBankId,
          FirebaseConstants.expenseField: customTitle.isNotEmpty
              ? customTitle
              : 'Transfer from $sourceBankName',
          FirebaseConstants.transactionTypeField:
              AppConstants.transactionTypeDeposit,
          FirebaseConstants.expenseCategoryField: categoryId,
          FirebaseConstants.timestampField: _selectedDate,
          FirebaseConstants.updatedAtField: now,
          FirebaseConstants.sourceField: 'self_transfer',
          FirebaseConstants.sourceBankIdField: _selectedBankId,
          if (trimmedNote.isNotEmpty) FirebaseConstants.noteField: trimmedNote,
        };

        await appData.addSelfTransfer(
          sourceExpenseData: sourceData,
          targetExpenseData: targetData,
        );
        if (!mounted) return;
        showToast('Self transfer saved');
        Navigator.of(context).pop(AppConstants.refresh);
        return;
      }

      await appData.addOrUpdateExpense(
            documentId: _isEditMode ? widget.expenseId : null,
            data: expenseData,
          );
      if (!mounted) return;
      showToast(_isEditMode ? 'Transaction updated' : 'Transaction saved');
      Navigator.of(context).pop(AppConstants.refresh);
    } catch (_) {
      showToast('Failed to save transaction. Please try again.',
          isSuccess: false);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _submitEmi() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final appData = context.read<AppDataProvider>();
    if (_selectedBankId == null || _selectedBankId!.isEmpty) {
      showToast('Please select a bank account.', isSuccess: false);
      return;
    }

    final monthly =
        double.tryParse(_emiMonthlyAmountController.text.trim()) ?? 0.0;
    final total = double.tryParse(_emiTotalAmountController.text.trim()) ??
        (monthly * _emiTenureMonths);
    if (monthly <= 0) {
      showToast('Enter a valid monthly EMI amount.', isSuccess: false);
      return;
    }

    final card =
        _assignEmiToCard ? appData.creditCardById(_selectedCreditCardId) : null;
    if (_assignEmiToCard && card == null) {
      showToast('Please select a credit card.', isSuccess: false);
      return;
    }

    final catName = _selectedExpenseCategory ?? AppConstants.otherCategory;
    final catId = _selectedExpenseCategoryId ??
        appData.categoryNameToId[catName] ??
        catName.toLowerCase();
    final now = DateTime.now();

    final emiTitle = _expenseController.text.trim().isNotEmpty
        ? _expenseController.text.trim()
        : '$catName EMI';

    final plan = EmiPlan(
      id: 'emi_${now.microsecondsSinceEpoch}',
      title: emiTitle,
      totalAmount: total > 0 ? total : monthly * _emiTenureMonths,
      monthlyAmount: monthly,
      tenureMonths: _emiTenureMonths,
      paidInstallments: 0,
      dayOfMonth: _emiDayOfMonth,
      startDate: _selectedDate,
      categoryId: catId,
      categoryName: catName,
      bankId: _selectedBankId!,
      creditCardId: card?.id,
      creditCardName: card?.cardName,
      autoPost: _emiAutoPost,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );

    setState(() => _isSaving = true);
    try {
      await appData.saveEmiPlan(plan, postFirstInstallmentNow: _emiPostFirstNow);
      if (!mounted) return;
      showToast('EMI plan created');
      Navigator.of(context).pop(AppConstants.refresh);
    } catch (_) {
      showToast('Failed to create EMI plan.', isSuccess: false);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickAndParseStatement() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'xlsx', 'xls', 'tsv', 'txt'],
    );
    if (result == null || result.files.isEmpty) return;

    final file = result.files.first;
    setState(() {
      _pickedFile = file;
      _importPreview = null;
      _importError = null;
    });

    await _parseStatementPreview();
  }

  Future<void> _parseStatementPreview() async {
    final path = _pickedFile?.path;
    if (path == null || _selectedBankId == null) return;

    setState(() {
      _isParsingPreview = true;
      _importError = null;
      _importPreview = null;
    });

    try {
      final appData = context.read<AppDataProvider>();
      final importer = CsvTransactionImporter();
      final outcome = await importer.importStatement(
        filePath: path,
        selectedBankId: _selectedBankId!,
        expenseCategoryMap: appData.categoryNameToId,
        existingFingerprints: appData.existingImportFingerprints,
        bankHint: _selectedStatementFormat,
      );

      if (!mounted) return;
      setState(() {
        _importPreview = outcome;
        if (outcome.transactions.isEmpty && outcome.duplicateCount == 0) {
          _importError = 'No valid transactions found in this file.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _importError = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _isParsingPreview = false);
    }
  }

  Future<void> _commitStatementImport() async {
    if (_isSaving) return;
    final preview = _importPreview;
    if (preview == null || preview.transactions.isEmpty) {
      showToast('No new transactions to import.', isSuccess: false);
      return;
    }

    setState(() => _isSaving = true);
    try {
      final appData = context.read<AppDataProvider>();
      await appData.importExpensesBatch(preview.transactions);

      if (!mounted) return;
      final dupNote = preview.duplicateCount > 0
          ? ' (${preview.duplicateCount} duplicates skipped)'
          : '';
      showToast(
        '${preview.transactions.length} transactions imported$dupNote',
      );
      Navigator.of(context).pop(AppConstants.refresh);
    } catch (_) {
      showToast('Import failed. Please try again.', isSuccess: false);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickContact() async {
    final permission = await Permission.contacts.request();
    if (!mounted) return;

    if (!permission.isGranted) {
      showToast('Contacts permission denied', isSuccess: false);
      return;
    }

    final contacts = await FlutterContacts.getContacts(
      withProperties: true,
      withPhoto: false,
    );
    if (!mounted) return;

    final theme = Theme.of(context);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      builder: (sheetCtx) {
        List<Contact> filtered = contacts;
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SizedBox(
              height: MediaQuery.of(context).size.height * 0.78,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Select Contact', style: theme.textTheme.titleLarge),
                        IconButton(
                          icon: const Icon(FeatherIcons.x),
                          onPressed: () => Navigator.pop(sheetCtx),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      decoration: const InputDecoration(
                        labelText: 'Search Contact',
                        prefixIcon: Icon(FeatherIcons.search),
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (value) {
                        final q = value.toLowerCase();
                        setModalState(() {
                          filtered = contacts
                              .where((c) =>
                                  c.displayName.toLowerCase().contains(q))
                              .toList();
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final contact = filtered[index];
                        if (contact.phones.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        final phone = contact.phones.first.number
                            .replaceAll(RegExp(r'\s+'), '');
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                AppColors.secondaryGreen.withValues(alpha: 0.14),
                            child: Text(
                              contact.displayName.isNotEmpty
                                  ? contact.displayName[0].toUpperCase()
                                  : '?',
                              style: const TextStyle(
                                color: AppColors.secondaryGreen,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          title: Text(contact.displayName,
                              style: theme.textTheme.bodyLarge),
                          subtitle:
                              Text(phone, style: theme.textTheme.bodySmall),
                          onTap: () {
                            setState(() {
                              _selectedContactName = contact.displayName;
                              _selectedContactPhone = phone;
                            });
                            Navigator.pop(sheetCtx);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final appData = context.watch<AppDataProvider>();
    final userBanks = appData.userBanks;
    final categories = appData.categoryNames;

    final safeCategoryValue =
        categories.contains(_selectedExpenseCategory) ? _selectedExpenseCategory : null;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(FeatherIcons.x),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          _isEditMode ? 'Edit Transaction' : 'New Transaction',
          style: theme.textTheme.titleLarge,
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (!_isEditMode)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: CurvedToggleButton(
                  selectedIndex: _entryModeIndex,
                  labels: const [
                    AppConstants.manualToggle,
                    AppConstants.emiToggle,
                    AppConstants.csvToggle,
                  ],
                  onChanged: (idx) {
                    setState(() => _entryModeIndex = idx);
                  },
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  4,
                  16,
                  MediaQuery.of(context).viewInsets.bottom + 20,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_entryModeIndex == 0)
                        _buildManualFields(
                          theme,
                          custom,
                          categories,
                          safeCategoryValue,
                          appData,
                        )
                      else if (_entryModeIndex == 1)
                        _buildEmiFields(
                          theme,
                          custom,
                          categories,
                          safeCategoryValue,
                          appData,
                        )
                      else
                        _buildImportFields(theme, custom),

                      const SizedBox(height: 20),
                      Text(
                        (_entryModeIndex == 0 && _isCreditExpenseSelected) ||
                                (_entryModeIndex == 1 && _assignEmiToCard)
                            ? 'Settlement Bank (Deducted on Card Due Date)'
                            : (_isSelfTransferSelected
                                ? 'Source Bank Account'
                                : 'Bank Account'),
                        style: theme.textTheme.labelSmall,
                      ),
                      if (_entryModeIndex == 0 && _isCreditExpenseSelected)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Added to Credit Card bill now; selected bank is deducted on card due date or Early Pay.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      const SizedBox(height: 8),
                      if (userBanks.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: custom?.cardBackgroundColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: custom?.cardBorderColor ?? Colors.grey,
                            ),
                          ),
                          child: Text(
                            'No bank account found. Please add a bank from the Banks tab first.',
                            style: theme.textTheme.bodyMedium,
                          ),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: userBanks.map((bank) {
                            final isSelected = _selectedBankId == bank.bankId;
                            return AppAnimatedChip(
                              label: bank.name,
                              leading: BankBadge(
                                bankName: bank.name,
                                size: 22,
                                onDarkSurface: isSelected,
                              ),
                              selected: isSelected,
                              onTap: () {
                                setState(() {
                                  _selectedBankId = isSelected ? null : bank.bankId;
                                  if (_selectedTargetBankId == _selectedBankId) {
                                    _selectedTargetBankId = null;
                                  }
                                });
                                if (_entryModeIndex == 2 && _pickedFile != null) {
                                  _parseStatementPreview();
                                }
                              },
                            );
                          }).toList(),
                        ),
                      if (_isSelfTransferSelected) ...[
                        const SizedBox(height: 18),
                        Text(
                          'Target Bank Account',
                          style: theme.textTheme.labelSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Select the destination bank receiving this self transfer.',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        if (userBanks
                            .where((b) => b.bankId != _selectedBankId)
                            .isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: custom?.cardBackgroundColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: custom?.cardBorderColor ?? Colors.grey,
                              ),
                            ),
                            child: Text(
                              'Add another bank account in the Banks tab to make a self bank transfer.',
                              style: theme.textTheme.bodyMedium,
                            ),
                          )
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: userBanks
                                .where((b) => b.bankId != _selectedBankId)
                                .map((bank) {
                              final isSelected =
                                  _selectedTargetBankId == bank.bankId;
                              return AppAnimatedChip(
                                label: bank.name,
                                leading: BankBadge(
                                  bankName: bank.name,
                                  size: 22,
                                  onDarkSurface: isSelected,
                                ),
                                selected: isSelected,
                                onTap: () {
                                  setState(() {
                                    _selectedTargetBankId =
                                        isSelected ? null : bank.bankId;
                                  });
                                },
                              );
                            }).toList(),
                          ),
                      ],
                      if (_entryModeIndex == 0) ...[
                        const SizedBox(height: 18),
                        TextFormField(
                          controller: _noteController,
                          maxLength: 500,
                          minLines: 2,
                          maxLines: 4,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Note (Optional)',
                            hintText: 'Add notes for this transaction...',
                            alignLabelWithHint: true,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.secondaryGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _isSaving
                      ? null
                      : (_entryModeIndex == 0
                          ? (_isManualFormValid ? _submitManual : null)
                          : (_entryModeIndex == 1
                              ? (_isEmiFormValid ? _submitEmi : null)
                              : (_importPreview != null &&
                                      _importPreview!.transactions.isNotEmpty
                                  ? _commitStatementImport
                                  : null))),
                  child: _isSaving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _entryModeIndex == 0
                              ? (_isEditMode ? 'Update Transaction' : 'Save Transaction')
                              : (_entryModeIndex == 1
                                  ? 'Create EMI Plan'
                                  : (_importPreview != null &&
                                          _importPreview!.transactions.isNotEmpty
                                      ? 'Import ${_importPreview!.transactions.length} Transactions'
                                      : 'Select Statement to Import')),
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManualFields(
    ThemeData theme,
    AppThemeExtension? custom,
    List<String> categories,
    String? safeCategoryValue,
    AppDataProvider appData,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: _amountController,
          focusNode: _amountFocusNode,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          maxLength: 10,
          style: theme.textTheme.displayMedium,
          decoration: const InputDecoration(
            labelText: 'Amount',
            prefixText: '₹ ',
            counterText: '',
          ),
          validator: _validateAmount,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: AppDropdownField<String>(
                label: 'Category',
                value: safeCategoryValue,
                maxMenuHeight: 300,
                items: categories.map((name) {
                  return AppDropdownItem<String>(
                    value: name,
                    label: name,
                    leading: CategoryIconBadge(categoryName: name, size: 24),
                  );
                }).toList(),
                onChanged: (selectedName) {
                  final appData = context.read<AppDataProvider>();
                  setState(() {
                    _selectedExpenseCategory = selectedName;
                    _selectedExpenseCategoryId =
                        appData.categoryNameToId[selectedName];

                    if (_isEditMode) {
                      if (selectedName != AppConstants.otherCategory) {
                        _expenseController.text = selectedName;
                      } else if (_expenseController.text.isEmpty ||
                          categories.contains(_expenseController.text)) {
                        _expenseController.clear();
                      }
                    }

                    if (selectedName.toLowerCase() ==
                        AppConstants.salaryCategory.toLowerCase()) {
                      _selectedTransactionType =
                          AppConstants.transactionTypeDeposit;
                      _selectedContactName = null;
                      _selectedContactPhone = null;
                    } else if (selectedName.toLowerCase() ==
                        AppConstants.selfTransferCategory.toLowerCase()) {
                      _selectedTransactionType =
                          AppConstants.transactionTypeTransfer;
                      _selectedContactName = null;
                      _selectedContactPhone = null;
                      if (_selectedTargetBankId == null ||
                          _selectedTargetBankId == _selectedBankId) {
                        final other = appData.userBanks
                            .where((b) => b.bankId != _selectedBankId)
                            .firstOrNull;
                        _selectedTargetBankId = other?.bankId;
                      }
                    }
                  });
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppDropdownField<String>(
                label: 'Type',
                value: _selectedTransactionType,
                enabled: !_isSalaryCategorySelected && !_isSelfTransferSelected,
                maxMenuHeight: 240,
                items: _transactionTypes.map((type) {
                  return AppDropdownItem<String>(
                    value: type,
                    label: type,
                  );
                }).toList(),
                onChanged: (val) {
                  setState(() {
                    _selectedTransactionType = val;
                    if (_isCreditExpenseSelected &&
                        (_selectedCreditCardId == null ||
                            _selectedCreditCardId!.isEmpty) &&
                        appData.creditCards.isNotEmpty) {
                      _selectedCreditCardId = appData.creditCards.first.id;
                    }
                  });
                },
              ),
            ),
          ],
        ),
        if (!_isSalaryCategorySelected && !_isSelfTransferSelected) ...[
          const SizedBox(height: 14),
          Material(
            color: custom?.chipBackgroundColor ?? theme.cardColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: _isCreditExpenseSelected
                    ? AppColors.purple.withValues(alpha: 0.6)
                    : (custom?.cardBorderColor ?? Colors.grey),
                width: 0.7,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Pay via Credit Card',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    _isCreditExpenseSelected
                        ? 'Deducts from bank on card due date or Early Pay'
                        : 'Charge this expense to a credit card',
                    style: theme.textTheme.bodySmall,
                  ),
                  value: _isCreditExpenseSelected,
                  activeThumbColor: AppColors.purple,
                  onChanged: (useCard) {
                    setState(() {
                      _selectedTransactionType = useCard
                          ? AppConstants.transactionTypeCreditExpense
                          : AppConstants.transactionTypeWithdraw;
                      if (useCard &&
                          (_selectedCreditCardId == null ||
                              _selectedCreditCardId!.isEmpty) &&
                          appData.creditCards.isNotEmpty) {
                        _selectedCreditCardId = appData.creditCards.first.id;
                      }
                    });
                  },
                ),
                if (_isCreditExpenseSelected)
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: appData.creditCards.isEmpty
                              ? Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: custom?.cardBackgroundColor,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: custom?.cardBorderColor ??
                                          Colors.grey,
                                      width: 0.7,
                                    ),
                                  ),
                                  child: Text(
                                    'No credit cards added yet',
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                )
                              : AppDropdownField<String>(
                                  label: 'Credit Card',
                                  value: appData.creditCards.any(
                                          (c) => c.id == _selectedCreditCardId)
                                      ? _selectedCreditCardId
                                      : appData.creditCards.first.id,
                                  items: appData.creditCards
                                      .map(
                                        (c) => AppDropdownItem<String>(
                                          value: c.id,
                                          label:
                                              '${c.cardName} (${c.issuerName})',
                                          leading: const Icon(
                                            FeatherIcons.creditCard,
                                            size: 20,
                                            color: AppColors.purple,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (cardId) {
                                    final card = appData.creditCardById(cardId);
                                    setState(() {
                                      _selectedCreditCardId = cardId;
                                      if (card != null &&
                                          card.defaultSettlementBankId
                                              .isNotEmpty &&
                                          appData.userBanks.any((b) =>
                                              b.bankId ==
                                              card.defaultSettlementBankId)) {
                                        _selectedBankId =
                                            card.defaultSettlementBankId;
                                      }
                                    });
                                  },
                                ),
                        ),
                        const SizedBox(width: 8),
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
                          icon: const Icon(FeatherIcons.creditCard, size: 17),
                          label: const Text('Add'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        TextFormField(
          controller: _expenseController,
          focusNode: _expenseFocusNode,
          maxLength: 40,
          decoration: InputDecoration(
            labelText: 'Title / Particulars',
            hintText: !_isEditMode
                ? (_selectedExpenseCategory ?? AppConstants.otherCategory)
                : null,
            floatingLabelBehavior: !_isEditMode
                ? FloatingLabelBehavior.always
                : FloatingLabelBehavior.auto,
            counterText: '',
          ),
          validator: _validateExpenseTitle,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(FeatherIcons.calendar, size: 17),
                label: Text(
                  DateFormat('dd MMM yyyy').format(_selectedDate),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed:
                    (_isSalaryCategorySelected || _isSelfTransferSelected)
                        ? null
                        : _pickContact,
                icon: const Icon(FeatherIcons.user, size: 17),
                label: Text(
                  _selectedContactName ?? 'Add Contact',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        if (_selectedContactName != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Chip(
              label: Text('$_selectedContactName (${_selectedContactPhone ?? ''})'),
              onDeleted: () {
                setState(() {
                  _selectedContactName = null;
                  _selectedContactPhone = null;
                });
              },
            ),
          ),
      ],
    );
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

  Widget _buildEmiFields(
    ThemeData theme,
    AppThemeExtension? custom,
    List<String> categories,
    String? safeCategoryValue,
    AppDataProvider appData,
  ) {
    void updateMonthlyFromTotal() {
      final total = double.tryParse(_emiTotalAmountController.text.trim()) ?? 0;
      if (total > 0 && _emiTenureMonths > 0) {
        _emiMonthlyAmountController.text =
            (total / _emiTenureMonths).toStringAsFixed(0);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _emiTotalAmountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Total Purchase',
                  prefixText: '₹ ',
                ),
                onChanged: (_) {
                  updateMonthlyFromTotal();
                  setState(() {});
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _emiMonthlyAmountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Monthly EMI',
                  prefixText: '₹ ',
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: AppDropdownField<int>(
                label: 'Tenure',
                value: _emiTenureMonths,
                items: const [3, 6, 9, 12, 18, 24, 36]
                    .map((m) => AppDropdownItem(value: m, label: '$m Months'))
                    .toList(),
                onChanged: (m) {
                  setState(() => _emiTenureMonths = m);
                  updateMonthlyFromTotal();
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppDropdownField<int>(
                label: 'EMI Day',
                value: _emiDayOfMonth,
                items: List.generate(
                  31,
                  (i) => AppDropdownItem(value: i + 1, label: _ordinalDay(i + 1)),
                ),
                onChanged: (d) => setState(() => _emiDayOfMonth = d),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: AppDropdownField<String>(
                label: 'Category',
                value: safeCategoryValue,
                maxMenuHeight: 280,
                items: categories
                    .map(
                      (c) => AppDropdownItem<String>(
                        value: c,
                        label: c,
                        leading: CategoryIconBadge(categoryName: c, size: 22),
                      ),
                    )
                    .toList(),
                onChanged: (selectedName) {
                  setState(() {
                    _selectedExpenseCategory = selectedName;
                    _selectedExpenseCategoryId =
                        appData.categoryNameToId[selectedName];
                    if (_isEditMode &&
                        (_expenseController.text.isEmpty ||
                            categories.contains(_expenseController.text))) {
                      _expenseController.text = '$selectedName EMI';
                    }
                  });
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(FeatherIcons.calendar, size: 17),
                label: Text(DateFormat('dd MMM yy').format(_selectedDate)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _expenseController,
          maxLength: 40,
          decoration: InputDecoration(
            labelText: 'EMI Plan Title',
            hintText: '${_selectedExpenseCategory ?? 'Expense'} EMI',
            floatingLabelBehavior: !_isEditMode
                ? FloatingLabelBehavior.always
                : FloatingLabelBehavior.auto,
            counterText: '',
          ),
          onChanged: (_) => setState(() {}),
        ),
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Assign against Credit Card'),
                subtitle: Text(
                  _assignEmiToCard
                      ? 'Posts EMI onto Credit Card instead of instant bank debit'
                      : 'Normal EMI deducted directly from bank each month',
                  style: theme.textTheme.bodySmall,
                ),
                value: _assignEmiToCard,
                activeThumbColor: AppColors.secondaryGreen,
                onChanged: (v) => setState(() {
                  _assignEmiToCard = v;
                  if (v &&
                      (_selectedCreditCardId == null ||
                          _selectedCreditCardId!.isEmpty) &&
                      appData.creditCards.isNotEmpty) {
                    _selectedCreditCardId = appData.creditCards.first.id;
                  }
                }),
              ),
              if (_assignEmiToCard) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: appData.creditCards.isEmpty
                            ? Text(
                                'No cards added yet',
                                style: theme.textTheme.bodySmall,
                              )
                            : AppDropdownField<String>(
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
                                onChanged: (id) =>
                                    setState(() => _selectedCreditCardId = id),
                              ),
                      ),
                      const SizedBox(width: 8),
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
                        icon: const Icon(FeatherIcons.creditCard, size: 17),
                        label: const Text('Add'),
                      ),
                    ],
                  ),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Auto-post monthly EMI'),
                value: _emiAutoPost,
                activeThumbColor: AppColors.secondaryGreen,
                onChanged: (v) => setState(() => _emiAutoPost = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Post 1st EMI installment now'),
                value: _emiPostFirstNow,
                activeThumbColor: AppColors.secondaryGreen,
                onChanged: (v) => setState(() => _emiPostFirstNow = v),
              ),
            ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildImportFields(ThemeData theme, AppThemeExtension? custom) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppDropdownField<BankStatementFormat>(
          label: 'Statement Bank Format',
          value: _selectedStatementFormat,
          maxMenuHeight: 300,
          items: BankStatementFormat.values
              .map((fmt) => AppDropdownItem(value: fmt, label: fmt.label))
              .toList(),
          onChanged: (fmt) {
            setState(() => _selectedStatementFormat = fmt);
            if (_pickedFile != null) _parseStatementPreview();
          },
        ),
        const SizedBox(height: 14),
        InkWell(
          onTap: _pickAndParseStatement,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: custom?.cardBackgroundColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.secondaryGreen.withValues(alpha: 0.6),
                width: 1.2,
              ),
            ),
            child: _pickedFile == null
                ? Column(
                    children: [
                      const Icon(
                        FeatherIcons.upload,
                        size: 36,
                        color: AppColors.secondaryGreen,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Select Bank Statement (CSV or Excel .xlsx / .xls)',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Supports HDFC, ICICI, Federal, Kotak, SBI, Canara, Axis & more',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  )
                : Row(
                    children: [
                      const Icon(
                        FeatherIcons.fileText,
                        color: AppColors.secondaryGreen,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _pickedFile!.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyLarge
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              'Tap to choose a different file',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(FeatherIcons.x),
                        onPressed: () {
                          setState(() {
                            _pickedFile = null;
                            _importPreview = null;
                            _importError = null;
                          });
                        },
                      ),
                    ],
                  ),
          ),
        ),
        if (_isParsingPreview)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (_importError != null)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
            ),
            child: Text(
              _importError!,
              style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.danger),
            ),
          ),
        if (_importPreview != null) _buildImportPreviewCard(theme, custom, _importPreview!),
      ],
    );
  }

  Widget _buildImportPreviewCard(
    ThemeData theme,
    AppThemeExtension? custom,
    StatementImportOutcome preview,
  ) {
    final inr = NumberFormat.currency(
      locale: AppConstants.englishIndiaLocale,
      symbol: AppConstants.rupeesSymbol,
      decimalDigits: 0,
    );

    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: custom?.cardBackgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: custom?.cardBorderColor ?? Colors.grey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Detected: ${preview.detectedBankFormat}',
                style: theme.textTheme.bodyLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.secondaryGreen.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${preview.transactions.length} new',
                  style: const TextStyle(
                    color: AppColors.secondaryGreen,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Debit: ${inr.format(preview.totalDebit)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  'Credit: ${inr.format(preview.totalCredit)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.secondaryGreen,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (preview.duplicateCount > 0) ...[
            const SizedBox(height: 4),
            Text(
              '${preview.duplicateCount} already-imported transactions skipped automatically.',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (preview.transactions.isNotEmpty) ...[
            const Divider(height: 18),
            ...preview.transactions.take(4).map((tx) {
              final amt = (tx[FirebaseConstants.amountField] as double?) ?? 0;
              final isCr = tx[FirebaseConstants.transactionTypeField] ==
                  AppConstants.transactionTypeDeposit;
              final dt = tx[FirebaseConstants.timestampField] as DateTime;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Text(
                      DateFormat('dd/MM').format(dt),
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tx[FirebaseConstants.expenseField]?.toString() ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      '${isCr ? '+' : '-'}${inr.format(amt)}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isCr ? AppColors.secondaryGreen : AppColors.danger,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

Future<String> openFullScreenModal(
  BuildContext context,
  String? expenseId,
  Map<String, dynamic>? expense,
) async {
  if (expenseId == null && context.read<AppDataProvider>().userBanks.isEmpty) {
    showToast('Please add a bank account first', isSuccess: false);
    return '';
  }
  final result = await Navigator.of(context).push(
    PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) {
        return FullScreenModal(expense: expense, expenseId: expenseId);
      },
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(0, 1);
        const end = Offset.zero;
        final tween = Tween(begin: begin, end: end)
            .chain(CurveTween(curve: Curves.easeOutCubic));
        return SlideTransition(
          position: animation.drive(tween),
          child: child,
        );
      },
      transitionDuration: const Duration(milliseconds: 520),
      reverseTransitionDuration: const Duration(milliseconds: 420),
    ),
  );

  return result ?? '';
}
