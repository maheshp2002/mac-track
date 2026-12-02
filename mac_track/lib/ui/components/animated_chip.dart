import 'package:flutter/material.dart';
import 'package:mac_track/ui/theme.dart';

/// Unified, slow-animated selection chip with subtle 0.7px hairline border
/// and consistent 12px corner radius across the entire app.
class AppAnimatedChip extends StatelessWidget {
  final String label;
  final Widget? leading;
  final bool selected;
  final VoidCallback onTap;

  const AppAnimatedChip({
    super.key,
    required this.label,
    this.leading,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();

    final bgColor = selected
        ? AppColors.secondaryGreen
        : (custom?.chipBackgroundColor ?? Colors.grey.shade200);
    final borderColor = selected
        ? AppColors.secondaryGreen
        : (custom?.cardBorderColor ?? Colors.grey.withValues(alpha: 0.25));
    final textColor =
        selected ? Colors.white : (theme.textTheme.bodyMedium?.color ?? Colors.black87);

    return AnimatedScale(
      scale: selected ? 1.02 : 1.0,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor, width: 0.7),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: 7),
                ],
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.easeOutCubic,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: textColor,
                  ),
                  child: Text(label),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

