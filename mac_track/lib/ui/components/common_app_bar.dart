import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/dialogues/backup_restore_dialog.dart';
import 'package:mac_track/ui/dialogues/reminders_list_dialog.dart';
import 'package:mac_track/ui/sign.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:provider/provider.dart';

class CommonAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;

  final bool isSelectionMode;
  final int selectedCount;
  final int totalCount;

  final VoidCallback? onExitSelection;
  final VoidCallback? onToggleSelectAll;
  final VoidCallback? onDeleteSelected;
  final VoidCallback? onSearch;
  final bool isSearchActive;
  final VoidCallback? onAdvancedFilterDialog;
  final VoidCallback? onClearAllFilters;
  final bool hasActiveFilters;
  final List<Widget>? extraActions;

  const CommonAppBar({
    super.key,
    required this.title,
    this.isSelectionMode = false,
    this.selectedCount = 0,
    this.totalCount = 0,
    this.onExitSelection,
    this.onToggleSelectAll,
    this.onDeleteSelected,
    this.onSearch,
    this.isSearchActive = false,
    this.onAdvancedFilterDialog,
    this.onClearAllFilters,
    this.hasActiveFilters = false,
    this.extraActions,
  });

  void _signOutAlert(BuildContext context, ThemeData theme) {
    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return CommonDialog(
          title: "Confirm Sign Out",
          body: Text(
            "Are you sure you want to sign out?",
            style: theme.textTheme.bodyLarge,
          ),
          primaryActionText: "Sign Out",
          onPrimaryAction: () => _signOut(context),
          showCloseButton: true,
          cancelText: "Cancel",
        );
      },
    );
  }

  Future<void> _signOut(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    await GoogleSignIn().signOut();
    if (context.mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const SignInPage()),
        (_) => false,
      );
    }
  }

  static String formatBadgeCount(int count) {
    if (count >= 10000000) return '${count ~/ 10000000}Cr';
    if (count >= 100000) return '${count ~/ 100000}L';
    if (count >= 1000) return '${count ~/ 1000}K';
    if (count >= 100) return '99+';
    return '$count';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final themeManager = Provider.of<ThemeManager>(context);
    final activeReminders =
        Provider.of<AppDataProvider?>(context)?.activeRemindersCount ?? 0;

    return AppBar(
      backgroundColor: theme.scaffoldBackgroundColor,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      toolbarHeight: 62,
      iconTheme: theme.iconTheme,
      title: isSelectionMode
          ? Text(
              "$selectedCount selected",
              style: theme.textTheme.titleLarge,
            )
          : Text(
              title,
              style: theme.textTheme.titleLarge,
            ),
      leading: isSelectionMode
          ? IconButton(
              icon: const Icon(Icons.close),
              onPressed: onExitSelection,
            )
          : (onSearch != null
              ? IconButton(
                  icon: Icon(
                    isSearchActive ? Icons.close_rounded : Icons.search_rounded,
                    color: theme.iconTheme.color,
                  ),
                  tooltip: isSearchActive ? 'Close search' : 'Search',
                  onPressed: onSearch,
                )
              : null),
      actions: isSelectionMode
          ? [
              TextButton(
                onPressed: onToggleSelectAll,
                child: Text(
                  selectedCount == totalCount && totalCount > 0
                      ? "Unselect All"
                      : "Select All",
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: selectedCount != 0 ? onDeleteSelected : null,
              ),
            ]
          : [
              if (extraActions != null) ...extraActions!,
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications_none_rounded, size: 22),
                    tooltip: 'Reminders',
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => const RemindersListDialog(),
                      );
                    },
                  ),
                  if (activeReminders > 0)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: IgnorePointer(
                        child: Container(
                          width: 18,
                          height: 18,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: AppColors.danger,
                            shape: BoxShape.circle,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: Text(
                                formatBadgeCount(activeReminders),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  height: 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              PopupMenuButton<String>(
                color: theme.dialogTheme.backgroundColor,
                icon: const Icon(Icons.more_vert_rounded),
                onSelected: (value) {
                  switch (value) {
                    case "filter":
                      onAdvancedFilterDialog?.call();
                      break;
                    case "clear_filters":
                      onClearAllFilters?.call();
                      break;
                    case "theme":
                      themeManager.toggleTheme();
                      break;
                    case "backup":
                      showDialog(
                        context: context,
                        builder: (_) => const BackupRestoreDialog(),
                      );
                      break;
                    case "logout":
                      _signOutAlert(context, theme);
                      break;
                  }
                },
                itemBuilder: (_) {
                  final items = <Map<String, dynamic>>[
                    if (onAdvancedFilterDialog != null)
                      {
                        "value": "filter",
                        "label": "Filter Transactions",
                        "icon": Icons.tune_rounded,
                        "enabled": true,
                      },
                    if (onClearAllFilters != null)
                      {
                        "value": "clear_filters",
                        "label": "Clear All Filters",
                        "icon": Icons.filter_alt_off_rounded,
                        "enabled": hasActiveFilters,
                      },
                    {
                      "value": "theme",
                      "label": themeManager.themeMode == ThemeMode.dark
                          ? "Light Mode"
                          : "Dark Mode",
                      "icon": themeManager.themeMode == ThemeMode.dark
                          ? Icons.light_mode_rounded
                          : Icons.dark_mode_rounded,
                    },
                    {
                      "value": "backup",
                      "label": "Backup & Restore",
                      "icon": Icons.cloud_sync_outlined,
                    },
                    {
                      "value": "logout",
                      "label": "Sign Out",
                      "icon": Icons.logout_rounded,
                    },
                  ];

                  return items.map((item) {
                    final isEnabled = (item["enabled"] as bool?) ?? true;
                    return PopupMenuItem<String>(
                      value: item["value"] as String,
                      enabled: isEnabled,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            item["icon"] as IconData,
                            size: 20,
                            color: isEnabled
                                ? theme.iconTheme.color
                                : theme.iconTheme.color?.withValues(alpha: 0.35),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              item["label"] as String,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: isEnabled
                                    ? null
                                    : theme.textTheme.bodyMedium?.color
                                        ?.withValues(alpha: 0.4),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList();
                },
              )
            ],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(62);
}
