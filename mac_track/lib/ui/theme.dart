import 'package:flutter/material.dart';

class AppColors {
  static const Color secondary = Color(0xFF0EA5E9);
  static const Color backgroundLight = Color(0xFFF5F7FA);
  static const Color backgroundDark = Color(0xFF0D0F14);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceDark = Color(0xFF151820);
  static const Color borderLight = Color(0xFFE2E8F0);
  static const Color borderDark = Color(0x1FFFFFFF); // ~12% subtle hairline

  static const Color gradientStart = Color(0xFF0D0F14);
  static const Color gradientMiddle = Color(0xFF12151C);
  static const Color gradientEnd = Color(0xFF161A22);

  static const Color primaryGreen = Color(0xFF10B981);
  static const Color secondaryGreen = Color(0xFF059669);
  static const Color mintAccent = Color(0xFF34D399);

  // Fluorescent chart palette
  static const Color neonOutflow = Color(0xFFE8FF59);
  static const Color neonInflow = Color(0xFF00F5D4);
  static const Color neonCoral = Color(0xFFFF5C8A);

  static const Color filterButtonBlack = Color(0xFF1E293B);
  static const Color filterButtonWhite = Color(0xFFFBFBFB);
  static const Color filterButtonGreen = Color(0xFF059669);
  static const Color linkColor = Color(0xFF0284C7);
  static const Color danger = Color(0xFFEF4444);
  static const Color warning = Color(0xFFF59E0B);
  static const Color white = Color(0xFFFFFFFF);
  static const Color white70 = Color(0xB3FFFFFF);
  static const Color black87 = Color(0xDD000000);
  static const Color transparent = Color(0x00000000);
  static const Color purple = Color(0xFF7C3AED);
  static const Color amber = Color(0xFFD97706);
  static const Color toggleButtonBackgroundColor = Color(0xFFE5E7EB);
}

class AppTextStyles {
  static const TextStyle headline = TextStyle(
    fontSize: 28.0,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    color: Colors.white,
  );

  static const TextStyle appBarTitle = TextStyle(
    fontSize: 20.0,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    color: Colors.white,
  );

  static const TextStyle bodyText = TextStyle(
    fontSize: 15.0,
    color: Colors.white,
  );

  static const TextStyle labelTextWhite = TextStyle(
    fontSize: 14.0,
    color: Colors.white,
  );

  static const TextStyle labelTextBlack = TextStyle(
    fontSize: 14.0,
    color: Color(0xFF111827),
  );
}

class AppThemeExtension extends ThemeExtension<AppThemeExtension> {
  final Color toggleButtonBorderColor;
  final Color toggleButtonFillColor;
  final Color toggleButtonSelectedColor;
  final Color toggleButtonTextColor;
  final Color toggleButtonBackgroundColor;
  final Color modalBackgroundColor;
  final Color chipBackgroundColor;
  final Color dropdownBorderColor;
  final Color dropdownIconColor;
  final Color cardBackgroundColor;
  final Color cardBorderColor;
  final Color mutedTextColor;

  AppThemeExtension({
    required this.toggleButtonBorderColor,
    required this.toggleButtonFillColor,
    required this.toggleButtonSelectedColor,
    required this.toggleButtonTextColor,
    required this.toggleButtonBackgroundColor,
    required this.modalBackgroundColor,
    required this.chipBackgroundColor,
    required this.dropdownBorderColor,
    required this.dropdownIconColor,
    required this.cardBackgroundColor,
    required this.cardBorderColor,
    required this.mutedTextColor,
  });

  @override
  AppThemeExtension copyWith({
    Color? toggleButtonBorderColor,
    Color? toggleButtonFillColor,
    Color? toggleButtonSelectedColor,
    Color? toggleButtonTextColor,
    Color? toggleButtonBackgroundColor,
    Color? modalBackgroundColor,
    Color? chipBackgroundColor,
    Color? dropdownBorderColor,
    Color? dropdownIconColor,
    Color? cardBackgroundColor,
    Color? cardBorderColor,
    Color? mutedTextColor,
  }) {
    return AppThemeExtension(
      toggleButtonBorderColor:
          toggleButtonBorderColor ?? this.toggleButtonBorderColor,
      toggleButtonFillColor:
          toggleButtonFillColor ?? this.toggleButtonFillColor,
      toggleButtonSelectedColor:
          toggleButtonSelectedColor ?? this.toggleButtonSelectedColor,
      toggleButtonTextColor:
          toggleButtonTextColor ?? this.toggleButtonTextColor,
      toggleButtonBackgroundColor:
          toggleButtonBackgroundColor ?? this.toggleButtonBackgroundColor,
      modalBackgroundColor: modalBackgroundColor ?? this.modalBackgroundColor,
      chipBackgroundColor: chipBackgroundColor ?? this.chipBackgroundColor,
      dropdownBorderColor: dropdownBorderColor ?? this.dropdownBorderColor,
      dropdownIconColor: dropdownIconColor ?? this.dropdownIconColor,
      cardBackgroundColor: cardBackgroundColor ?? this.cardBackgroundColor,
      cardBorderColor: cardBorderColor ?? this.cardBorderColor,
      mutedTextColor: mutedTextColor ?? this.mutedTextColor,
    );
  }

