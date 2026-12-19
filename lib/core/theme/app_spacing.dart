import 'package:flutter/material.dart';

/// Token jarak dan ukuran layout dari DOMAS Design System.
class AppSpacing {
  const AppSpacing._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double gutter = 12.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;

  // Shell & Breakpoints
  static const double sidebarWidth = 256.0;
  static const double topbarHeight = 64.0;
  static const double mobileTopbarHeight = 56.0;
  static const double tabletBreakpoint = 768.0;
  static const double desktopBreakpoint = 1024.0;

  // Component sizing
  static const double buttonMinHeight = 48.0;
  static const double inputMinHeight = 48.0;
  static const double checkboxSize = 18.0;
  static const double progressBarHeight = 8.0;
}

/// Token border & shape: Minimalis Modern (rounded 16px kartu, 12px kontrol).
class AppBorders {
  const AppBorders._();

  static const double radius = 16.0;
  static const double controlRadiusValue = 12.0;

  static final BorderRadius cardRadius = BorderRadius.circular(radius);
  static final BorderRadius controlRadius = BorderRadius.circular(
    controlRadiusValue,
  );
  static const BorderRadius zeroRadius = BorderRadius.all(Radius.circular(16.0));

  static final RoundedRectangleBorder cardShape = RoundedRectangleBorder(
    borderRadius: cardRadius,
  );
  static final RoundedRectangleBorder controlShape = RoundedRectangleBorder(
    borderRadius: controlRadius,
  );
  static const RoundedRectangleBorder zeroShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(12.0)),
  );

  static const double hairlineWidth = 1.0;
}
