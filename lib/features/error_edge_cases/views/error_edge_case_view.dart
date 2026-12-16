import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../models/system_error_case.dart';

/// Reusable Feature 13 recovery surface matching `13_error_edge_cases/code.html`.
/// Can be embedded inline as a full body state (e.g. inside Screen 11 when GPS
/// or expiry blocks continuation) or hosted by [ErrorEdgeCaseScreen].
class ErrorEdgeCaseView extends StatelessWidget {
  final SystemErrorCase errorCase;
  final String? courseCode;
  final String? customTitle;
  final String? customDescription;
  final String headerRightLabel;
  final bool showStateSelector;
  final ValueChanged<SystemErrorCase>? onCaseSelected;
  final bool isProcessing;
  final VoidCallback onPrimaryPressed;
  final VoidCallback onReturnToClassesPressed;

  const ErrorEdgeCaseView({
    super.key,
    required this.errorCase,
    this.courseCode,
    this.customTitle,
    this.customDescription,
    this.headerRightLabel = 'System States',
    this.showStateSelector = false,
    this.onCaseSelected,
    this.isProcessing = false,
    required this.onPrimaryPressed,
    required this.onReturnToClassesPressed,
  });

  @override
  Widget build(BuildContext context) {
    final SystemErrorCaseSpec spec = errorCase.spec(
      courseCode: courseCode,
      customTitle: customTitle,
      customDescription: customDescription,
    );

    return Column(
      children: <Widget>[
        // Header matching 13_error_edge_cases/code.html
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageX,
            AppSpacing.lg,
            AppSpacing.pageX,
            AppSpacing.md,
          ),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppColors.outlineVariant),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  InkWell(
                    onTap: onReturnToClassesPressed,
                    borderRadius: AppRadii.smRadius,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                        horizontal: AppSpacing.xs,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(
                            Icons.arrow_back,
                            size: 20,
                            color: AppColors.onSurfaceVariant,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            'Classes',
                            style: AppTypography.labelLg.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      headerRightLabel,
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySm,
                    ),
                  ),
                ],
              ),
              if (showStateSelector && onCaseSelected != null) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: SystemErrorCase.values
                      .map((SystemErrorCase item) {
                        final bool selected = item == errorCase;
                        return InkWell(
                          onTap: () => onCaseSelected!(item),
                          borderRadius: AppRadii.smRadius,
                          child: AnimatedContainer(
                            duration: AppDurations.stateChange,
                            curve: AppCurves.stateChange,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xs + 2,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppColors.surfaceElevated
                                  : AppColors.surface,
                              borderRadius: AppRadii.smRadius,
                              border: Border.all(
                                color: selected
                                    ? AppColors.primary
                                    : AppColors.outlineVariant,
                              ),
                            ),
                            child: Text(
                              item.tabLabel,
                              style: AppTypography.labelMd.copyWith(
                                color: selected
                                    ? AppColors.primary
                                    : AppColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        );
                      })
                      .toList(growable: false),
                ),
              ],
            ],
          ),
        ),

        // Calm, Actionable Centered Error Body
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pageX,
                  vertical: AppSpacing.lg,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - AppSpacing.lg * 2)
                        .clamp(0.0, double.infinity),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.outline),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              spec.icon,
                              size: 28,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            spec.title,
                            textAlign: TextAlign.center,
                            style: AppTypography.headlineMd,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            spec.description,
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyMd.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        // Action Buttons Footer
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.pageX,
              AppSpacing.md,
              AppSpacing.pageX,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AppPrimaryButton(
                  label: spec.primaryActionLabel,
                  isLoading: isProcessing,
                  onPressed: isProcessing
                      ? null
                      : () {
                          if (spec.errorCase == SystemErrorCase.sessionExpired &&
                              spec.secondaryActionLabel == null) {
                            onReturnToClassesPressed();
                          } else {
                            onPrimaryPressed();
                          }
                        },
                ),
                if (spec.secondaryActionLabel != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  AppSecondaryButton(
                    label: spec.secondaryActionLabel!,
                    onPressed: isProcessing ? null : onReturnToClassesPressed,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