  @override
  AppThemeExtension lerp(ThemeExtension<AppThemeExtension>? other, double t) {
    if (other is! AppThemeExtension) return this;
    return AppThemeExtension(
      toggleButtonBorderColor: Color.lerp(
          toggleButtonBorderColor, other.toggleButtonBorderColor, t)!,
      toggleButtonFillColor:
          Color.lerp(toggleButtonFillColor, other.toggleButtonFillColor, t)!,
      toggleButtonSelectedColor: Color.lerp(
          toggleButtonSelectedColor, other.toggleButtonSelectedColor, t)!,
      toggleButtonTextColor:
          Color.lerp(toggleButtonTextColor, other.toggleButtonTextColor, t)!,
      toggleButtonBackgroundColor: Color.lerp(
          toggleButtonBackgroundColor, other.toggleButtonBackgroundColor, t)!,
      modalBackgroundColor:
          Color.lerp(modalBackgroundColor, other.modalBackgroundColor, t)!,
      chipBackgroundColor:
          Color.lerp(chipBackgroundColor, other.chipBackgroundColor, t)!,
      dropdownBorderColor:
          Color.lerp(dropdownBorderColor, other.dropdownBorderColor, t)!,
      dropdownIconColor:
          Color.lerp(dropdownIconColor, other.dropdownIconColor, t)!,
      cardBackgroundColor:
          Color.lerp(cardBackgroundColor, other.cardBackgroundColor, t)!,
      cardBorderColor:
          Color.lerp(cardBorderColor, other.cardBorderColor, t)!,
      mutedTextColor: Color.lerp(mutedTextColor, other.mutedTextColor, t)!,
    );
  }
}

