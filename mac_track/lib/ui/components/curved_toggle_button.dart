import 'package:flutter/material.dart';
import '../theme.dart';

/// Compact, centered sliding-pill segmented toggle with 440ms physics.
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
    final count = labels.isEmpty ? 1 : labels.length;
    final clampedIdx = selectedIndex.clamp(0, count - 1);

    final double tabWidth =
        count <= 2 ? 112.0 : (count == 3 ? 86.0 : 78.0);
    final double totalWidth = tabWidth * count + 7.0;
    final alignX = count == 1 ? 0.0 : -1.0 + (2.0 * clampedIdx / (count - 1));

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: totalWidth),
      child: Container(
        height: 38,
        padding: const EdgeInsets.all(3.5),
        decoration: BoxDecoration(
          color: custom?.toggleButtonBackgroundColor ?? Colors.grey.shade200,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: custom?.cardBorderColor ?? Colors.transparent,
            width: 0.6,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final pillWidth = constraints.maxWidth / count;
            return Stack(
              children: [
                AnimatedAlign(
                  alignment: Alignment(alignX, 0),
                  duration: const Duration(milliseconds: 440),
                  curve: Curves.easeInOutCubic,
                  child: Container(
                    width: pillWidth,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      color: custom?.toggleButtonFillColor ??
                          AppColors.secondaryGreen,
                      borderRadius: BorderRadius.circular(9),
                      boxShadow: [
                        BoxShadow(
                          color:
                              AppColors.secondaryGreen.withValues(alpha: 0.25),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
                Row(
                  children: List.generate(count, (i) {
                    final isSelected = i == clampedIdx;
                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onChanged?.call(i),
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 360),
                            curve: Curves.easeOutCubic,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight:
                                  isSelected ? FontWeight.w700 : FontWeight.w500,
                              color: isSelected
                                  ? Colors.white
                                  : (custom?.toggleButtonTextColor ??
                                      Colors.black87),
                            ),
                            child: Text(
                              labels[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
