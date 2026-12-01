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
  final String? cancelText;

  final bool showCloseButton;
  final bool barrierDismissible;

  const CommonDialog({
    super.key,
    required this.title,
    required this.body,
    this.height,
    this.width,
    this.primaryActionText,
    this.onPrimaryAction,
    this.cancelText = 'Cancel',
    this.showCloseButton = true,
    this.barrierDismissible = true,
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
                icon: const Icon(Icons.close),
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
                  color: AppColors.primaryGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
