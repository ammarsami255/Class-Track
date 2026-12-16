import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../viewmodels/mode_1_punch_in_viewmodel.dart';

/// Feature 10 — Mode 1 Location Punch-In (`10_mode_1_location_punch_in/code.html`),
/// implementing P5 explicit [AnimationController] + [Tween] countdown ring and
/// implicit [AnimatedContainer] / [AnimatedSwitcher] state transitions.
class Mode1LocationPunchInScreen extends StatefulWidget {
  final Mode1PunchInArgs args;

  const Mode1LocationPunchInScreen({super.key, required this.args});

  @override
  State<Mode1LocationPunchInScreen> createState() =>
      _Mode1LocationPunchInScreenState();
}

class _Mode1LocationPunchInScreenState extends State<Mode1LocationPunchInScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ringController;
  late Animation<double> _ringSweepAnimation;
  double _lastTargetProgress = 1.0;
  Mode1PunchInViewModel? _viewModel;

  @override
  void initState() {
    super.initState();
    _ringController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _ringSweepAnimation = Tween<double>(begin: 1.0, end: 1.0).animate(
      CurvedAnimation(parent: _ringController, curve: Curves.easeOut),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final Mode1PunchInViewModel vm = context.read<Mode1PunchInViewModel>();
      _viewModel = vm;
      vm.addListener(_syncRingToViewModel);
      vm.initialize(widget.args);
    });
  }

  void _syncRingToViewModel() {
    if (!mounted || _viewModel == null) return;
    final double target = _viewModel!.remainingProgress;
    if ((target - _lastTargetProgress).abs() < 0.002) return;

    _ringSweepAnimation = Tween<double>(
      begin: _ringSweepAnimation.value,
      end: target,
    ).animate(
      CurvedAnimation(parent: _ringController, curve: Curves.easeOut),
    );
    _lastTargetProgress = target;
    _ringController.forward(from: 0.0);
  }

  @override
  void dispose() {
    _viewModel?.removeListener(_syncRingToViewModel);
    _viewModel?.clear(notify: false);
    _ringController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Mode1PunchInViewModel viewModel =
        context.watch<Mode1PunchInViewModel>();
    final bool isLoading = viewModel.uiState == PunchInUiState.loading;

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: isLoading
          ? null
          : _PunchInFooterButton(
              uiState: viewModel.uiState,
              label: viewModel.buttonLabel,
              onPressed: viewModel.uiState == PunchInUiState.ready
                  ? viewModel.punchIn
                  : null,
            ),
      body: SafeArea(
        bottom: isLoading,
        child: Column(
          children: <Widget>[
            _PunchInHeader(
              courseTitle: widget.args.classSummary.displayTitle,
              studentIdentity:
                  '${widget.args.student.fullName} · ${widget.args.student.academicId}',
              pillLabel: viewModel.sessionPillLabel,
              isPillActive: viewModel.isSessionPillActive,
              onBackPressed: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: isLoading
                  ? const AppLoadingView(message: 'Loading session telemetry...')
                  : LayoutBuilder(
                      builder:
                          (BuildContext context, BoxConstraints constraints) {
                        return SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.pageX,
                            vertical: AppSpacing.lg,
                          ),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight:
                                  (constraints.maxHeight - AppSpacing.lg * 2)
                                      .clamp(0.0, double.infinity),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                AnimatedBuilder(
                                  animation: _ringController,
                                  builder: (BuildContext context, _) {
                                    return _CountdownRingIndicator(
                                      progress: _ringSweepAnimation.value,
                                      isExpired: viewModel.uiState ==
                                          PunchInUiState.expired,
                                      formattedTime:
                                          viewModel.formattedRemainingTime,
                                      remainingSeconds:
                                          viewModel.remainingSeconds,
                                    );
                                  },
                                ),
                                const SizedBox(height: AppSpacing.lg),

                                _LocationTelemetryCard(
                                  distanceText: viewModel.distanceDisplayText,
                                  isWithinRadius:
                                      viewModel.isDistanceWithinRadius,
                                  allowedRadiusText:
                                      viewModel.allowedRadiusDisplayText,
                                  accuracyText: viewModel.accuracyDisplayText,
                                  onRefreshTap: viewModel.refreshLocation,
                                ),

                                if (viewModel.errorMessage != null) ...<Widget>[
                                  const SizedBox(height: AppSpacing.md),
                                  AppErrorBanner(
                                    message: viewModel.errorMessage!,
                                    actionLabel: viewModel.recoveryActionLabel,
                                    onAction:
                                        viewModel.recoveryActionLabel != null
                                            ? viewModel.openRecoverySettings
                                            : null,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PunchInHeader extends StatelessWidget {
  final String courseTitle;
  final String studentIdentity;
  final String pillLabel;
  final bool isPillActive;
  final VoidCallback onBackPressed;

  const _PunchInHeader({
    required this.courseTitle,
    required this.studentIdentity,
    required this.pillLabel,
    required this.isPillActive,
    required this.onBackPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageX,
        AppSpacing.lg,
        AppSpacing.pageX,
        AppSpacing.md,
      ),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              InkWell(
                onTap: onBackPressed,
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
                  studentIdentity,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySm.tabular,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(courseTitle, style: AppTypography.headlineMd),
                    const SizedBox(height: 2),
                    const Text(
                      'Mode 1 · Location Punch-In',
                      style: AppTypography.bodySm,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AnimatedSwitcher(
                duration: AppDurations.stateChange,
                child: AppStatusBadge(
                  key: ValueKey<String>(pillLabel),
                  label: pillLabel,
                  tone: isPillActive
                      ? AppStatusTone.success
                      : AppStatusTone.error,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CountdownRingIndicator extends StatelessWidget {
  final double progress;
  final bool isExpired;
  final String formattedTime;
  final int remainingSeconds;

  const _CountdownRingIndicator({
    required this.progress,
    required this.isExpired,
    required this.formattedTime,
    required this.remainingSeconds,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 176,
      height: 176,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          CustomPaint(
            painter: _CountdownRingPainter(
              progress: isExpired ? 0.0 : progress,
              trackColor: AppColors.outlineVariant,
              progressColor: isExpired ? AppColors.error : AppColors.primary,
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  formattedTime,
                  style: AppTypography.headlineLg.tabular.copyWith(
                    fontSize: 32,
                    height: 1.12,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '$remainingSeconds seconds remaining',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySm.tabular,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CountdownRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color progressColor;

  const _CountdownRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 8.0;
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final Paint trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final Paint arcPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final Rect rect = Rect.fromCircle(center: center, radius: radius);
    const double startAngle = -math.pi / 2;
    final double sweepAngle = 2 * math.pi * progress.clamp(0.0, 1.0);
    if (sweepAngle > 0.001) {
      canvas.drawArc(rect, startAngle, sweepAngle, false, arcPaint);
    } else if (progressColor == AppColors.error) {
      // Full red ring when expired matching Stitch 10 expired state
      canvas.drawCircle(center, radius, arcPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CountdownRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor;
  }
}

class _LocationTelemetryCard extends StatelessWidget {
  final String distanceText;
  final bool isWithinRadius;
  final String allowedRadiusText;
  final String accuracyText;
  final VoidCallback onRefreshTap;

  const _LocationTelemetryCard({
    required this.distanceText,
    required this.isWithinRadius,
    required this.allowedRadiusText,
    required this.accuracyText,
    required this.onRefreshTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lgRadius,
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Location',
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
                InkWell(
                  onTap: onRefreshTap,
                  borderRadius: AppRadii.smRadius,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        distanceText,
                        style: AppTypography.titleMd.tabular.copyWith(
                          color: isWithinRadius
                              ? AppColors.onSuccessContainer
                              : AppColors.onErrorContainer,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.refresh,
                        size: 16,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: AppColors.outlineVariant),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Allowed Radius',
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(allowedRadiusText, style: AppTypography.bodyMd.tabular),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: AppColors.outlineVariant),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'GPS Accuracy',
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(accuracyText, style: AppTypography.bodyMd.tabular),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PunchInFooterButton extends StatelessWidget {
  final PunchInUiState uiState;
  final String label;
  final VoidCallback? onPressed;

  const _PunchInFooterButton({
    required this.uiState,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, Color border) = switch (uiState) {
      PunchInUiState.accepted => (
        AppColors.successContainer,
        AppColors.onSuccessContainer,
        AppColors.success,
      ),
      PunchInUiState.rejected => (
        AppColors.errorContainer,
        AppColors.onErrorContainer,
        AppColors.error,
      ),
      PunchInUiState.expired => (
        AppColors.surfaceElevated,
        AppColors.onSurfaceVariant,
        AppColors.outline,
      ),
      PunchInUiState.alreadyRecorded => (
        AppColors.surfaceElevated,
        AppColors.onSurface,
        AppColors.outline,
      ),
      _ => (AppColors.primary, AppColors.onPrimary, AppColors.primary),
    };

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.pageX,
          AppSpacing.md,
          AppSpacing.pageX,
          AppSpacing.md,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: AppRadii.mdRadius,
            child: AnimatedContainer(
              duration: AppDurations.stateChange,
              curve: AppCurves.stateChange,
              width: double.infinity,
              height: 54,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: AppRadii.mdRadius,
                border: Border.all(color: border),
              ),
              alignment: Alignment.center,
              child: uiState == PunchInUiState.submitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          AppColors.onPrimary,
                        ),
                      ),
                    )
                  : Text(
                      label,
                      textAlign: TextAlign.center,
                      style: AppTypography.labelLg.copyWith(
                        color: fg,
                        letterSpacing: 0.6,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
