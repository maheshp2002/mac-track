import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/services/csv_transaction_importer.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/curved_toggle_button.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/theme.dart';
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

  late FocusNode _amountFocusNode;
  late FocusNode _expenseFocusNode;

  String? _selectedBankId;
  String? _selectedExpenseCategory;
  String? _selectedExpenseCategoryId;
  String _selectedTransactionType = AppConstants.transactionTypeWithdraw;
  DateTime _selectedDate = DateTime.now();

  String? _selectedContactName;
  String? _selectedContactPhone;

  int _entryModeIndex = 0; // 0 = Manual, 1 = Statement Import
  bool _isSaving = false;
  bool _initializedFromProvider = false;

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
  ];

  bool get _isEditMode =>
      widget.expenseId != null && widget.expense != null;

  bool get _isSalaryCategorySelected =>
      (_selectedExpenseCategory ?? '').toLowerCase() ==
      AppConstants.salaryCategory.toLowerCase();

  bool get _isManualFormValid {
    final amt = num.tryParse(_amountController.text.trim());
    if (amt == null || amt <= 0) return false;
    if (_selectedBankId == null || _selectedBankId!.isEmpty) return false;
    if (_selectedExpenseCategory == AppConstants.otherCategory &&
        _expenseController.text.trim().isEmpty) {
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
    } else {
      if (categoryNames.isNotEmpty) {
        _selectedExpenseCategory = categoryNames.first;
        _selectedExpenseCategoryId = categoryMap[categoryNames.first];
        _expenseController.text = categoryNames.first;
      }
      _selectedBankId = appData.selectedBankId ??
          appData.primaryBank?.bankId ??
          (appData.userBanks.isNotEmpty ? appData.userBanks.first.bankId : null);
    }
  }

  @override
  void dispose() {
    _amountFocusNode.dispose();
    _expenseFocusNode.dispose();
    _amountController.dispose();
    _expenseController.dispose();
    super.dispose();
  }

  String? _validateAmount(String? value) {
    if (value == null || value.trim().isEmpty) return 'Enter an amount';
    final n = num.tryParse(value.trim());
    if (n == null || n <= 0) return 'Enter a valid amount';
    return null;
  }

  String? _validateExpenseTitle(String? value) {
    if (_selectedExpenseCategory == AppConstants.otherCategory &&
        (value == null || value.trim().isEmpty)) {
      return 'Enter a description';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 365)),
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

    final expenseData = <String, dynamic>{
      FirebaseConstants.amountField: amount,
      FirebaseConstants.bankIdField: _selectedBankId,
      FirebaseConstants.expenseField: title,
      FirebaseConstants.transactionTypeField: _selectedTransactionType,
      FirebaseConstants.expenseCategoryField: categoryId,
      FirebaseConstants.timestampField: _selectedDate,
      FirebaseConstants.updatedAtField: DateTime.now(),
    };

    if (_selectedContactPhone != null && _selectedContactName != null) {
      expenseData[FirebaseConstants.counterpartyNameField] =
          _selectedContactName;
      expenseData[FirebaseConstants.counterpartyPhoneField] =
          _selectedContactPhone;
    } else if (_isEditMode) {
      expenseData[FirebaseConstants.counterpartyNameField] = null;
      expenseData[FirebaseConstants.counterpartyPhoneField] = null;
    }

    setState(() => _isSaving = true);
    try {
      await context.read<AppDataProvider>().addOrUpdateExpense(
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
                          icon: const Icon(Icons.close),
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
                        prefixIcon: Icon(Icons.search_rounded),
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
          icon: const Icon(Icons.close_rounded),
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
                        )
                      else
                        _buildImportFields(theme, custom),

                      const SizedBox(height: 20),
                      Text('Bank Account', style: theme.textTheme.labelSmall),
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
                            return ChoiceChip(
                              showCheckmark: false,
                              avatar: BankBadge(
                                bankName: bank.name,
                                size: 24,
                                onDarkSurface: isSelected,
                              ),
                              label: Text(bank.name),
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : theme.textTheme.bodyLarge?.color,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                              selectedColor: AppColors.secondaryGreen,
                              backgroundColor: custom?.chipBackgroundColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              selected: isSelected,
                              onSelected: (selected) {
                                setState(() {
                                  _selectedBankId = selected ? bank.bankId : null;
                                });
                                if (_entryModeIndex == 1 && _pickedFile != null) {
                                  _parseStatementPreview();
                                }
                              },
                            );
                          }).toList(),
                        ),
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
                          : (_importPreview != null &&
                                  _importPreview!.transactions.isNotEmpty
                              ? _commitStatementImport
                              : null)),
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
                              : (_importPreview != null &&
                                      _importPreview!.transactions.isNotEmpty
                                  ? 'Import ${_importPreview!.transactions.length} Transactions'
                                  : 'Select Statement to Import'),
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
            border: OutlineInputBorder(),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: AppColors.secondaryGreen, width: 1.5),
            ),
          ),
          validator: _validateAmount,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                key: ValueKey('cat_$safeCategoryValue'),
                initialValue: safeCategoryValue,
                dropdownColor: theme.dialogTheme.backgroundColor,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(),
                ),
                items: categories.map((name) {
                  return DropdownMenuItem<String>(
                    value: name,
                    child: Row(
                      children: [
                        CategoryIconBadge(categoryName: name, size: 24),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            name,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (selectedName) {
                  if (selectedName == null) return;
                  final appData = context.read<AppDataProvider>();
                  setState(() {
                    _selectedExpenseCategory = selectedName;
                    _selectedExpenseCategoryId =
                        appData.categoryNameToId[selectedName];

                    if (selectedName != AppConstants.otherCategory) {
                      _expenseController.text = selectedName;
                    } else if (_expenseController.text.isEmpty ||
                        categories.contains(_expenseController.text)) {
                      _expenseController.clear();
                    }

                    if (selectedName.toLowerCase() ==
                        AppConstants.salaryCategory.toLowerCase()) {
                      _selectedTransactionType =
                          AppConstants.transactionTypeDeposit;
                      _selectedContactName = null;
                      _selectedContactPhone = null;
                    }
                  });
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                key: ValueKey('type_$_selectedTransactionType'),
                initialValue: _selectedTransactionType,
                dropdownColor: theme.dialogTheme.backgroundColor,
                decoration: const InputDecoration(
                  labelText: 'Type',
                  border: OutlineInputBorder(),
                ),
                items: _transactionTypes.map((type) {
                  return DropdownMenuItem<String>(
                    value: type,
                    child: Text(type, style: theme.textTheme.bodyMedium),
                  );
                }).toList(),
                onChanged: _isSalaryCategorySelected
                    ? null
                    : (val) {
                        if (val != null) {
                          setState(() => _selectedTransactionType = val);
                        }
                      },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _expenseController,
          focusNode: _expenseFocusNode,
          maxLength: 40,
          decoration: const InputDecoration(
            labelText: 'Title / Particulars',
            counterText: '',
            border: OutlineInputBorder(),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: AppColors.secondaryGreen, width: 1.5),
            ),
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
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.calendar_today_rounded, size: 18),
                label: Text(
                  DateFormat('dd MMM yyyy').format(_selectedDate),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isSalaryCategorySelected ? null : _pickContact,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.person_outline_rounded, size: 18),
                label: Text(
                  _selectedContactName ?? 'Add Contact',
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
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

  Widget _buildImportFields(ThemeData theme, AppThemeExtension? custom) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Statement Bank Format', style: theme.textTheme.labelSmall),
        const SizedBox(height: 8),
        DropdownButtonFormField<BankStatementFormat>(
          initialValue: _selectedStatementFormat,
          dropdownColor: theme.dialogTheme.backgroundColor,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          ),
          items: BankStatementFormat.values.map((fmt) {
            return DropdownMenuItem(
              value: fmt,
              child: Text(fmt.label, style: theme.textTheme.bodyMedium),
            );
          }).toList(),
          onChanged: (fmt) {
            if (fmt == null) return;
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
                        Icons.upload_file_rounded,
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
                        Icons.table_chart_rounded,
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
                        icon: const Icon(Icons.close_rounded),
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
