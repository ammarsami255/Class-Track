import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/router/app_router.dart';
import '../../../core/services/location_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_grouped_card.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../../authentication/viewmodels/authentication_viewmodel.dart';
import '../../quiz/models/quiz_draft.dart';
import '../models/attendance_session.dart';
import '../viewmodels/start_session_viewmodel.dart';

/// Feature 05 — Start Attendance Session matching `05_start_attendance_session/code.html`.
class StartSessionScreen extends StatefulWidget {
  final StartSessionArgs args;
  final void Function(AttendanceSession session)? onSessionStarted;

  const StartSessionScreen({
    super.key,
    required this.args,
    this.onSessionStarted,
  });

  @override
  State<StartSessionScreen> createState() => _StartSessionScreenState();
}

class _StartSessionScreenState extends State<StartSessionScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<StartSessionViewModel>().initialize(widget.args.classSummary);
    });
  }

  Future<void> _openQuizEditor(StartSessionViewModel viewModel) async {
    final Object? result = await Navigator.of(context).pushNamed(
      AppRoutes.quizEditor,
      arguments: QuizEditorArgs(
        classSummary: widget.args.classSummary,
        initialDraft: viewModel.savedQuizResult?.draft,
      ),
    );
    if (!mounted) return;
    if (result is QuizEditorResult) {
      viewModel.applySavedQuiz(result);
    }
  }

  Future<void> _handleStartSession(StartSessionViewModel viewModel) async {
    final authTeacher =
        widget.args.teacher ??
        context.read<AuthenticationViewModel>().currentUser;
    final AttendanceSession? session = await viewModel.startSession(
      authTeacher,
    );
    if (!mounted || session == null) return;

    if (widget.onSessionStarted != null) {
      widget.onSessionStarted!(session);
      return;
    }

    await _showSessionStartedDialog(session);
  }

  Future<void> _showSessionStartedDialog(AttendanceSession session) async {
    final String modeLabel = session.mode == AttendanceSessionMode.locationPunchIn
        ? 'Mode 1 · Location Punch-In'
        : 'Mode 2 · Location Quiz';
    final int durationSeconds = session.expiryTime
        .difference(session.startTime)
        .inSeconds;
    final String mins = (durationSeconds ~/ 60).toString().padLeft(2, '0');
    final String secs = (durationSeconds % 60).toString().padLeft(2, '0');

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: AppColors.background.withValues(alpha: 0.85),
      builder: (BuildContext dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.lg,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    AppStatusBadge(
                      label: 'SESSION ACTIVE · $mins:$secs',
                      tone: AppStatusTone.success,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  '${widget.args.classSummary.courseCode} Session Started',
                  style: AppTypography.headlineMd,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '$modeLabel · ${session.allowedRadius.round()}m allowed radius · $durationSeconds seconds window.',
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppPrimaryButton(
                  label: 'Back to Class Details',
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    if (mounted) {
                      Navigator.of(context).pop();
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final StartSessionViewModel viewModel =
        context.watch<StartSessionViewModel>();
    final String teacherHeaderLabel =
        '${widget.args.classSummary.teacherName} · ${widget.args.classSummary.teacherAcademicId}';
    final String? combinedError =
        viewModel.errorMessage ?? viewModel.locationErrorMessage;

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: _StickyStartSessionFooter(
        isLoading: viewModel.isStarting,
        onStartPressed: () => _handleStartSession(viewModel),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            _StartSessionHeader(
              courseCode: widget.args.classSummary.courseCode,
              teacherHeaderLabel: teacherHeaderLabel,
              onBackPressed: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pageX,
                  vertical: AppSpacing.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // Attendance Mode Section
                    const Text(
                      'Attendance Mode',
                      style: AppTypography.titleMd,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _AttendanceModeRadioCard(
                      title: 'Mode 1 · Location Punch-In',
                      subtitle:
                          'Students verify presence within the selected GPS radius.',
                      selected:
                          viewModel.selectedMode ==
                          AttendanceSessionMode.locationPunchIn,
                      onTap: () => viewModel.selectMode(
                        AttendanceSessionMode.locationPunchIn,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _AttendanceModeRadioCard(
                      title: 'Mode 2 · Location Quiz',
                      subtitle:
                          'Students complete a location-restricted quiz while inside the GPS radius.',
                      selected:
                          viewModel.selectedMode ==
                          AttendanceSessionMode.locationRestrictedQuiz,
                      onTap: () => viewModel.selectMode(
                        AttendanceSessionMode.locationRestrictedQuiz,
                      ),
                    ),

                    // Quiz Link Row (visible when Mode 2 is active)
                    AnimatedSwitcher(
                      duration: AppDurations.surfaceEnter,
                      switchInCurve: AppCurves.surfaceEnter,
                      switchOutCurve: AppCurves.surfaceExit,
                      child:
                          viewModel.selectedMode ==
                              AttendanceSessionMode.locationRestrictedQuiz
                          ? Padding(
                              key: const ValueKey<String>('mode2_quiz_link'),
                              padding: const EdgeInsets.only(top: AppSpacing.sm),
                              child: _QuizLinkRow(
                                title: viewModel.quizCardTitle,
                                subtitle: viewModel.quizReadinessLabel,
                                isReady: viewModel.hasCompleteQuiz,
                                onEditTap: () => _openQuizEditor(viewModel),
                              ),
                            )
                          : const SizedBox.shrink(
                              key: ValueKey<String>('mode1_no_quiz_link'),
                            ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Allowed GPS Radius Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        const Flexible(
                          child: Text(
                            'Allowed GPS Radius',
                            style: AppTypography.titleMd,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          'From your location',
                          style: AppTypography.bodySm,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: List<Widget>.generate(
                        StartSessionViewModel.radiusOptionsMeters.length,
                        (int index) {
                          final int meters =
                              StartSessionViewModel.radiusOptionsMeters[index];
                          final bool isSelected =
                              viewModel.selectedRadiusMeters == meters;
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right:
                                    index <
                                        StartSessionViewModel
                                                .radiusOptionsMeters
                                                .length -
                                            1
                                    ? AppSpacing.sm
                                    : 0,
                              ),
                              child: _RadiusOptionButton(
                                label: '${meters}m',
                                selected: isSelected,
                                onTap: () => viewModel.selectRadius(meters),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Session Parameters Summary
                    AppGroupedCard(
                      children: <Widget>[
                        _ParameterSummaryRow(
                          label: 'Teacher GPS Accuracy',
                          value: viewModel.gpsAccuracyStatusText,
                          valueColor: viewModel.locationReading != null
                              ? AppColors.onSuccessContainer
                              : (viewModel.locationErrorType != null
                                    ? AppColors.onErrorContainer
                                    : AppColors.onSurfaceVariant),
                          trailingAction: viewModel.locationErrorType != null
                              ? _InlineRecoveryAction(
                                  label: _recoveryActionLabel(
                                    viewModel.locationErrorType!,
                                  ),
                                  onTap: viewModel.openRecoverySettings,
                                )
                              : (viewModel.locationReading != null &&
                                        !viewModel.isLocating
                                    ? _InlineRecoveryAction(
                                        label: 'Refresh',
                                        onTap: viewModel.captureTeacherLocation,
                                      )
                                    : null),
                        ),
                        _ParameterSummaryRow(
                          label: 'Session Duration',
                          value: viewModel.sessionDurationLabel,
                          valueColor: AppColors.onSurface,
                        ),
                      ],
                    ),

                    if (combinedError != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.md),
                      AppErrorBanner(message: combinedError),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _recoveryActionLabel(LocationErrorType type) {
    return switch (type) {
      LocationErrorType.serviceDisabled => 'Enable GPS',
      LocationErrorType.permissionDeniedForever => 'Open Settings',
      LocationErrorType.permissionDenied ||
      LocationErrorType.mockedLocation ||
      LocationErrorType.unavailable => 'Retry',
    };
  }
}

class _StartSessionHeader extends StatelessWidget {
  final String courseCode;
  final String teacherHeaderLabel;
  final VoidCallback onBackPressed;

  const _StartSessionHeader({
    required this.courseCode,
    required this.teacherHeaderLabel,
    required this.onBackPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageX,
        AppSpacing.sm,
        AppSpacing.pageX,
        AppSpacing.md,
      ),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(
          bottom: BorderSide(color: AppColors.outlineVariant),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Flexible(
                child: InkWell(
                  onTap: onBackPressed,
                  borderRadius: AppRadii.smRadius,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm,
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
                        Flexible(
                          child: Text(
                            courseCode,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelLg.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  teacherHeaderLabel,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySm.tabular,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          const Text(
            'Start Attendance Session',
            style: AppTypography.headlineLg,
          ),
        ],
      ),
    );
  }
}

class _AttendanceModeRadioCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _AttendanceModeRadioCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: title,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.lgRadius,
        child: AnimatedContainer(
          duration: AppDurations.stateChange,
          curve: AppCurves.stateChange,
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: selected ? AppColors.surfaceElevated : AppColors.surface,
            borderRadius: AppRadii.lgRadius,
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.outlineVariant,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: AppTypography.titleMd),
                    const SizedBox(height: AppSpacing.xs),
                    Text(subtitle, style: AppTypography.bodySm),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 22,
                color: selected
                    ? AppColors.primary
                    : AppColors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuizLinkRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isReady;
  final VoidCallback onEditTap;

  const _QuizLinkRow({
    required this.title,
    required this.subtitle,
    required this.isReady,
    required this.onEditTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.mdRadius,
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: AppTypography.bodyMd),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.bodySm.tabular.copyWith(
                    color: isReady
                        ? AppColors.onSuccessContainer
                        : AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          TextButton(
            onPressed: onEditTap,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.onSecondaryContainer,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Edit Quiz',
              style: AppTypography.labelLg.copyWith(
                color: AppColors.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RadiusOptionButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RadiusOptionButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.mdRadius,
        child: AnimatedContainer(
          duration: AppDurations.stateChange,
          curve: AppCurves.stateChange,
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.surfaceElevated : AppColors.surface,
            borderRadius: AppRadii.mdRadius,
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.outlineVariant,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.labelLg.tabular.copyWith(
              color: selected ? AppColors.primary : AppColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _ParameterSummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final Widget? trailingAction;

  const _ParameterSummaryRow({
    required this.label,
    required this.value,
    required this.valueColor,
    this.trailingAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                Text(
                  value,
                  textAlign: TextAlign.end,
                  style: AppTypography.bodyMd.tabular.copyWith(
                    color: valueColor,
                  ),
                ),
                ?trailingAction,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineRecoveryAction extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _InlineRecoveryAction({
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.onSecondaryContainer,
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: 2,
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: AppTypography.labelMd.copyWith(
          color: AppColors.onSecondaryContainer,
        ),
      ),
    );
  }
}

class _StickyStartSessionFooter extends StatelessWidget {
  final bool isLoading;
  final VoidCallback onStartPressed;

  const _StickyStartSessionFooter({
    required this.isLoading,
    required this.onStartPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceElevated,
        border: Border(
          top: BorderSide(color: AppColors.outline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: AppPrimaryButton(
            label: 'Start Session',
            isLoading: isLoading,
            onPressed: onStartPressed,
          ),
        ),
      ),
    );
  }
}
