import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/backup_restore_page.dart';
import 'package:mac_track/ui/components/animated_entrance.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/delete_account_page.dart';
import 'package:mac_track/ui/settings_info_pages.dart';
import 'package:mac_track/ui/sign.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:mac_track/utils/external_links.dart';
import 'package:provider/provider.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  void _confirmSignOut(BuildContext context, ThemeData theme) {
    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return CommonDialog(
          title: 'Confirm Sign Out',
          body: Text(
            'Are you sure you want to sign out?',
            style: theme.textTheme.bodyLarge,
          ),
          primaryActionText: 'Sign Out',
          onPrimaryAction: () async {
            Navigator.of(dialogCtx).pop();
            await _signOut(context);
          },
          showCloseButton: true,
          cancelText: 'Cancel',
        );
      },
    );
  }

  Future<void> _signOut(BuildContext context) async {
    final appData = context.read<AppDataProvider>();
    await appData.clearLocalNotifications();
    await FirebaseAuth.instance.signOut();
    await GoogleSignIn().signOut();
    if (context.mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const SignInPage()),
        (_) => false,
      );
    }
  }

  String _themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return 'System Default';
      case ThemeMode.light:
        return 'Light Mode';
      case ThemeMode.dark:
        return 'Dark Mode';
    }
  }

  Future<void> _showThemePickerSheet(
    BuildContext context,
    ThemeManager themeManager,
  ) async {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();

    final chosen = await showModalBottomSheet<ThemeMode>(
      context: context,
      backgroundColor: custom?.cardBackgroundColor ?? theme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        final ctxTheme = Theme.of(ctx);
        final ctxCustom = ctxTheme.extension<AppThemeExtension>();
        final options = <(ThemeMode, String, String, IconData)>[
          (
            ThemeMode.system,
            'System Default',
            'Follows your device appearance setting',
            Icons.brightness_auto_rounded,
          ),
          (
            ThemeMode.light,
            'Light Mode',
            'Crisp bright surface palette',
            Icons.light_mode_rounded,
          ),
          (
            ThemeMode.dark,
            'Dark Mode',
            'Low-glare dark surface palette',
            Icons.dark_mode_rounded,
          ),
        ];

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 34,
                    height: 3.5,
                    decoration: BoxDecoration(
                      color: (ctxCustom?.cardBorderColor ?? Colors.grey)
                          .withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text('App Theme', style: ctxTheme.textTheme.titleLarge),
                ),
                const SizedBox(height: 12),
                for (int i = 0; i < options.length; i++) ...[
                  if (i > 0) const SizedBox(height: 6),
                  _ThemeSheetTile(
                    title: options[i].$2,
                    subtitle: options[i].$3,
                    icon: options[i].$4,
                    selected: themeManager.themeMode == options[i].$1,
                    onTap: () => Navigator.of(ctx).pop(options[i].$1),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );

    if (chosen != null && chosen != themeManager.themeMode) {
      themeManager.setThemeMode(chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final themeManager = context.watch<ThemeManager>();
    final appData = context.watch<AppDataProvider>();
    final currentUser = FirebaseAuth.instance.currentUser;
    final email = appData.userEmail.isNotEmpty
        ? appData.userEmail
        : (currentUser?.email ?? '');
    final displayName = currentUser?.displayName?.trim() ?? '';
    final isDarkActive = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text('Settings', style: theme.textTheme.titleLarge),
        centerTitle: true,
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: Container(
        decoration: AppTheme.getBackgroundDecoration(themeManager.themeMode),
        child: ListView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(0, 10, 0, 44),
          children: [
            // ACCOUNT SECTION
            AnimatedEntrance(
              delay: const Duration(milliseconds: 40),
              child: _SettingsSection(
                title: 'ACCOUNT',
                children: [
                  ListTile(
                    leading: CircleAvatar(
                      radius: 20,
                      backgroundColor:
                          AppColors.secondaryGreen.withValues(alpha: 0.14),
                      child: const Icon(
                        Icons.person_outline_rounded,
                        color: AppColors.secondaryGreen,
                      ),
                    ),
                    title: Text(
                      displayName.isNotEmpty ? displayName : 'Signed-in Account',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      email.isNotEmpty ? email : 'Not signed in',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  ListTile(
                    leading: Icon(
                      Icons.logout_rounded,
                      size: 22,
                      color: custom?.mutedTextColor,
                    ),
                    title: Text(
                      'Sign Out',
                      style: theme.textTheme.bodyLarge,
                    ),
                    subtitle: Text(
                      'Sign out of your Google account on this device',
                      style: theme.textTheme.bodySmall,
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: custom?.mutedTextColor,
                    ),
                    onTap: () => _confirmSignOut(context, theme),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // APPEARANCE SECTION
            AnimatedEntrance(
              delay: const Duration(milliseconds: 80),
              child: _SettingsSection(
                title: 'APPEARANCE',
                children: [
                  SwitchListTile(
                    secondary: Icon(
                      isDarkActive
                          ? Icons.dark_mode_rounded
                          : Icons.light_mode_rounded,
                      size: 22,
                      color: custom?.mutedTextColor,
                    ),
                    title: Text('Dark Mode', style: theme.textTheme.bodyLarge),
                    subtitle: Text(
                      'Quickly switch between light and dark theme',
                      style: theme.textTheme.bodySmall,
                    ),
                    value: isDarkActive,
                    activeThumbColor: AppColors.secondaryGreen,
                    onChanged: (dark) {
                      themeManager.setThemeMode(
                        dark ? ThemeMode.dark : ThemeMode.light,
                      );
                    },
                  ),
                  _SettingsNavTile(
                    icon: Icons.palette_outlined,
                    title: 'Theme Preference',
                    subtitle: _themeLabel(themeManager.themeMode),
                    onTap: () => _showThemePickerSheet(context, themeManager),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // DATA & BACKUP SECTION
            AnimatedEntrance(
              delay: const Duration(milliseconds: 120),
              child: _SettingsSection(
                title: 'DATA & BACKUP',
                children: [
                  _SettingsNavTile(
                    icon: Icons.cloud_sync_outlined,
                    title: 'Backup & Restore',
                    subtitle:
                        'Export .mactrack backup or restore records & reminders',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const BackupRestorePage(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // SUPPORT & LEGAL SECTION
            AnimatedEntrance(
              delay: const Duration(milliseconds: 160),
              child: _SettingsSection(
                title: 'SUPPORT & LEGAL',
                children: [
                  _SettingsNavTile(
                    icon: Icons.help_outline_rounded,
                    title: 'Help & Support',
                    subtitle: 'App guide, tips & report a bug',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const HelpPage()),
                    ),
                  ),
                  _SettingsNavTile(
                    icon: Icons.privacy_tip_outlined,
                    title: 'Privacy Policy',
                    subtitle: 'How MacTrack handles and protects your data',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PrivacyPolicyPage(),
                      ),
                    ),
                  ),
                  _SettingsNavTile(
                    icon: Icons.description_outlined,
                    title: 'Terms & Conditions',
                    subtitle: 'Usage terms, disclaimers & responsibilities',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TermsConditionsPage(),
                      ),
                    ),
                  ),
                  _SettingsNavTile(
                    icon: Icons.info_outline_rounded,
                    title: 'About MacTrack',
                    subtitle:
                        'v${ExternalLinks.appVersion} • pmahesh.vercel.app',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AboutPage()),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // DANGER ZONE SECTION
            AnimatedEntrance(
              delay: const Duration(milliseconds: 200),
              child: _SettingsSection(
                title: 'DANGER ZONE',
                titleColor: AppColors.danger,
                borderColor: AppColors.danger.withValues(alpha: 0.35),
                children: [
                  ListTile(
                    leading: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.delete_forever_rounded,
                        size: 20,
                        color: AppColors.danger,
                      ),
                    ),
                    title: Text(
                      'Delete Account & All Data',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'Permanently erase your account, banks, cards, EMIs & history',
                      style: theme.textTheme.bodySmall,
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: AppColors.danger,
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const DeleteAccountPage(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  final String? title;
  final Color? titleColor;
  final Color? borderColor;
  final List<Widget> children;

  const _SettingsSection({
    this.title,
    this.titleColor,
    this.borderColor,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null && title!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 2, 22, 6),
            child: Text(
              title!,
              style: theme.textTheme.labelSmall?.copyWith(
                color: titleColor ?? AppColors.secondaryGreen,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
          ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: custom?.cardBackgroundColor ?? theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: borderColor ?? (custom?.cardBorderColor ?? Colors.grey),
              width: 0.7,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < children.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: 56,
                    endIndent: 16,
                    color: (custom?.cardBorderColor ?? Colors.grey)
                        .withValues(alpha: 0.6),
                  ),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsNavTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SettingsNavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    return ListTile(
      leading: Icon(icon, size: 22, color: custom?.mutedTextColor),
      title: Text(title, style: theme.textTheme.bodyLarge),
      subtitle: Text(
        subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall,
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        size: 20,
        color: custom?.mutedTextColor,
      ),
      onTap: onTap,
    );
  }
}

class _ThemeSheetTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeSheetTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    return Material(
      color: selected
          ? AppColors.secondaryGreen.withValues(alpha: 0.12)
          : (custom?.chipBackgroundColor ?? theme.cardColor),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected
                    ? AppColors.secondaryGreen
                    : custom?.mutedTextColor,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? AppColors.secondaryGreen : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: selected
                    ? AppColors.secondaryGreen
                    : custom?.mutedTextColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
