import 'package:flutter/material.dart';

/// Semantic color palette defined by the ClassTrack — NCTU Design System.
abstract final class AppColors {
  // Canvas & Surfaces (tonal navy stepping, no drop shadows or gradients)
  static const Color background = Color(0xFF060D24);
  static const Color onBackground = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFF0D1942);
  static const Color onSurface = Color(0xFFFFFFFF);
  static const Color surfaceElevated = Color(0xFF111F46);
  static const Color onSurfaceElevated = Color(0xFFFFFFFF);
  static const Color onSurfaceVariant = Color(0xFF94A3B8);

  // Primary (Amber-Gold reserved for primary actions & active selection states)
  static const Color primary = Color(0xFFF59E0B);
  static const Color onPrimary = Color(0xFF060D24);
  static const Color primaryDisabled = Color(0xFF9A6712);
  static const Color primaryContainer = Color(0xFF2B2111);
  static const Color onPrimaryContainer = Color(0xFFF59E0B);

  // Secondary (Cobalt Blue & solid slate fills for secondary flat buttons)
  static const Color secondary = Color(0xFF2563EB);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color secondaryButton = Color(0xFF1D316B);
  static const Color secondaryButtonDisabled = Color(0xFF132049);
  static const Color secondaryContainer = Color(0xFF13265A);
  static const Color onSecondaryContainer = Color(0xFF93C5FD);

  // Solid Flat Button Status Fills
  static const Color successButton = Color(0xFF047857);
  static const Color destructiveButton = Color(0xFFDC2626);
  static const Color destructiveButtonDisabled = Color(0xFF7F1D1D);

  // Status Colors
  static const Color success = Color(0xFF10B981);
  static const Color onSuccess = Color(0xFF060D24);
  static const Color successContainer = Color(0xFF0B292F);
  static const Color onSuccessContainer = Color(0xFF34D399);

  static const Color error = Color(0xFFEF4444);
  static const Color onError = Color(0xFF060D24);
  static const Color errorContainer = Color(0xFF2E1528);
  static const Color onErrorContainer = Color(0xFFFCA5A5);

  static const Color info = Color(0xFF38BDF8);
  static const Color onInfo = Color(0xFF060D24);
  static const Color infoContainer = Color(0xFF0E2949);
  static const Color onInfoContainer = Color(0xFF7DD3FC);

  // Outlines & Dividers
  static const Color outline = Color(0xFF24345D);
  static const Color outlineVariant = Color(0xFF18254A);
}
