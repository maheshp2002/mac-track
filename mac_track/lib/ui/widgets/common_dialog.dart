import 'package:feather_icons/feather_icons.dart';
import 'package:flutter/material.dart';
import 'package:mac_track/ui/theme.dart';

/// CommonDialog
/// ----------------------------
/// A reusable dialog shell with smooth scale + fade entrance animation.
class CommonDialog extends StatelessWidget {
  final String title;
  final Widget body;

  final double? height;
  final double? width;

  final String? primaryActionText;
  final VoidCallback? onPrimaryAction;
  final String? secondaryActionText;
  final VoidCallback? onSecondaryAction;
  final String? cancelText;

  final bool showCloseButton;
  final bool barrierDismissible;
  final bool isDestructive;

  const CommonDialog({
    super.key,
    required this.title,
    required this.body,
    this.height,
    this.width,
    this.primaryActionText,
    this.onPrimaryAction,
    this.secondaryActionText,
    this.onSecondaryAction,
    this.cancelText = 'Cancel',
    this.showCloseButton = true,
    this.barrierDismissible = true,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, t, child) {
        return Opacity(
          opacity: t,
          child: Transform.scale(
            scale: 0.94 + (0.06 * t),
            child: child,
          ),
        );
      },
      child: AlertDialog(
        backgroundColor: theme.dialogTheme.backgroundColor,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.displayMedium,
              ),
            ),
            if (showCloseButton)
              IconButton(
                icon: const Icon(FeatherIcons.x),
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
              ),
          ],
        ),
        content: SizedBox(
          height: height,
          width: width ?? double.maxFinite,
          child: body,
        ),
        actions: [
          if (secondaryActionText != null)
            SizedBox(
              width: double.maxFinite,
              child: Row(
                children: [
                  TextButton(
                    onPressed: onSecondaryAction,
                    child: Text(
                      secondaryActionText!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: onSecondaryAction != null
                            ? AppColors.danger
                            : theme.textTheme.labelSmall?.color?.withValues(
                                alpha: 0.45,
                              ),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (cancelText != null)
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(cancelText!, style: theme.textTheme.bodyLarge),
                    ),
                  if (primaryActionText != null && onPrimaryAction != null)
                    TextButton(
                      onPressed: onPrimaryAction,
                      child: Text(
                        primaryActionText!,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: isDestructive
                              ? AppColors.danger
                              : AppColors.primaryGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            )
          else ...[
            if (cancelText != null)
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(cancelText!, style: theme.textTheme.bodyLarge),
              ),
            if (primaryActionText != null && onPrimaryAction != null)
              TextButton(
                onPressed: onPrimaryAction,
                child: Text(
                  primaryActionText!,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: isDestructive
                        ? AppColors.danger
                        : AppColors.primaryGreen,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
