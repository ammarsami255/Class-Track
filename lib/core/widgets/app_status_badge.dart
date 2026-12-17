import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

enum AppStatusTone { success, error, primary, info, neutral }

/// Compact status badge (`label-sm` uppercase, 8px radius).
class AppStatusBadge extends StatelessWidget {
  final String label;
  final AppStatusTone tone;

  const AppStatusBadge({
    super.key,
    required this.label,
    this.tone = AppStatusTone.success,
  });

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (tone) {
      AppStatusTone.success => (
        AppColors.successButton,
        AppColors.onSecondary,
      ),
      AppStatusTone.error => (
        AppColors.destructiveButton,
        AppColors.onSecondary,
      ),
      AppStatusTone.primary => (
        AppColors.primary,
        AppColors.onPrimary,
      ),
      AppStatusTone.info => (
        AppColors.secondary,
        AppColors.onSecondary,
      ),
      AppStatusTone.neutral => (
        AppColors.secondaryButton,
        AppColors.onSurface,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadii.smRadius,
      ),
      child: Text(
        label.toUpperCase(),
        style: AppTypography.labelSm.copyWith(
          color: fg,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}
