import 'package:firebase_auth/firebase_auth.dart';
import 'package:feather_icons/feather_icons.dart';
import 'package:flutter/material.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/services/firebase_service.dart';
import 'package:mac_track/ui/components/animated_chip.dart';
import 'package:mac_track/ui/components/app_icons.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:provider/provider.dart';

class AddBankDialog extends StatefulWidget {
  final List<Map<String, dynamic>> userBanks;

  const AddBankDialog({super.key, required this.userBanks});

  @override
  AddBankDialogState createState() => AddBankDialogState();
}

class AddBankDialogState extends State<AddBankDialog> {
  final _formKey = GlobalKey<FormState>();
  String? _selectedBankId;
  bool _isPrimary = false;
  bool _isSaving = false;
  late FocusNode _bankIdFocusNode;
  final TextEditingController _bankIdController = TextEditingController();
  final FirebaseService _firebaseService = FirebaseService();

  @override
  void initState() {
    super.initState();
    _bankIdFocusNode = FocusNode();
    final existingCount = widget.userBanks
        .where((b) => b[FirebaseConstants.primaryIdField] != 'add')
        .length;
    _isPrimary = existingCount == 0;
  }

  @override
  void dispose() {
    _bankIdFocusNode.dispose();
    _bankIdController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;

    if (_selectedBankId == null) {
      showToast('Please select a bank.', isSuccess: false);
      return;
    }

    if (!(_formKey.currentState?.validate() ?? true)) {
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    final userEmail = user?.email ?? '';
    if (userEmail.isEmpty) {
      showToast('User not signed in.', isSuccess: false);
      return;
    }

    final bankName = _selectedBankId == AppConstants.otherCategory
        ? _bankIdController.text.trim()
        : _selectedBankId!;

    setState(() => _isSaving = true);

    try {
      final now = DateTime.now();
      final documentId = '${now.toIso8601String()}_$bankName';

      if (_isPrimary) {
        for (final bank in widget.userBanks) {
          if (bank[FirebaseConstants.primaryIdField] != 'add' &&
              bank[FirebaseConstants.isPrimaryField] == true) {
            final docId = bank[FirebaseConstants.documentIdField]?.toString();
            if (docId != null && docId.isNotEmpty) {
              await _firebaseService.updateDocumentFieldString(
                userEmail,
                FirebaseConstants.userBankCollection,
                docId,
                FirebaseConstants.isPrimaryField,
                false,
              );
            }
          }
        }
      }

      final bankData = {
        FirebaseConstants.isPrimaryField: _isPrimary,
        FirebaseConstants.timestampField: now,
        FirebaseConstants.bankIdField: _selectedBankId,
        FirebaseConstants.bankNameField: bankName,
      };

      await _firebaseService.addData(
        userEmail,
        documentId,
        bankData,
        FirebaseConstants.userBankCollection,
      );

      if (!mounted) return;
      Navigator.of(context).pop('Add');
    } catch (e) {
      showToast('Failed to add bank. Please try again.', isSuccess: false);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final customTheme = theme.extension<AppThemeExtension>();
    final masterBanks = context.watch<AppDataProvider>().availableMasterBanks;

    final existingBankCount = widget.userBanks
        .where((b) => b[FirebaseConstants.primaryIdField] != 'add')
        .length;

    return CommonDialog(
      title: 'Add Bank',
      primaryActionText: _isSaving ? 'Adding...' : 'Add',
      onPrimaryAction: _isSaving ? null : _submit,
      cancelText: 'Cancel',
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
              if (existingBankCount > 0)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  inactiveTrackColor: customTheme?.chipBackgroundColor,
                  activeThumbColor: AppColors.primaryGreen,
                  title: Text(
                    'Set as Primary Bank',
                    style: theme.textTheme.bodyLarge,
                  ),
                  value: _isPrimary,
                  onChanged: (value) {
                    setState(() => _isPrimary = value);
                  },
                ),
              const SizedBox(height: 8),
              Text(
                'Choose Bank',
                style: theme.textTheme.labelSmall,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ...masterBanks.entries.map((entry) {
                    final bankName =
                        (entry.value[FirebaseConstants.nameField] ?? entry.key)
                            .toString();
                    final isSelected = _selectedBankId == entry.key;

                    return AppAnimatedChip(
                      label: bankName,
                      leading: BankBadge(
                        bankName: bankName,
                        size: 22,
                        onDarkSurface: isSelected,
                      ),
                      selected: isSelected,
                      onTap: () {
                        setState(() {
                          _selectedBankId = isSelected ? null : entry.key;
                        });
                      },
                    );
                  }),
                  AppAnimatedChip(
                    label: 'Other',
                    leading: Icon(
                      FeatherIcons.briefcase,
                      size: 16,
                      color: _selectedBankId == AppConstants.otherCategory
                          ? Colors.white
                          : theme.iconTheme.color,
                    ),
                    selected: _selectedBankId == AppConstants.otherCategory,
                    onTap: () {
                      setState(() {
                        _selectedBankId =
                            _selectedBankId == AppConstants.otherCategory
                                ? null
                                : AppConstants.otherCategory;
                      });
                    },
                  ),
                ],
              ),
              if (_selectedBankId == AppConstants.otherCategory)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: TextFormField(
                    controller: _bankIdController,
                    focusNode: _bankIdFocusNode,
                    maxLength: 20,
                    decoration: const InputDecoration(
                      labelText: 'Custom Bank Name',
                      prefixIcon: Icon(FeatherIcons.briefcase),
                    ),
                    cursorColor: AppColors.secondaryGreen,
                    validator: (value) {
                      if (_selectedBankId == AppConstants.otherCategory) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter bank name';
                        }
                        if (!RegExp(r'^[a-zA-Z0-9 ]+$').hasMatch(value.trim())) {
                          return 'Use letters, numbers, or spaces only';
                        }
                      }
                      return null;
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
