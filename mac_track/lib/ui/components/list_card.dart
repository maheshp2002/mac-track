import 'package:flutter/material.dart';
import 'package:mac_track/ui/theme.dart';

class ListCard extends StatelessWidget {
  final Widget image;
  final String title;
  final Widget subTitle;
  final Widget suffix;
  final Widget footer;
  final bool isSelected;

  const ListCard({
    super.key,
    required this.image,
    required this.title,
    required this.subTitle,
    required this.suffix,
    required this.footer,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isSelected
            ? AppColors.secondaryGreen.withValues(alpha: 0.1)
            : (custom?.cardBackgroundColor ?? theme.cardColor),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected
              ? AppColors.secondaryGreen
              : (custom?.cardBorderColor ?? Colors.transparent),
          width: isSelected ? 1.1 : 0.7,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          image,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(fontSize: 15.5),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    subTitle,
                    const SizedBox(width: 8),
                    Flexible(child: footer),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          suffix,
        ],
      ),
    );
  }
}
