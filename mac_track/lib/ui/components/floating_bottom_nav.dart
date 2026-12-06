import 'package:feather_icons/feather_icons.dart';
import 'package:flutter/material.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/nav_clipper.dart';

class FloatingBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback? onAdd;
  final bool addEnabled;

  const FloatingBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.onAdd,
    this.addEnabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final isDark = theme.brightness == Brightness.dark;

    const double barHeight = 64;
    const double fabSize = 56;
    const double fabRadius = fabSize / 2;
    const double notchMargin = 6;
    const double borderRadius = 24;

    final clipper = NavClipper(
      borderRadius: borderRadius,
      fabRadius: fabRadius,
      notchMargin: notchMargin,
    );

    final surfaceColor = isDark
        ? const Color(0xFF151922)
        : (custom?.cardBackgroundColor ?? Colors.white);
    final borderColor =
        custom?.cardBorderColor ?? Colors.grey.withValues(alpha: 0.2);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: SizedBox(
          height: barHeight + 24,
          child: Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              // Subtle elevation shadow under the curved bar
              Positioned(
                left: 8,
                right: 8,
                bottom: 2,
                height: barHeight - 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(borderRadius),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black
                            .withValues(alpha: isDark ? 0.42 : 0.10),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                ),
              ),

              // Curved Cradle Dock
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: barHeight,
                child: ClipPath(
                  clipper: clipper,
                  child: CustomPaint(
                    foregroundPainter: NavBorderPainter(
                      clipper: clipper,
                      borderColor: borderColor,
                      strokeWidth: 0.8,
                    ),
                    child: Container(
                      color: surfaceColor,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: _NavTabItem(
                              icon: FeatherIcons.home,
                              activeIcon: FeatherIcons.home,
                              label: 'Home',
                              isSelected: currentIndex == 0,
                              onTap: () => onTap(0),
                            ),
                          ),
                          Expanded(
                            child: _NavTabItem(
                              icon: FeatherIcons.trendingUp,
                              activeIcon: FeatherIcons.trendingUp,
                              label: 'Insights',
                              isSelected: currentIndex == 1,
                              onTap: () => onTap(1),
                            ),
                          ),
                          const SizedBox(width: fabSize + 24),
                          Expanded(
                            child: _NavTabItem(
                              icon: FeatherIcons.fileText,
                              activeIcon: FeatherIcons.fileText,
                              label: 'Reports',
                              isSelected: currentIndex == 2,
                              onTap: () => onTap(2),
                            ),
                          ),
                          Expanded(
                            child: _NavTabItem(
                              icon: FeatherIcons.briefcase,
                              activeIcon: FeatherIcons.briefcase,
                              label: 'Banks',
                              isSelected: currentIndex == 3,
                              onTap: () => onTap(3),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Popped-up Circular + Button
              Positioned(
                bottom: barHeight - fabRadius - 2,
                child: _CircularAddFab(
                  size: fabSize,
                  enabled: addEnabled && onAdd != null,
                  onTap: onAdd,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted =
        theme.extension<AppThemeExtension>()?.mutedTextColor ?? Colors.grey;
    const activeColor = AppColors.primaryGreen;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: isSelected ? 1.14 : 1.0,
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              child: Icon(
                isSelected ? activeIcon : icon,
                size: 22,
                color: isSelected ? activeColor : muted,
              ),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? activeColor : muted,
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 2),
            AnimatedContainer(
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              width: isSelected ? 16 : 0,
              height: 2.5,
              decoration: BoxDecoration(
                color: activeColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircularAddFab extends StatefulWidget {
  final double size;
  final bool enabled;
  final VoidCallback? onTap;

  const _CircularAddFab({
    required this.size,
    required this.enabled,
    required this.onTap,
  });

  @override
  State<_CircularAddFab> createState() => _CircularAddFabState();
}

class _CircularAddFabState extends State<_CircularAddFab> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.enabled && widget.onTap != null;
    return AnimatedScale(
      scale: (isEnabled && _pressed) ? 0.90 : 1.0,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      child: GestureDetector(
        onTap: isEnabled ? widget.onTap : null,
        onTapDown: isEnabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: isEnabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: isEnabled ? () => setState(() => _pressed = false) : null,
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: isEnabled
                  ? const [AppColors.primaryGreen, AppColors.secondaryGreen]
                  : [
                      Colors.grey.shade500.withValues(alpha: 0.45),
                      Colors.grey.shade600.withValues(alpha: 0.45),
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: isEnabled
                ? [
                    BoxShadow(
                      color: AppColors.primaryGreen.withValues(alpha: 0.42),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Icon(
            FeatherIcons.plus,
            color: isEnabled
                ? Colors.white
                : Colors.white.withValues(alpha: 0.55),
            size: 28,
          ),
        ),
      ),
    );
  }
}
