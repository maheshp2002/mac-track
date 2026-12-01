import 'package:flutter/material.dart';

class AppColors {
  static const Color secondary = Color(0xFF0EA5E9);
  static const Color backgroundLight = Color(0xFFF5F7FA);
  static const Color backgroundDark = Color(0xFF0E1116);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceDark = Color(0xFF161B22);
  static const Color borderLight = Color(0xFFE5E7EB);
  static const Color borderDark = Color(0xFF262C36);

  static const Color gradientStart = Color(0xFF0E1116);
  static const Color gradientMiddle = Color(0xFF12161D);
  static const Color gradientEnd = Color(0xFF171C24);

  static const Color primaryGreen = Color(0xFF10B981);
  static const Color secondaryGreen = Color(0xFF059669);
  static const Color mintAccent = Color(0xFF34D399);

  static const Color filterButtonBlack = Color(0xFF1E293B);
  static const Color filterButtonWhite = Color(0xFFFBFBFB);
  static const Color filterButtonGreen = Color(0xFF059669);
  static const Color linkColor = Color(0xFF0284C7);
  static const Color danger = Color(0xFFDC2626);
  static const Color warning = Color(0xFFD97706);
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
  static final ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: const ColorScheme.light(
      primary: AppColors.secondaryGreen,
      secondary: AppColors.primaryGreen,
      surface: AppColors.surfaceLight,
      error: AppColors.danger,
    ),
    extensions: <ThemeExtension<AppThemeExtension>>[
      AppThemeExtension(
        toggleButtonBorderColor: AppColors.secondaryGreen,
        toggleButtonFillColor: AppColors.secondaryGreen,
        toggleButtonSelectedColor: Colors.white,
        toggleButtonTextColor: const Color(0xFF374151),
        toggleButtonBackgroundColor: const Color(0xFFE5E7EB),
        modalBackgroundColor: AppColors.backgroundLight,
        chipBackgroundColor: const Color(0xFFF3F4F6),
        dropdownBorderColor: AppColors.borderLight,
        dropdownIconColor: const Color(0xFF4B5563),
        cardBackgroundColor: AppColors.surfaceLight,
        cardBorderColor: AppColors.borderLight,
        mutedTextColor: const Color(0xFF6B7280),
      ),
    ],
    dialogTheme: const DialogThemeData(
      backgroundColor: AppColors.surfaceLight,
      surfaceTintColor: Colors.transparent,
    ),
    iconTheme: const IconThemeData(color: Color(0xFF1F2937)),
    primaryColor: AppColors.secondaryGreen,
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
    extensions: <ThemeExtension<AppThemeExtension>>[
      AppThemeExtension(
        toggleButtonBorderColor: AppColors.borderDark,
        toggleButtonFillColor: AppColors.secondaryGreen,
        toggleButtonSelectedColor: Colors.white,
        toggleButtonTextColor: const Color(0xFFD1D5DB),
        toggleButtonBackgroundColor: const Color(0xFF1F242D),
        modalBackgroundColor: AppColors.backgroundDark,
        chipBackgroundColor: const Color(0xFF1F242D),
        dropdownBorderColor: AppColors.borderDark,
        dropdownIconColor: const Color(0xFF9CA3AF),
        cardBackgroundColor: AppColors.surfaceDark,
        cardBorderColor: AppColors.borderDark,
        mutedTextColor: const Color(0xFF9CA3AF),
      ),
    ],
    iconTheme: const IconThemeData(color: Color(0xFFF3F4F6)),
    dialogTheme: const DialogThemeData(
      backgroundColor: AppColors.surfaceDark,
      surfaceTintColor: Colors.transparent,
    ),
    primaryColor: AppColors.primaryGreen,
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

  static BoxDecoration getBackgroundDecoration(ThemeMode themeMode) {
    return BoxDecoration(
      color: themeMode == ThemeMode.dark
          ? AppColors.backgroundDark
          : AppColors.backgroundLight,
    );
  }
}
