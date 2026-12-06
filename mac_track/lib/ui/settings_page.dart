import 'package:feather_icons/feather_icons.dart';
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
            FeatherIcons.monitor,
          ),
          (
            ThemeMode.light,
            'Light Mode',
            'Crisp bright surface palette',
            FeatherIcons.sun,
          ),
          (
            ThemeMode.dark,
            'Dark Mode',
            'Low-glare dark surface palette',
            FeatherIcons.moon,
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
        decoration:
            AppTheme.getBackgroundDecoration(themeManager.themeMode, context),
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
                      radius: 18,
                      backgroundColor:
                          AppColors.secondaryGreen.withValues(alpha: 0.14),
                      child: const Icon(
                        FeatherIcons.user,
                        size: 19,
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
                      FeatherIcons.logOut,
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
                      FeatherIcons.chevronRight,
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
                  _SettingsNavTile(
                    icon: themeManager.themeMode == ThemeMode.system
                        ? FeatherIcons.monitor
                        : (isDarkActive
                            ? FeatherIcons.moon
                            : FeatherIcons.sun),
                    title: 'Theme',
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
                    icon: FeatherIcons.uploadCloud,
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
                    icon: FeatherIcons.helpCircle,
                    title: 'Help & Support',
                    subtitle: 'App guide, tips & report a bug',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const HelpPage()),
                    ),
                  ),
                  _SettingsNavTile(
                    icon: FeatherIcons.shield,
                    title: 'Privacy Policy',
                    subtitle: 'How MacTrack handles and protects your data',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PrivacyPolicyPage(),
                      ),
                    ),
                  ),
                  _SettingsNavTile(
                    icon: FeatherIcons.fileText,
                    title: 'Terms & Conditions',
                    subtitle: 'Usage terms, disclaimers & responsibilities',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TermsConditionsPage(),
                      ),
                    ),
                  ),
                  _SettingsNavTile(
                    icon: FeatherIcons.info,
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
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        FeatherIcons.trash2,
                        size: 19,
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
                      FeatherIcons.chevronRight,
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Material(
            color: custom?.cardBackgroundColor ?? theme.cardColor,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: borderColor ?? (custom?.cardBorderColor ?? Colors.grey),
                width: 0.7,
              ),
            ),
            child: ListTileTheme.merge(
              minLeadingWidth: 36,
              horizontalTitleGap: 14,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < children.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        thickness: 0.6,
                        indent: 66,
                        endIndent: 16,
                        color: theme.brightness == Brightness.dark
                            ? Colors.white.withValues(alpha: 0.06)
                            : const Color(0xFFE5E7EB).withValues(alpha: 0.55),
                      ),
                    children[i],
                  ],
                ],
              ),
            ),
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
        FeatherIcons.chevronRight,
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
              if (selected)
                const Icon(
                  FeatherIcons.check,
                  size: 20,
                  color: AppColors.secondaryGreen,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
