import 'package:feather_icons/feather_icons.dart';
import 'package:flutter/material.dart';
import 'package:mac_track/ui/theme.dart';

class AppDropdownItem<T> {
  final T value;
  final String label;
  final Widget? leading;

  const AppDropdownItem({
    required this.value,
    required this.label,
    this.leading,
  });
}

/// Bounded, inset picker field that opens a clean max-height dialog menu
/// instead of Android's full-width, full-height dropdown popup.
class AppDropdownField<T> extends StatelessWidget {
  final String label;
  final T? value;
  final List<AppDropdownItem<T>> items;
  final ValueChanged<T>? onChanged;
  final bool enabled;
  final double maxMenuHeight;
  final bool compact;

  const AppDropdownField({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    this.onChanged,
    this.enabled = true,
    this.maxMenuHeight = 320,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();

    AppDropdownItem<T>? selectedItem;
    for (final item in items) {
      if (item.value == value) {
        selectedItem = item;
        break;
      }
    }

    return InkWell(
      onTap: !enabled || onChanged == null
          ? null
          : () async {
              final picked = await showGeneralDialog<T>(
                context: context,
                barrierDismissible: true,
                barrierLabel: 'Dismiss',
                barrierColor: Colors.black.withValues(alpha: 0.45),
                transitionDuration: const Duration(milliseconds: 280),
                pageBuilder: (_, __, ___) => const SizedBox.shrink(),
                transitionBuilder: (ctx, anim, _, __) {
                  final curved = CurvedAnimation(
                    parent: anim,
                    curve: Curves.easeOutCubic,
                  );
                  return FadeTransition(
                    opacity: curved,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
                      child: Dialog(
                        backgroundColor: theme.dialogTheme.backgroundColor,
                        insetPadding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 40,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: custom?.cardBorderColor ??
                                Colors.grey.withValues(alpha: 0.2),
                            width: 0.7,
                          ),
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: 380,
                            maxHeight: maxMenuHeight + 60,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 14, 10, 6),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        label,
                                        style: theme.textTheme.titleLarge,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(FeatherIcons.x,
                                          size: 20),
                                      onPressed: () => Navigator.of(ctx).pop(),
                                    ),
                                  ],
                                ),
                              ),
                              Flexible(
                                child: ListView.builder(
                                  shrinkWrap: true,
                                  padding: const EdgeInsets.only(bottom: 10),
                                  itemCount: items.length,
                                  itemBuilder: (_, idx) {
                                    final item = items[idx];
                                    final isSelected = item.value == value;
                                    return InkWell(
                                      onTap: () =>
                                          Navigator.of(ctx).pop(item.value),
                                      child: Container(
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? AppColors.secondaryGreen
                                                  .withValues(alpha: 0.14)
                                              : Colors.transparent,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 11,
                                        ),
                                        child: Row(
                                          children: [
                                            if (item.leading != null) ...[
                                              item.leading!,
                                              const SizedBox(width: 10),
                                            ],
                                            Expanded(
                                              child: Text(
                                                item.label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme
                                                    .textTheme.bodyMedium
                                                    ?.copyWith(
                                                  fontWeight: isSelected
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                  color: isSelected
                                                      ? AppColors.secondaryGreen
                                                      : theme.textTheme
                                                          .bodyLarge?.color,
                                                ),
                                              ),
                                            ),
                                            if (isSelected)
                                              const Icon(
                                                FeatherIcons.check,
                                                size: 18,
                                                color: AppColors.secondaryGreen,
                                              ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
              if (picked != null) {
                onChanged?.call(picked);
              }
            },
      borderRadius: BorderRadius.circular(12),
      child: compact
          ? Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: custom?.cardBackgroundColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: custom?.cardBorderColor ??
                      Colors.grey.withValues(alpha: 0.2),
                  width: 0.7,
                ),
              ),
              child: Row(
                children: [
                  if (selectedItem?.leading != null) ...[
                    selectedItem!.leading!,
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      selectedItem?.label ?? label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Icon(
                    FeatherIcons.chevronDown,
                    size: 18,
                    color: custom?.dropdownIconColor,
                  ),
                ],
              ),
            )
          : InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          enabled: enabled,
          suffixIcon: Icon(
            FeatherIcons.chevronDown,
            color: enabled
                ? custom?.dropdownIconColor
                : custom?.mutedTextColor.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          children: [
            if (selectedItem?.leading != null) ...[
              selectedItem!.leading!,
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                selectedItem?.label ?? 'Select $label',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: enabled
                      ? theme.textTheme.bodyLarge?.color
                      : custom?.mutedTextColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
