import 'package:flutter/material.dart';

/// 8px spatial grid spacing, border radius, and motion tokens from the design system.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  static const double pageX = 16;
  static const double pageY = 16;

  static const EdgeInsets pagePadding = EdgeInsets.symmetric(
    horizontal: pageX,
    vertical: lg,
  );
}

abstract final class AppRadii {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double full = 9999;

  static final BorderRadius smRadius = BorderRadius.circular(sm);
  static final BorderRadius mdRadius = BorderRadius.circular(md);
  static final BorderRadius lgRadius = BorderRadius.circular(lg);
  static final BorderRadius xlRadius = BorderRadius.circular(xl);
}

abstract final class AppDurations {
  static const Duration stateChange = Duration(milliseconds: 120);
  static const Duration surfaceEnter = Duration(milliseconds: 220);
  static const Duration surfaceExit = Duration(milliseconds: 150);
}

abstract final class AppCurves {
  static const Curve stateChange = Curves.easeOut;
  static const Curve surfaceEnter = Cubic(0.2, 0, 0, 1);
  static const Curve surfaceExit = Cubic(0.3, 0, 1, 1);
}
