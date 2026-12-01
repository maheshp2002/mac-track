import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/sign.dart';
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final themeManager = Provider.of<ThemeManager>(context);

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
              if (onAdvancedFilterDialog != null)
                IconButton(
                  icon: const Icon(Icons.tune_rounded, size: 22),
                  tooltip: 'Filter',
                  onPressed: onAdvancedFilterDialog,
                ),
              PopupMenuButton<String>(
                color: theme.dialogTheme.backgroundColor,
                icon: const Icon(Icons.more_vert_rounded),
                onSelected: (value) {
                  switch (value) {
                    case "filter":
                      onAdvancedFilterDialog?.call();
                      break;
                    case "theme":
                      themeManager.toggleTheme();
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
                      "value": "logout",
                      "label": "Sign Out",
                      "icon": Icons.logout_rounded,
                    },
                  ];

                  return items.map((item) {
                    return PopupMenuItem<String>(
                      value: item["value"] as String,
                      child: Row(
                        children: [
                          Icon(
                            item["icon"] as IconData,
                            size: 20,
                            color: theme.iconTheme.color,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            item["label"] as String,
                            style: theme.textTheme.bodyMedium,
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
