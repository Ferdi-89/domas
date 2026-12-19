import 'package:flutter/material.dart';

import '../../features/accounts/domain/cash_account.dart';
import '../../features/transactions/domain/ledger_transaction.dart';
import 'app_colors.dart';
import 'app_typography.dart';

class CategoryVisual {
  const CategoryVisual({
    required this.icon,
    required this.accent,
    required this.tint,
    required this.onTint,
  });

  final IconData icon;
  final Color accent;
  final Color tint;
  final Color onTint;
}

class AccountVisual {
  const AccountVisual({
    required this.icon,
    required this.bgColor,
    required this.fgColor,
  });

  final IconData icon;
  final Color bgColor;
  final Color fgColor;
}

/// Pemetaan visual kategori dan akun kas agar konsisten dengan Google Stitch.
class LedgerVisuals {
  const LedgerVisuals._();

  static const List<CategoryVisual> _paletteCycle = <CategoryVisual>[
    CategoryVisual(
      icon: Icons.home_outlined,
      accent: AppColors.googleBlue,
      tint: AppColors.tintBlue,
      onTint: AppColors.onTintBlue,
    ),
    CategoryVisual(
      icon: Icons.restaurant_outlined,
      accent: AppColors.googleGreen,
      tint: AppColors.tintGreen,
      onTint: AppColors.onTintGreen,
    ),
    CategoryVisual(
      icon: Icons.directions_subway_outlined,
      accent: AppColors.googleYellow,
      tint: AppColors.tintYellow,
      onTint: AppColors.onTintYellow,
    ),
    CategoryVisual(
      icon: Icons.movie_outlined,
      accent: AppColors.googleRed,
      tint: AppColors.tintRed,
      onTint: AppColors.onTintRed,
    ),
  ];

  static CategoryVisual forCategoryName(
    String name, {
    TransactionType? type,
    int fallbackIndex = 0,
  }) {
    final lower = name.trim().toLowerCase();
    if (lower.contains('kos') ||
        lower.contains('sewa') ||
        lower.contains('hunian')) {
      return const CategoryVisual(
        icon: Icons.home_outlined,
        accent: AppColors.googleBlue,
        tint: AppColors.tintBlue,
        onTint: AppColors.onTintBlue,
      );
    }
    if (lower.contains('kopi') ||
        lower.contains('jajan') ||
        lower.contains('snack') ||
        lower.contains('kafe')) {
      return const CategoryVisual(
        icon: Icons.local_cafe_outlined,
        accent: AppColors.googleRed,
        tint: AppColors.tintRed,
        onTint: AppColors.onTintRed,
      );
    }
    if (lower.contains('makan') ||
        lower.contains('food') ||
        lower.contains('kuliner')) {
      return const CategoryVisual(
        icon: Icons.restaurant_outlined,
        accent: AppColors.googleGreen,
        tint: AppColors.tintGreen,
        onTint: AppColors.onTintGreen,
      );
    }
    if (lower.contains('transport') ||
        lower.contains('ojek') ||
        lower.contains('bensin') ||
        lower.contains('krl')) {
      return const CategoryVisual(
        icon: Icons.directions_subway_outlined,
        accent: AppColors.googleYellow,
        tint: AppColors.tintYellow,
        onTint: AppColors.onTintYellow,
      );
    }
    if (lower.contains('hiburan') ||
        lower.contains('bioskop') ||
        lower.contains('game')) {
      return const CategoryVisual(
        icon: Icons.movie_outlined,
        accent: AppColors.googleRed,
        tint: AppColors.tintRed,
        onTint: AppColors.onTintRed,
      );
    }
    if (lower.contains('beasiswa') ||
        lower.contains('kuliah') ||
        lower.contains('buku') ||
        lower.contains('pendidikan')) {
      return const CategoryVisual(
        icon: Icons.school_outlined,
        accent: AppColors.googleBlue,
        tint: AppColors.tintBlue,
        onTint: AppColors.onTintBlue,
      );
    }
    if (lower.contains('freelance') ||
        lower.contains('proyek') ||
        lower.contains('gaji')) {
      return const CategoryVisual(
        icon: Icons.work_outline,
        accent: AppColors.googleGreen,
        tint: AppColors.tintGreen,
        onTint: AppColors.onTintGreen,
      );
    }
    if (lower.contains('saku') ||
        lower.contains('tabung') ||
        lower.contains('invest') ||
        type == TransactionType.income) {
      return const CategoryVisual(
        icon: Icons.payments_outlined,
        accent: AppColors.googleGreen,
        tint: AppColors.tintGreen,
        onTint: AppColors.onTintGreen,
      );
    }

    final cycled = _paletteCycle[fallbackIndex % _paletteCycle.length];
    return CategoryVisual(
      icon: Icons.category_outlined,
      accent: cycled.accent,
      tint: cycled.tint,
      onTint: cycled.onTint,
    );
  }

  static AccountVisual forAccount(CashAccount account) {
    switch (account.type) {
      case AccountType.bank:
        return const AccountVisual(
          icon: Icons.account_balance,
          bgColor: AppColors.tintBlue,
          fgColor: AppColors.onTintBlue,
        );
      case AccountType.eWallet:
        return const AccountVisual(
          icon: Icons.qr_code_2,
          bgColor: AppColors.tintGreen,
          fgColor: AppColors.onTintGreen,
        );
      case AccountType.cash:
        return const AccountVisual(
          icon: Icons.payments_outlined,
          bgColor: AppColors.tintYellow,
          fgColor: AppColors.onTintYellow,
        );
      case AccountType.investment:
        return const AccountVisual(
          icon: Icons.savings_outlined,
          bgColor: AppColors.tintBlue,
          fgColor: AppColors.onTintBlue,
        );
    }
  }

  /// Ikon kotak 32/36/40/44px untuk akun kas dengan badge khusus BCA / GoPay
  /// mengikuti referensi HTML `saldo.html` & `tambah_transaksi.html`.
  static Widget accountBadge(CashAccount account, {double size = 40}) {
    final lower = account.name.trim().toLowerCase();
    final radius = size >= 40 ? 12.0 : 10.0;

    if (lower.contains('bca')) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFF0060AF),
          borderRadius: BorderRadius.circular(radius),
        ),
        alignment: Alignment.center,
        child: Text(
          'BCA',
          style: AppTypography.labelSm(color: AppColors.onPrimary).copyWith(
            fontWeight: FontWeight.w800,
            fontSize: size >= 40 ? 12 : 10,
            letterSpacing: 0.4,
          ),
        ),
      );
    }

    if (lower.contains('gopay')) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFF00AED6),
          borderRadius: BorderRadius.circular(radius),
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.account_balance_wallet,
          color: AppColors.onPrimary,
          size: size * 0.5,
        ),
      );
    }

    final visual = forAccount(account);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: visual.bgColor,
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: Icon(
        visual.icon,
        color: visual.fgColor,
        size: size * 0.5,
      ),
    );
  }
}
