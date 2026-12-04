import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/services/account_backup_service.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:provider/provider.dart';

class BackupRestoreDialog extends StatefulWidget {
  const BackupRestoreDialog({super.key});

  @override
  State<BackupRestoreDialog> createState() => _BackupRestoreDialogState();
}

class _BackupRestoreDialogState extends State<BackupRestoreDialog> {
  final AccountBackupService _backupService = AccountBackupService();

  bool _isExporting = false;
  bool _isImporting = false;
  bool _replaceExisting = true;
  AccountBackupPayload? _pendingImport;
  String? _errorText;

  Future<void> _exportBackup({required bool shareSheet}) async {
    if (_isExporting || _isImporting) return;
    final appData = context.read<AppDataProvider>();
    final themeManager = context.read<ThemeManager>();

    setState(() {
      _isExporting = true;
      _errorText = null;
    });

    try {
      final bytes = await appData.exportFullAccountBackupBytes(
        themeModeName: themeManager.themeMode.name,
      );
      final path = await _backupService.exportBackupFile(
        bytes: bytes,
        shareViaSheet: shareSheet,
      );
      if (!mounted) return;
      final fileName = path.split(RegExp(r'[\\/]')).last;
      showToast('Backup exported: $fileName');
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorText = 'Export failed: $e';
        });
      }
      showToast('Failed to export backup.', isSuccess: false);
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _pickBackupFile() async {
    if (_isExporting || _isImporting) return;
    setState(() => _errorText = null);

    try {
      final parsed = await _backupService.pickAndParseBackupFile();
      if (parsed == null || !mounted) return;
      setState(() => _pendingImport = parsed);
    } on FormatException catch (e) {
      if (mounted) {
        setState(() => _errorText = e.message);
      }
      showToast(e.message, isSuccess: false);
    } catch (e) {
      if (mounted) {
        setState(() => _errorText = 'Could not read backup file.');
      }
      showToast('Could not read backup file.', isSuccess: false);
    }
  }

  Future<void> _confirmImport() async {
    final payload = _pendingImport;
    if (payload == null || _isImporting || _isExporting) return;

    final appData = context.read<AppDataProvider>();
    final themeManager = context.read<ThemeManager>();

    setState(() {
      _isImporting = true;
      _errorText = null;
    });

    try {
      await appData.importFullAccountBackup(
        payload,
        replaceExisting: _replaceExisting,
      );

      final prefTheme = payload.preferences['themeMode']?.toString();
      if (prefTheme == ThemeMode.dark.name) {
        themeManager.setThemeMode(ThemeMode.dark);
      } else if (prefTheme == ThemeMode.light.name) {
        themeManager.setThemeMode(ThemeMode.light);
      }

      if (!mounted) return;
      showToast(
        'Imported ${payload.totalDocumentCount} records seamlessly!',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _errorText = 'Restore failed: $e');
      }
      showToast('Restore failed. Please retry.', isSuccess: false);
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final appData = context.watch<AppDataProvider>();

    return CommonDialog(
      title: 'Backup & Restore',
      cancelText: 'Close',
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Signed in as',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    appData.userEmail.isNotEmpty
                        ? appData.userEmail
                        : 'Not signed in',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _countPill('${appData.userBanks.length} Banks'),
                      _countPill('${appData.creditCards.length} Cards'),
                      _countPill('${appData.emiPlans.length} EMIs'),
                      _countPill('${appData.expenses.length} Txns'),
                      _countPill('${appData.salaries.length} Salaries'),
                      _countPill('${appData.reminders.length} Reminders'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Export full account section
            Text('EXPORT ALL ACCOUNT DATA', style: theme.textTheme.labelSmall),
            const SizedBox(height: 6),
            Text(
              'Creates a complete .mactrack backup containing every bank, credit card, EMI, transaction, salary schedule, reminder, and setting.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: (_isExporting || _isImporting)
                        ? null
                        : () => _exportBackup(shareSheet: false),
                    icon: _isExporting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_alt_rounded, size: 18),
                    label: Text(_isExporting ? 'Exporting...' : 'Save .mactrack'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: (_isExporting || _isImporting)
                      ? null
                      : () => _exportBackup(shareSheet: true),
                  icon: const Icon(Icons.share_rounded, size: 17),
                  label: const Text('Share'),
                ),
              ],
            ),

            const SizedBox(height: 18),
            const Divider(height: 1),
            const SizedBox(height: 16),

            // Import into account section
            Text('RESTORE / IMPORT TO ACCOUNT', style: theme.textTheme.labelSmall),
            const SizedBox(height: 6),
            Text(
              'Import a .mactrack file exported from another account to restore all records with zero data loss.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed:
                    (_isExporting || _isImporting) ? null : _pickBackupFile,
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: Text(
                  _pendingImport == null
                      ? 'Choose .mactrack Backup File'
                      : 'Choose Different File',
                ),
              ),
            ),

            if (_pendingImport != null) ...[
              const SizedBox(height: 12),
              _buildImportPreview(theme, custom, _pendingImport!),
            ],

            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildImportPreview(
    ThemeData theme,
    AppThemeExtension? custom,
    AccountBackupPayload payload,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.secondaryGreen.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.secondaryGreen.withValues(alpha: 0.4),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ready to Restore (${payload.totalDocumentCount} records)',
            style: theme.textTheme.titleMedium?.copyWith(
              color: AppColors.secondaryGreen,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'From: ${payload.sourceEmail.isEmpty ? 'Unknown' : payload.sourceEmail}\nExported: ${DateFormat('dd MMM yyyy, hh:mm a').format(payload.exportedAt)}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _countPill(
                '${payload.countFor(FirebaseConstants.userBankCollection)} Banks',
              ),
              _countPill(
                '${payload.countFor(FirebaseConstants.creditCardsCollection)} Cards',
              ),
              _countPill(
                '${payload.countFor(FirebaseConstants.emiPlansCollection)} EMIs',
              ),
              _countPill(
                '${payload.countFor(FirebaseConstants.expenseCollection)} Txns',
              ),
              _countPill(
                '${payload.countFor(FirebaseConstants.salariesCollection)} Salaries',
              ),
              _countPill(
                '${payload.countFor(FirebaseConstants.remindersCollection)} Reminders',
              ),
            ],
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Replace existing account data',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              _replaceExisting
                  ? 'Recommended for transferring cleanly to a new account'
                  : 'Merges imported records alongside existing data',
              style: theme.textTheme.bodySmall,
            ),
            value: _replaceExisting,
            activeThumbColor: AppColors.secondaryGreen,
            onChanged: (v) => setState(() => _replaceExisting = v),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isImporting ? null : _confirmImport,
              icon: _isImporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.restore_rounded, size: 18),
              label: Text(
                _isImporting
                    ? 'Restoring Data...'
                    : (_replaceExisting
                        ? 'Replace & Restore All Data'
                        : 'Merge Into This Account'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _countPill(String text) {
    final custom = Theme.of(context).extension<AppThemeExtension>();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: custom?.cardBackgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: custom?.cardBorderColor ?? Colors.grey,
          width: 0.6,
        ),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}

