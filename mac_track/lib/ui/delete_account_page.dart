import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/backup_restore_page.dart';
import 'package:mac_track/ui/components/animated_entrance.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/sign.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:provider/provider.dart';

class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key});

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final TextEditingController _confirmController = TextEditingController();
  bool _isDeleting = false;

  bool get _isConfirmed =>
      _confirmController.text.trim().toUpperCase() == 'DELETE';

  @override
  void dispose() {
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _deleteAccountAndData() async {
    if (!_isConfirmed || _isDeleting) return;
    final appData = context.read<AppDataProvider>();

    setState(() => _isDeleting = true);
    try {
      // 1. Delete all user Firestore collections & root doc, and cancel OS alarms
      await appData.deleteAllAccountData();

      // 2. Delete Firebase Auth account (re-authenticating via Google if needed)
      final user = FirebaseAuth.instance.currentUser;
      try {
        await user?.delete();
      } on FirebaseAuthException catch (e) {
        if (e.code == 'requires-recent-login') {
          final googleUser = await GoogleSignIn().signIn();
          if (googleUser == null) {
            throw StateError('Re-authentication cancelled.');
          }
          final googleAuth = await googleUser.authentication;
          final cred = GoogleAuthProvider.credential(
            accessToken: googleAuth.accessToken,
            idToken: googleAuth.idToken,
          );
          await user?.reauthenticateWithCredential(cred);
          await FirebaseAuth.instance.currentUser?.delete();
        } else {
          rethrow;
        }
      }

      await FirebaseAuth.instance.signOut();
      await GoogleSignIn().signOut();

      if (!mounted) return;
      showToast('Account and all data permanently deleted.');
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const SignInPage()),
        (_) => false,
      );
    } catch (e) {
      if (mounted) {
        showToast(
          'Could not delete account: $e',
          isSuccess: false,
        );
      }
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final themeMode = context.watch<ThemeManager>().themeMode;
    final appData = context.watch<AppDataProvider>();

    final itemsToDelete = [
      '${appData.userBanks.length} linked bank account${appData.userBanks.length == 1 ? '' : 's'}',
      '${appData.expenses.length} recorded transaction${appData.expenses.length == 1 ? '' : 's'} & statements',
      '${appData.creditCards.length} credit card${appData.creditCards.length == 1 ? '' : 's'} & billing cycles',
      '${appData.emiPlans.length} EMI plan${appData.emiPlans.length == 1 ? '' : 's'}',
      '${appData.salaries.length} salary schedule${appData.salaries.length == 1 ? '' : 's'}',
      '${appData.reminders.length} reminder${appData.reminders.length == 1 ? '' : 's'} & system alarms',
      'Your MacTrack Firebase profile & authentication access',
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text('Delete Account', style: theme.textTheme.titleLarge),
        centerTitle: true,
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: Container(
        decoration: AppTheme.getBackgroundDecoration(themeMode),
        child: ListView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
          children: [
            AnimatedEntrance(
              delay: const Duration(milliseconds: 50),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.45),
                    width: 1,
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
                            color: AppColors.danger.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.warning_amber_rounded,
                            color: AppColors.danger,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Permanent & Irreversible Action',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: AppColors.danger,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (appData.userEmail.isNotEmpty)
                                Text(
                                  appData.userEmail,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Deleting your account immediately erases all data associated with your account and cannot be recovered:',
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                    ),
                    const SizedBox(height: 10),
                    for (final item in itemsToDelete)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 5),
                              child: Icon(
                                Icons.circle,
                                size: 6,
                                color: AppColors.danger,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                item,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Backup recommendation card
            AnimatedEntrance(
              delay: const Duration(milliseconds: 100),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: custom?.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: custom?.cardBorderColor ?? Colors.grey,
                    width: 0.7,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.save_alt_rounded,
                      color: AppColors.secondaryGreen,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Want a copy first?',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Export a .mactrack backup before wiping your account.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: _isDeleting
                          ? null
                          : () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const BackupRestorePage(),
                                ),
                              );
                            },
                      child: const Text('Backup'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // GitHub / Cloudflare style confirmation card
            AnimatedEntrance(
              delay: const Duration(milliseconds: 160),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: custom?.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _isConfirmed
                        ? AppColors.danger
                        : (custom?.cardBorderColor ?? Colors.grey),
                    width: _isConfirmed ? 1.1 : 0.7,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Text(
                          'To confirm, type',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.danger.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: AppColors.danger.withValues(alpha: 0.4),
                              width: 0.7,
                            ),
                          ),
                          child: const Text(
                            'DELETE',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: AppColors.danger,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                        Text(
                          'in the box below:',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _confirmController,
                      enabled: !_isDeleting,
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      enableSuggestions: false,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                      decoration: InputDecoration(
                        hintText: 'DELETE',
                        prefixIcon: Icon(
                          Icons.lock_outline_rounded,
                          color: _isConfirmed
                              ? AppColors.danger
                              : custom?.mutedTextColor,
                        ),
                        suffixIcon: _isConfirmed
                            ? const Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.danger,
                              )
                            : null,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.danger,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor:
                              AppColors.danger.withValues(alpha: 0.28),
                          disabledForegroundColor:
                              Colors.white.withValues(alpha: 0.65),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: (_isConfirmed && !_isDeleting)
                            ? _deleteAccountAndData
                            : null,
                        icon: _isDeleting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.delete_forever_rounded),
                        label: Text(
                          _isDeleting
                              ? 'Deleting Account & Data...'
                              : 'Permanently Delete Account & Data',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
