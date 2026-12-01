import 'package:flutter/material.dart';
import '../theme.dart';

class CurvedToggleButton extends StatelessWidget {
  final int selectedIndex;
  final List<String> labels;
  final ValueChanged<int>? onChanged;

  const CurvedToggleButton({
    super.key,
    this.selectedIndex = 0,
    this.labels = const ['Weekly', 'Monthly', 'Yearly'],
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: custom?.toggleButtonBackgroundColor ?? Colors.grey.shade200,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(labels.length, (i) {
          final isSelected = i == selectedIndex;
          return GestureDetector(
            onTap: () => onChanged?.call(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? (custom?.toggleButtonFillColor ?? AppColors.secondaryGreen)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                labels[i],
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : (custom?.toggleButtonTextColor ?? Colors.black87),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
