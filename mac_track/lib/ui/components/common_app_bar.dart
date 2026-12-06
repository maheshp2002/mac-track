import 'dart:math' as math;

import 'package:feather_icons/feather_icons.dart';
import 'package:flutter/material.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/dialogues/reminders_list_dialog.dart';
import 'package:mac_track/ui/settings_page.dart';
import 'package:mac_track/ui/theme.dart';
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
              icon: const Icon(FeatherIcons.x),
              onPressed: onExitSelection,
            )
          : (onSearch != null
              ? IconButton(
                  icon: Icon(
                    isSearchActive ? FeatherIcons.x : FeatherIcons.search,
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
                icon: const Icon(FeatherIcons.trash2),
                onPressed: selectedCount != 0 ? onDeleteSelected : null,
              ),
            ]
          : [
              if (extraActions != null) ...extraActions!,
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    icon: const Icon(FeatherIcons.bell, size: 22),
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
                icon: const Icon(FeatherIcons.moreVertical),
                onSelected: (value) {
                  switch (value) {
                    case "filter":
                      onAdvancedFilterDialog?.call();
                      break;
                    case "clear_filters":
                      onClearAllFilters?.call();
                      break;
                    case "settings":
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const SettingsPage(),
                        ),
                      );
                      break;
                  }
                },
                itemBuilder: (_) {
                  final items = <Map<String, dynamic>>[
                    if (onAdvancedFilterDialog != null)
                      {
                        "value": "filter",
                        "label": "Filter Transactions",
                        "icon": FeatherIcons.filter,
                        "enabled": true,
                      },
                    if (onClearAllFilters != null)
                      {
                        "value": "clear_filters",
                        "label": "Clear All Filters",
                        "isFilterClear": true,
                        "enabled": hasActiveFilters,
                      },
                    {
                      "value": "settings",
                      "label": "Settings",
                      "icon": FeatherIcons.settings,
                    },
                  ];

                  return items.map((item) {
                    final isEnabled = (item["enabled"] as bool?) ?? true;
                    final iconColor = isEnabled
                        ? theme.iconTheme.color
                        : theme.iconTheme.color?.withValues(alpha: 0.35);
                    final isFilterClear = (item["isFilterClear"] as bool?) ?? false;
                    final haloColor =
                        theme.dialogTheme.backgroundColor ?? theme.cardColor;
                    return PopupMenuItem<String>(
                      value: item["value"] as String,
                      enabled: isEnabled,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isFilterClear)
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Icon(
                                    FeatherIcons.filter,
                                    size: 17,
                                    color: iconColor,
                                  ),
                                  Transform.rotate(
                                    angle: -math.pi / 4,
                                    child: Container(
                                      width: 19,
                                      height: 3.4,
                                      color: haloColor,
                                    ),
                                  ),
                                  Transform.rotate(
                                    angle: -math.pi / 4,
                                    child: Icon(
                                      FeatherIcons.minus,
                                      size: 20,
                                      color: iconColor,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Icon(
                              item["icon"] as IconData,
                              size: 20,
                              color: iconColor,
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
