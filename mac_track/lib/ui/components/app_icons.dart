import 'package:flutter/material.dart';

class CategoryVisual {
  final IconData icon;
  final Color color;

  const CategoryVisual(this.icon, this.color);
}

class BankVisual {
  final String code;
  final Color color;
  final IconData icon;

  const BankVisual({
    required this.code,
    required this.color,
    this.icon = Icons.account_balance_rounded,
  });
}

class AppIcons {
  static CategoryVisual categoryVisual(String? categoryName) {
    final key = (categoryName ?? '').trim().toLowerCase();

    if (key.contains('food') || key.contains('dining') || key.contains('restaurant')) {
      return const CategoryVisual(Icons.restaurant_rounded, Color(0xFFEA580C));
    }
    if (key.contains('grocery') || key.contains('supermarket')) {
      return const CategoryVisual(Icons.shopping_basket_rounded, Color(0xFF16A34A));
    }
    if (key.contains('trip') ||
        key.contains('vacation') ||
        key.contains('holiday') ||
        key.contains('resort') ||
        key.contains('tour')) {
      return const CategoryVisual(Icons.luggage_rounded, Color(0xFF0891B2));
    }
    if (key.contains('travel') || key.contains('cab') || key.contains('flight')) {
      return const CategoryVisual(Icons.directions_car_rounded, Color(0xFF0284C7));
    }
    if (key.contains('shop') || key.contains('amazon') || key.contains('flipkart')) {
      return const CategoryVisual(Icons.shopping_bag_rounded, Color(0xFFDB2777));
    }
    if (key.contains('entertain') || key.contains('movie') || key.contains('ott')) {
      return const CategoryVisual(Icons.movie_rounded, Color(0xFF7C3AED));
    }
    if (key.contains('electric')) {
      return const CategoryVisual(Icons.bolt_rounded, Color(0xFFD97706));
    }
    if (key.contains('water')) {
      return const CategoryVisual(Icons.water_drop_rounded, Color(0xFF0891B2));
    }
    if (key.contains('utilit') || key.contains('bill') || key.contains('recharge')) {
      return const CategoryVisual(Icons.receipt_long_rounded, Color(0xFFCA8A04));
    }
    if (key.contains('fuel') || key.contains('petrol') || key.contains('diesel')) {
      return const CategoryVisual(Icons.local_gas_station_rounded, Color(0xFFDC2626));
    }
    if (key.contains('fitness') || key.contains('gym')) {
      return const CategoryVisual(Icons.fitness_center_rounded, Color(0xFF059669));
    }
    if (key.contains('health') || key.contains('medical') || key.contains('hospital')) {
      return const CategoryVisual(Icons.medical_services_rounded, Color(0xFFE11D48));
    }
    if (key.contains('educat') || key.contains('school') || key.contains('college')) {
      return const CategoryVisual(Icons.school_rounded, Color(0xFF4F46E5));
    }
    if (key.contains('rent') || key.contains('house')) {
      return const CategoryVisual(Icons.home_rounded, Color(0xFF0D9488));
    }
    if (key.contains('salary') || key.contains('income') || key.contains('payroll')) {
      return const CategoryVisual(Icons.payments_rounded, Color(0xFF059669));
    }
    if (key.contains('self transfer') || key.contains('self bank')) {
      return const CategoryVisual(Icons.sync_alt_rounded, Color(0xFF0284C7));
    }
    if (key.contains('transfer') || key.contains('upi') || key.contains('neft')) {
      return const CategoryVisual(Icons.swap_horiz_rounded, Color(0xFF2563EB));
    }
    if (key.contains('insur')) {
      return const CategoryVisual(Icons.verified_user_rounded, Color(0xFF0F766E));
    }
    if (key.contains('tax') || key.contains('gst')) {
      return const CategoryVisual(Icons.account_balance_rounded, Color(0xFF475569));
    }

    return const CategoryVisual(Icons.category_rounded, Color(0xFF64748B));
  }