class AppTheme {
  static final _unifiedShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
  );

  static InputDecorationTheme _buildInputTheme({
    required Color borderColor,
    required Color fillColor,
    required Color labelColor,
  }) {
    final subtleBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: borderColor, width: 0.7),
    );
    return InputDecorationTheme(
      filled: true,
      fillColor: fillColor,
      labelStyle: TextStyle(color: labelColor, fontSize: 13.5),
      border: subtleBorder,
      enabledBorder: subtleBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.secondaryGreen, width: 1.1),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger, width: 0.9),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.1),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  static final ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: const ColorScheme.light(
      primary: AppColors.secondaryGreen,
      secondary: AppColors.primaryGreen,
      surface: AppColors.surfaceLight,
      error: AppColors.danger,
    ),
    dividerTheme: const DividerThemeData(
      color: Color(0xFFE5E7EB),
      thickness: 0.6,
      space: 1,
    ),
    inputDecorationTheme: _buildInputTheme(
      borderColor: const Color(0xFFD1D5DB),
      fillColor: const Color(0xFFFFFFFF),
      labelColor: const Color(0xFF4B5563),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.secondaryGreen,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        shape: _unifiedShape,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF1F2937),
        side: const BorderSide(color: Color(0xFFD1D5DB), width: 0.7),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: _unifiedShape,
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.secondaryGreen,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: _unifiedShape,
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    ),
    extensions: <ThemeExtension<AppThemeExtension>>[
      AppThemeExtension(
        toggleButtonBorderColor: const Color(0xFFE2E8F0),
        toggleButtonFillColor: AppColors.secondaryGreen,
        toggleButtonSelectedColor: Colors.white,
        toggleButtonTextColor: const Color(0xFF374151),
        toggleButtonBackgroundColor: const Color(0xFFE8ECF2),
        modalBackgroundColor: AppColors.backgroundLight,
        chipBackgroundColor: const Color(0xFFF3F4F6),
        dropdownBorderColor: const Color(0xFFD1D5DB),
        dropdownIconColor: const Color(0xFF4B5563),
        cardBackgroundColor: AppColors.surfaceLight,
        cardBorderColor: const Color(0xFFE5E7EB),
        mutedTextColor: const Color(0xFF6B7280),
      ),
    ],
    dialogTheme: const DialogThemeData(
      backgroundColor: AppColors.surfaceLight,
      surfaceTintColor: Colors.transparent,
    ),
    iconTheme: const IconThemeData(color: Color(0xFF1F2937)),
    primaryColor: AppColors.secondaryGreen,
    cardColor: AppColors.surfaceLight,
    scaffoldBackgroundColor: AppColors.backgroundLight,
    textTheme: TextTheme(
      displayLarge:
          AppTextStyles.headline.copyWith(color: const Color(0xFF111827)),
      titleLarge: AppTextStyles.headline.copyWith(
          color: const Color(0xFF111827),
          fontSize: 18,
          fontWeight: FontWeight.w600),
      bodyLarge:
          AppTextStyles.bodyText.copyWith(color: const Color(0xFF1F2937)),
      bodyMedium: AppTextStyles.bodyText
          .copyWith(color: const Color(0xFF4B5563), fontSize: 14),
      headlineLarge: AppTextStyles.bodyText.copyWith(
          color: const Color(0xFF111827),
          fontSize: 18,
          fontWeight: FontWeight.w700),
      displayMedium: AppTextStyles.appBarTitle.copyWith(
          color: const Color(0xFF111827), fontWeight: FontWeight.w700),
      labelSmall: AppTextStyles.appBarTitle.copyWith(
          color: const Color(0xFF4B5563),
          fontSize: 13,
          fontWeight: FontWeight.w500),
      bodySmall: AppTextStyles.appBarTitle.copyWith(
          color: const Color(0xFF6B7280),
          fontSize: 12,
          fontWeight: FontWeight.w400),
    ),
    drawerTheme: const DrawerThemeData(
      backgroundColor: AppColors.surfaceLight,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.backgroundLight,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
  );

  static final ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.primaryGreen,
      secondary: AppColors.secondaryGreen,
      surface: AppColors.surfaceDark,
      error: AppColors.danger,
    ),
    dividerTheme: DividerThemeData(
      color: Colors.white.withValues(alpha: 0.08),
      thickness: 0.6,
      space: 1,
    ),
    inputDecorationTheme: _buildInputTheme(
      borderColor: Colors.white.withValues(alpha: 0.11),
      fillColor: const Color(0xFF151820),
      labelColor: const Color(0xFF9CA3AF),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.secondaryGreen,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        shape: _unifiedShape,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFFE5E7EB),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.11), width: 0.7),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: _unifiedShape,
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primaryGreen,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: _unifiedShape,
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    ),
    extensions: <ThemeExtension<AppThemeExtension>>[
      AppThemeExtension(
        toggleButtonBorderColor: Colors.white.withValues(alpha: 0.08),
        toggleButtonFillColor: AppColors.secondaryGreen,
        toggleButtonSelectedColor: Colors.white,
        toggleButtonTextColor: const Color(0xFFD1D5DB),
        toggleButtonBackgroundColor: const Color(0xFF1B202B),
        modalBackgroundColor: AppColors.backgroundDark,
        chipBackgroundColor: const Color(0xFF1A1F29),
        dropdownBorderColor: Colors.white.withValues(alpha: 0.11),
        dropdownIconColor: const Color(0xFF9CA3AF),
        cardBackgroundColor: AppColors.surfaceDark,
        cardBorderColor: Colors.white.withValues(alpha: 0.08),
        mutedTextColor: const Color(0xFF9CA3AF),
      ),
    ],
    dialogTheme: const DialogThemeData(
      backgroundColor: AppColors.surfaceDark,
      surfaceTintColor: Colors.transparent,
    ),
    iconTheme: const IconThemeData(color: Color(0xFFF3F4F6)),
    primaryColor: AppColors.primaryGreen,
    cardColor: AppColors.surfaceDark,
    scaffoldBackgroundColor: AppColors.backgroundDark,
    textTheme: TextTheme(
      displayLarge: AppTextStyles.headline.copyWith(color: Colors.white),
      titleLarge: AppTextStyles.headline.copyWith(
          color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
      bodyLarge:
          AppTextStyles.bodyText.copyWith(color: const Color(0xFFF3F4F6)),
      bodyMedium: AppTextStyles.bodyText
          .copyWith(color: const Color(0xFFD1D5DB), fontSize: 14),
      headlineLarge: AppTextStyles.bodyText.copyWith(
          color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
      displayMedium: AppTextStyles.appBarTitle
          .copyWith(color: Colors.white, fontWeight: FontWeight.w700),
      labelSmall: AppTextStyles.appBarTitle.copyWith(
          color: const Color(0xFF9CA3AF),
          fontSize: 13,
          fontWeight: FontWeight.w500),
      bodySmall: AppTextStyles.appBarTitle.copyWith(
          color: const Color(0xFF9CA3AF),
          fontSize: 12,
          fontWeight: FontWeight.w400),
    ),
    drawerTheme: const DrawerThemeData(
      backgroundColor: AppColors.surfaceDark,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.backgroundDark,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
  );

  static BoxDecoration getBackgroundDecoration(
    ThemeMode themeMode, [
    BuildContext? context,
  ]) {
    final isDark = context != null
        ? Theme.of(context).brightness == Brightness.dark
        : (themeMode == ThemeMode.dark ||
            (themeMode == ThemeMode.system &&
                WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                    Brightness.dark));
    return BoxDecoration(
      color: isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
    );
  }
}
