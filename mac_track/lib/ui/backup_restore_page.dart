import 'package:feather_icons/feather_icons.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/services/account_backup_service.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/animated_entrance.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:provider/provider.dart';

class BackupRestorePage extends StatefulWidget {
  const BackupRestorePage({super.key});

  @override
  State<BackupRestorePage> createState() => _BackupRestorePageState();
}

class _BackupRestorePageState extends State<BackupRestorePage> {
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
      final result = await _backupService.exportBackupFile(
        bytes: bytes,
        shareViaSheet: shareSheet,
      );
      if (!mounted) return;
      if (result == null) {
        // User cancelled file save picker
        return;
      }
      showToast(
        result.shared
            ? 'Backup ready to share: ${result.fileName}'
            : 'Backup saved: ${result.fileName}',
      );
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
    } catch (_) {
      if (mounted) {
        setState(() => _errorText = 'Could not read backup file.');
      }
      showToast('Could not read backup file.', isSuccess: false);
    }
  }

  Future<void> _confirmImport() async {
    final payload = _pendingImport;
    if (payload == null || _isImporting || _isExporting) return;

    if (_replaceExisting) {
      final theme = Theme.of(context);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => CommonDialog(
          title: 'Replace & Restore Data',
          isDestructive: true,
          primaryActionText: 'Replace & Restore',
          cancelText: 'Cancel',
          body: Text(
            'This will replace all existing banks, credit cards, EMIs, transactions, salaries, and reminders in this account with the backup (${payload.totalDocumentCount} records). Continue?',
            style: theme.textTheme.bodyLarge,
          ),
          onPrimaryAction: () => Navigator.of(ctx).pop(true),
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    final appData = context.read<AppDataProvider>();
    final themeManager = context.read<ThemeManager>();

    setState(() {
      _isImporting = true;
      _errorText = null;
    });

    try {
      final scheduledReminders = await appData.importFullAccountBackup(
        payload,
        replaceExisting: _replaceExisting,
      );

      final prefTheme = payload.preferences['themeMode']?.toString();
      if (prefTheme == ThemeMode.dark.name) {
        themeManager.setThemeMode(ThemeMode.dark);
      } else if (prefTheme == ThemeMode.light.name) {
        themeManager.setThemeMode(ThemeMode.light);
      } else if (prefTheme == ThemeMode.system.name) {
        themeManager.setThemeMode(ThemeMode.system);
      }

      if (!mounted) return;
      final reminderNote = scheduledReminders > 0
          ? ' & scheduled $scheduledReminders system reminder${scheduledReminders == 1 ? '' : 's'}'
          : '';
      showToast(
        'Imported ${payload.totalDocumentCount} records$reminderNote!',
      );
      setState(() => _pendingImport = null);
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
    final themeMode = context.watch<ThemeManager>().themeMode;
    final appData = context.watch<AppDataProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text('Backup & Restore', style: theme.textTheme.titleLarge),
        centerTitle: true,
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: Container(
        decoration: AppTheme.getBackgroundDecoration(themeMode, context),
        child: ListView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
          children: [
            // Account Overview Card
            AnimatedEntrance(
              delay: const Duration(milliseconds: 50),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: custom?.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: custom?.cardBorderColor ?? Colors.grey,
                    width: 0.7,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.secondaryGreen
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            FeatherIcons.uploadCloud,
                            color: AppColors.secondaryGreen,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Active Account',
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                appData.userEmail.isNotEmpty
                                    ? appData.userEmail
                                    : 'Not signed in',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _countPill(
                            context, '${appData.userBanks.length} Banks'),
                        _countPill(
                            context, '${appData.creditCards.length} Cards'),
                        _countPill(context, '${appData.emiPlans.length} EMIs'),
                        _countPill(context, '${appData.expenses.length} Txns'),
                        _countPill(
                            context, '${appData.salaries.length} Salaries'),
                        _countPill(
                            context, '${appData.reminders.length} Reminders'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Export Card
            AnimatedEntrance(
              delay: const Duration(milliseconds: 110),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: custom?.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: custom?.cardBorderColor ?? Colors.grey,
                    width: 0.7,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          FeatherIcons.download,
                          color: AppColors.secondaryGreen,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Export Full Backup',
                          style: theme.textTheme.titleLarge,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Creates a complete .mactrack backup containing every bank, credit card, EMI, transaction, salary schedule, reminder, and theme preference.',
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                    ),
                    const SizedBox(height: 14),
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
                                : const Icon(FeatherIcons.download, size: 18),
                            label: Text(
                              _isExporting ? 'Exporting...' : 'Save .mactrack',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: (_isExporting || _isImporting)
                              ? null
                              : () => _exportBackup(shareSheet: true),
                          icon: const Icon(FeatherIcons.share2, size: 17),
                          label: const Text('Share'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Restore Card
            AnimatedEntrance(
              delay: const Duration(milliseconds: 170),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: custom?.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: custom?.cardBorderColor ?? Colors.grey,
                    width: 0.7,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          FeatherIcons.rotateCcw,
                          color: AppColors.linkColor,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Restore / Import Backup',
                          style: theme.textTheme.titleLarge,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Import a .mactrack file exported from any account. All records and active system reminder notifications are restored automatically.',
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: (_isExporting || _isImporting)
                            ? null
                            : _pickBackupFile,
                        icon: const Icon(FeatherIcons.upload, size: 18),
                        label: Text(
                          _pendingImport == null
                              ? 'Choose .mactrack Backup File'
                              : 'Choose Different File',
                        ),
                      ),
                    ),
                    if (_pendingImport != null) ...[
                      const SizedBox(height: 14),
                      _buildImportPreview(theme, custom, _pendingImport!),
                    ],
                  ],
                ),
              ),
            ),

            if (_errorText != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  _errorText!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w600,
                  ),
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
    return Material(
      color: AppColors.secondaryGreen.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: AppColors.secondaryGreen.withValues(alpha: 0.45),
          width: 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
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
          const SizedBox(height: 4),
          Text(
            'From: ${payload.sourceEmail.isEmpty ? 'Unknown' : payload.sourceEmail}\nExported: ${DateFormat('dd MMM yyyy, hh:mm a').format(payload.exportedAt)}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _countPill(
                context,
                '${payload.countFor(FirebaseConstants.userBankCollection)} Banks',
              ),
              _countPill(
                context,
                '${payload.countFor(FirebaseConstants.creditCardsCollection)} Cards',
              ),
              _countPill(
                context,
                '${payload.countFor(FirebaseConstants.emiPlansCollection)} EMIs',
              ),
              _countPill(
                context,
                '${payload.countFor(FirebaseConstants.expenseCollection)} Txns',
              ),
              _countPill(
                context,
                '${payload.countFor(FirebaseConstants.salariesCollection)} Salaries',
              ),
              _countPill(
                context,
                '${payload.countFor(FirebaseConstants.remindersCollection)} Reminders',
              ),
            ],
          ),
          const SizedBox(height: 10),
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
          const SizedBox(height: 8),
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
                  : const Icon(FeatherIcons.rotateCcw, size: 18),
              label: Text(
                _isImporting
                    ? 'Restoring Data & Reminders...'
                    : (_replaceExisting
                        ? 'Replace & Restore All Data'
                        : 'Merge Into This Account'),
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _countPill(BuildContext context, String text) {
    final custom = Theme.of(context).extension<AppThemeExtension>();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: custom?.chipBackgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: custom?.cardBorderColor ?? Colors.grey,
          width: 0.6,
        ),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}