  static BankVisual bankVisual(String? bankIdOrName) {
    final key = (bankIdOrName ?? '').trim().toLowerCase();

    if (key.contains('hdfc')) {
      return const BankVisual(code: 'HDFC', color: Color(0xFF004C8F));
    }
    if (key.contains('icici')) {
      return const BankVisual(code: 'ICICI', color: Color(0xFFB02A30));
    }
    if (key.contains('sbi') || key.contains('state bank')) {
      return const BankVisual(code: 'SBI', color: Color(0xFF1A5DAD));
    }
    if (key.contains('kotak')) {
      return const BankVisual(code: 'KOTAK', color: Color(0xFFED1C24));
    }
    if (key.contains('federal')) {
      return const BankVisual(code: 'FED', color: Color(0xFF004B8D));
    }
    if (key.contains('canara')) {
      return const BankVisual(code: 'CNRB', color: Color(0xFF0091D5));
    }
    if (key.contains('axis')) {
      return const BankVisual(code: 'AXIS', color: Color(0xFF97144D));
    }
    if (key.contains('pnb') || key.contains('punjab')) {
      return const BankVisual(code: 'PNB', color: Color(0xFFA20A3A));
    }
    if (key.contains('bob') || key.contains('baroda')) {
      return const BankVisual(code: 'BOB', color: Color(0xFFF26522));
    }
    if (key.contains('indusind')) {
      return const BankVisual(code: 'IND', color: Color(0xFF8C1D24));
    }
    if (key.contains('idfc')) {
      return const BankVisual(code: 'IDFC', color: Color(0xFF9C1D26));
    }
    if (key.contains('yes')) {
      return const BankVisual(code: 'YES', color: Color(0xFF005A9C));
    }
    if (key.contains('union')) {
      return const BankVisual(code: 'UBI', color: Color(0xFF00569C));
    }
    if (key.contains('indian')) {
      return const BankVisual(code: 'IB', color: Color(0xFF0B4F8A));
    }
    if (key.contains('bandhan')) {
      return const BankVisual(code: 'BDBL', color: Color(0xFF1D4E89));
    }
    if (key.contains('rbl')) {
      return const BankVisual(code: 'RBL', color: Color(0xFF21409A));
    }
    if (key.contains('all')) {
      return const BankVisual(
        code: 'ALL',
        color: Color(0xFF059669),
        icon: Icons.account_balance_wallet_rounded,
      );
    }

    final clean = (bankIdOrName ?? 'BK')
        .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
        .toUpperCase();
    final shortCode = clean.isEmpty
        ? 'BK'
        : (clean.length > 4 ? clean.substring(0, 4) : clean);

    return BankVisual(code: shortCode, color: const Color(0xFF334155));
  }
}

class CategoryIconBadge extends StatelessWidget {
  final String? categoryName;
  final double size;

  const CategoryIconBadge({
    super.key,
    required this.categoryName,
    this.size = 42,
  });

  @override
  Widget build(BuildContext context) {
    final visual = AppIcons.categoryVisual(categoryName);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: visual.color.withValues(alpha: isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(
        visual.icon,
        color: visual.color,
        size: size * 0.52,
      ),
    );
  }
}

class BankBadge extends StatelessWidget {
  final String? bankName;
  final double size;
  final bool onDarkSurface;

  const BankBadge({
    super.key,
    required this.bankName,
    this.size = 32,
    this.onDarkSurface = false,
  });

  @override
  Widget build(BuildContext context) {
    final visual = AppIcons.bankVisual(bankName);
    final bgColor = onDarkSurface
        ? Colors.white.withValues(alpha: 0.18)
        : visual.color.withValues(alpha: 0.12);
    final fgColor = onDarkSurface ? Colors.white : visual.color;

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Text(
        visual.code.length > 3 ? visual.code.substring(0, 3) : visual.code,
        style: TextStyle(
          color: fgColor,
          fontSize: size * 0.31,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}

/// Safe image wrapper: never displays a broken-image icon if network fails.
/// When [url] is invalid or fails to load, silently renders [fallback] (or nothing).
class SafeNetworkImage extends StatelessWidget {
  final String? url;
  final double width;
  final double height;
  final BoxFit fit;
  final Widget? fallback;

  const SafeNetworkImage({
    super.key,
    required this.url,
    this.width = 24,
    this.height = 24,
    this.fit = BoxFit.contain,
    this.fallback,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = url?.trim() ?? '';
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      return fallback ?? const SizedBox.shrink();
    }

    return Image.network(
      trimmed,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => fallback ?? const SizedBox.shrink(),
    );
  }
}

