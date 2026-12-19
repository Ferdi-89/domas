import 'package:material_ui/material_ui.dart';

/// Token jarak dan ukuran layout dari Stitch INISIATOR Design System.
class AppSpacing {
  const AppSpacing._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double gutter = 12.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;

  // Shell & Breakpoints
  static const double sidebarWidth = 240.0;
  static const double topbarHeight = 64.0;
  static const double tabletBreakpoint = 768.0;
  static const double desktopBreakpoint = 1024.0;

  // Component sizing
  static const double buttonMinHeight = 48.0;
  static const double inputMinHeight = 48.0;
  static const double checkboxSize = 18.0;
  static const double progressBarHeight = 8.0;
}

/// Token border & shape: strict 0px radius dan 1px solid hairline tanpa elevasi.
class AppBorders {
  const AppBorders._();

  static const double radius = 0.0;
  static const BorderRadius zeroRadius = BorderRadius.zero;
  static const RoundedRectangleBorder zeroShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.zero,
  );
  static const double hairlineWidth = 1.0;
}
