import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../../class_details/models/enrolled_student.dart';
import '../../quiz/models/quiz.dart';
import '../../quiz/models/ai_essay_evaluation.dart';
import '../../quiz/models/quiz_submission.dart';
import '../../quiz/viewmodels/submission_review_viewmodel.dart';
import '../../teacher_classes/models/class_summary.dart';
import '../models/attendance_record.dart';
import '../viewmodels/live_dashboard_viewmodel.dart';

/// Feature 07 — Live Attendance Dashboard matching `07_live_attendance_dashboard/code.html`.
class LiveAttendanceDashboardScreen extends StatefulWidget {
  final LiveDashboardArgs args;

  const LiveAttendanceDashboardScreen({super.key, required this.args});

  @override
  State<LiveAttendanceDashboardScreen> createState() =>
      _LiveAttendanceDashboardScreenState();
}

class _LiveAttendanceDashboardScreenState
    extends State<LiveAttendanceDashboardScreen> {
  LiveDashboardViewModel? _viewModel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final LiveDashboardViewModel vm = context.read<LiveDashboardViewModel>();
      _viewModel = vm;
      vm.initialize(widget.args);
    });
  }

  @override
  void dispose() {
    _viewModel?.clear(notify: false);
    super.dispose();
  }

  String _formatClock(DateTime time) {
    final DateTime local = time.toLocal();
    final String hh = local.hour.toString().padLeft(2, '0');
    final String mm = local.minute.toString().padLeft(2, '0');
    final String ss = local.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final LiveDashboardViewModel viewModel =
        context.watch<LiveDashboardViewModel>();
    final String teacherHeader = viewModel.teacher != null
        ? '${viewModel.teacher!.fullName} · ${viewModel.teacher!.academicId}'
        : '${widget.args.classSummary.teacherName} · ${widget.args.classSummary.teacherAcademicId}';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _LiveSessionHeader(
              courseCode: widget.args.classSummary.courseCode,
              teacherHeaderLabel: teacherHeader,
              statusLabel: viewModel.sessionStatusLabel,
              isSessionActive: viewModel.isSessionActive,
              isClosing: viewModel.isClosing,
              modeAndRadiusLabel: viewModel.modeAndRadiusLabel,
              formattedRemainingTime: viewModel.formattedRemainingTime,
              presentCount: viewModel.presentCount,
              rejectedCount: viewModel.rejectedCount,
              absentCount: viewModel.absentCount,
              onBackPressed: () => Navigator.of(context).pop(),
              onCloseSessionPressed: viewModel.isSessionActive
                  ? viewModel.closeSession
                  : null,
            ),
            Expanded(child: _buildBody(viewModel)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(LiveDashboardViewModel viewModel) {
    if (viewModel.isLoading && viewModel.session == null) {
      return const AppLoadingView(message: 'Loading live dashboard...');
    }

    if (viewModel.errorMessage != null && viewModel.session == null) {
      return AppErrorStateView(
        title: 'Live dashboard unavailable',
        message: viewModel.errorMessage!,
        onRetry: () => viewModel.initialize(widget.args),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageX,
        AppSpacing.md,
        AppSpacing.pageX,
        AppSpacing.lg,
      ),
      children: <Widget>[
        if (viewModel.errorMessage != null) ...<Widget>[
          AppErrorBanner(message: viewModel.errorMessage!),
          const SizedBox(height: AppSpacing.md),
        ],

        _DashboardTabBar(
          selectedTab: viewModel.selectedTab,
          onSelectTab: viewModel.selectTab,
        ),
        const SizedBox(height: AppSpacing.md),

        if (viewModel.selectedTab == LiveDashboardTab.attendance)
          _AttendanceListPanel(
            records: viewModel.checkedInRecords,
            absentStudents: viewModel.absentStudents,
            allowedRadiusMeters:
                viewModel.session?.allowedRadius.round() ?? 50,
            isQuizMode: viewModel.isQuizMode,
            canShowQuizScore: viewModel.canViewQuizResults,
            quizQuestionCount: viewModel.quiz?.questionCount,
            formatTime: _formatClock,
          )
        else
          _QuizResultsPanel(
            viewModel: viewModel,
            classSummary: widget.args.classSummary,
          ),
      ],
    );
  }
}

class _LiveSessionHeader extends StatelessWidget {
  final String courseCode;
  final String teacherHeaderLabel;
  final String statusLabel;
  final bool isSessionActive;
  final bool isClosing;
  final String modeAndRadiusLabel;
  final String formattedRemainingTime;
  final int presentCount;
  final int rejectedCount;
  final int absentCount;
  final VoidCallback onBackPressed;
  final VoidCallback? onCloseSessionPressed;

  const _LiveSessionHeader({
    required this.courseCode,
    required this.teacherHeaderLabel,
    required this.statusLabel,
    required this.isSessionActive,
    required this.isClosing,
    required this.modeAndRadiusLabel,
    required this.formattedRemainingTime,
    required this.presentCount,
    required this.rejectedCount,
    required this.absentCount,
    required this.onBackPressed,
    required this.onCloseSessionPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageX,
        AppSpacing.md,
        AppSpacing.pageX,
        AppSpacing.md,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surfaceElevated,
        border: Border(bottom: BorderSide(color: AppColors.outline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Row 1: Back link + Teacher identity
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
                        courseCode,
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
                  teacherHeaderLabel,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySm.tabular,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Row 2: Live status + Mode/Radius + 32px Countdown Timer
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: isSessionActive
                                ? AppColors.success
                                : AppColors.onSurfaceVariant,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            statusLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelSm.copyWith(
                              color: isSessionActive
                                  ? AppColors.onSuccessContainer
                                  : AppColors.onSurfaceVariant,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (modeAndRadiusLabel.isNotEmpty) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        modeAndRadiusLabel,
                        style: AppTypography.bodySm.tabular,
                      ),
                    ],
                    if (isSessionActive &&
                        onCloseSessionPressed != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      ElevatedButton(
                        onPressed: isClosing ? null : onCloseSessionPressed,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.destructiveButton,
                          foregroundColor: AppColors.onSecondary,
                          disabledBackgroundColor:
                              AppColors.destructiveButtonDisabled,
                          elevation: 0,
                          shadowColor: Colors.transparent,
                          surfaceTintColor: Colors.transparent,
                          side: BorderSide.none,
                          minimumSize: const Size(0, 32),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.mdRadius,
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: isClosing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    AppColors.onSecondary,
                                  ),
                                ),
                              )
                            : Text(
                                'End Session',
                                style: AppTypography.labelMd.copyWith(
                                  color: AppColors.onSecondary,
                                ),
                              ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                formattedRemainingTime,
                style: AppTypography.headlineLg.tabular.copyWith(
                  fontSize: 32,
                  height: 1.12,
                  letterSpacing: -0.5,
                  color: isSessionActive
                      ? AppColors.primary
                      : AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Row 3: PRESENT / REJECTED / ABSENT summary grid
          Row(
            children: <Widget>[
              Expanded(
                child: _SummaryCountPill(
                  label: 'PRESENT',
                  count: presentCount,
                  countColor: AppColors.onSuccessContainer,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _SummaryCountPill(
                  label: 'REJECTED',
                  count: rejectedCount,
                  countColor: AppColors.onErrorContainer,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _SummaryCountPill(
                  label: 'ABSENT',
                  count: absentCount,
                  countColor: AppColors.onSurface,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryCountPill extends StatelessWidget {
  final String label;
  final int count;
  final Color countColor;

  const _SummaryCountPill({
    required this.label,
    required this.count,
    required this.countColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.smRadius,
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                label,
                maxLines: 1,
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '$count',
            style: AppTypography.labelLg.tabular.copyWith(color: countColor),
          ),
        ],
      ),
    );
  }
}

class _DashboardTabBar extends StatelessWidget {
  final LiveDashboardTab selectedTab;
  final ValueChanged<LiveDashboardTab> onSelectTab;

  const _DashboardTabBar({
    required this.selectedTab,
    required this.onSelectTab,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.mdRadius,
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _SegmentButton(
              label: 'Attendance',
              selected: selectedTab == LiveDashboardTab.attendance,
              onTap: () => onSelectTab(LiveDashboardTab.attendance),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _SegmentButton(
              label: 'Quiz Results',
              selected: selectedTab == LiveDashboardTab.quizResults,
              onTap: () => onSelectTab(LiveDashboardTab.quizResults),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.smRadius,
        child: AnimatedContainer(
          duration: AppDurations.stateChange,
          curve: AppCurves.stateChange,
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.secondaryButton : AppColors.surface,
            borderRadius: AppRadii.mdRadius,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelLg.copyWith(
              color: selected
                  ? AppColors.onSurface
                  : AppColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _AttendanceListPanel extends StatelessWidget {
  final List<AttendanceRecord> records;
  final List<EnrolledStudent> absentStudents;
  final int allowedRadiusMeters;
  final bool isQuizMode;
  final bool canShowQuizScore;
  final int? quizQuestionCount;
  final String Function(DateTime) formatTime;

  const _AttendanceListPanel({
    required this.records,
    required this.absentStudents,
    required this.allowedRadiusMeters,
    required this.isQuizMode,
    required this.canShowQuizScore,
    required this.quizQuestionCount,
    required this.formatTime,
  });

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty && absentStudents.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadii.lgRadius,
          border: Border.all(color: AppColors.outlineVariant),
        ),
        child: Column(
          children: <Widget>[
            const Icon(
              Icons.how_to_reg_outlined,
              size: 28,
              color: AppColors.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text('Waiting for student check-ins', style: AppTypography.titleMd),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Student punch-ins and location verifications stream here in real time.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySm,
            ),
          ],
        ),
      );
    }

    final List<Widget> rows = <Widget>[];
    for (final AttendanceRecord record in records) {
      final bool isPresent = record.status == AttendanceRecordStatus.present;
      String? detailLabel;
      if (!isPresent) {
        detailLabel = 'Outside ${allowedRadiusMeters}m';
      } else if (isQuizMode && record.quizScore != null) {
        final int total = record.quizTotal ?? quizQuestionCount ?? 5;
        detailLabel = canShowQuizScore
            ? 'Quiz: ${record.quizScore}/$total'
            : 'Quiz submitted';
      }

      rows.add(
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(record.studentName, style: AppTypography.titleMd),
                    const SizedBox(height: 2),
                    Text(
                      '${record.studentAcademicId} · ${record.distance.round()}m · ${formatTime(record.timestamp)}',
                      style: AppTypography.bodySm.tabular,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  AppStatusBadge(
                    label: isPresent ? 'PRESENT' : 'REJECTED',
                    tone: isPresent
                        ? AppStatusTone.success
                        : AppStatusTone.error,
                  ),
                  if (detailLabel != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      detailLabel,
                      style: AppTypography.labelMd.tabular.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    }

    for (final EnrolledStudent student in absentStudents) {
      rows.add(
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(student.fullName, style: AppTypography.titleMd),
                    const SizedBox(height: 2),
                    Text(
                      '${student.studentId} · —',
                      style: AppTypography.bodySm.tabular,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const AppStatusBadge(
                label: 'ABSENT',
                tone: AppStatusTone.neutral,
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lgRadius,
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < rows.length; i++) ...<Widget>[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: AppColors.outlineVariant,
              ),
            rows[i],
          ],
        ],
      ),
    );
  }
}

class _QuizResultsPanel extends StatelessWidget {
  final LiveDashboardViewModel viewModel;
  final ClassSummary classSummary;

  const _QuizResultsPanel({
    required this.viewModel,
    required this.classSummary,
  });

  @override
  Widget build(BuildContext context) {
    if (!viewModel.isQuizMode) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadii.lgRadius,
          border: Border.all(color: AppColors.outlineVariant),
        ),
        child: Column(
          children: <Widget>[
            const Icon(
              Icons.location_on_outlined,
              size: 28,
              color: AppColors.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text('Location Punch-In Session', style: AppTypography.titleMd),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Mode 1 sessions verify GPS presence without a quiz.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySm,
            ),
          ],
        ),
      );
    }

    // Enforce FR8: show quiz results after the session closes or expires.
    if (!viewModel.canViewQuizResults) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadii.lgRadius,
          border: Border.all(color: AppColors.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const AppStatusBadge(
              label: 'RESULTS LOCKED UNTIL CLOSE',
              tone: AppStatusTone.info,
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Quiz Results Unlock After Session Closes',
              style: AppTypography.titleMd,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${viewModel.submissions.length} quiz submission${viewModel.submissions.length == 1 ? '' : 's'} recorded · Time remaining: ${viewModel.formattedRemainingTime}.',
              style: AppTypography.bodySm.tabular,
            ),
            const SizedBox(height: AppSpacing.md),
            AppPrimaryButton(
              label: 'End Session & View Results',
              isLoading: viewModel.isClosing,
              onPressed: viewModel.closeSession,
            ),
          ],
        ),
      );
    }

    final List<QuizSubmission> submissions = viewModel.sortedSubmissions;
    final List<ScoreDistributionBucket> buckets = viewModel.scoreDistribution;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Class Average Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.lgRadius,
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Class Average',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${formatQuizMarks(viewModel.averageQuizMarks)} / ${formatQuizMarks(viewModel.quizMaxMarks)} · ${viewModel.averageQuizPercent.round()}%',
                      style: AppTypography.headlineLg.tabular,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '${submissions.length} submission${submissions.length == 1 ? '' : 's'}',
                style: AppTypography.bodySm.tabular,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        if (viewModel.pendingManualReviewCount > 0) ...<Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.secondary,
              borderRadius: AppRadii.mdRadius,
            ),
            child: Text(
              '${viewModel.pendingManualReviewCount} submission(s) include essay questions pending instructor review. Tap View Answers below to grade.',
              style: AppTypography.bodySm.copyWith(color: AppColors.onSecondary),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        // Score Distribution Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.lgRadius,
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text('Score Distribution', style: AppTypography.titleMd),
              const SizedBox(height: AppSpacing.sm),
              ...buckets.map(
                (ScoreDistributionBucket bucket) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 56,
                        child: Text(
                          bucket.label,
                          style: AppTypography.labelMd.tabular.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Container(
                          height: 8,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(AppRadii.full),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: bucket.ratio.clamp(0.0, 1.0),
                            child: Container(
                              decoration: const BoxDecoration(
                                color: AppColors.secondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      SizedBox(
                        width: 24,
                        child: Text(
                          '${bucket.count}',
                          textAlign: TextAlign.end,
                          style: AppTypography.bodySm.tabular.copyWith(
                            color: AppColors.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Individual Scores List
        if (submissions.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadii.lgRadius,
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: const Text(
              'No quiz submissions were recorded for this session.',
              style: AppTypography.bodySm,
            ),
          )
        else
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadii.lgRadius,
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Column(
              children: List<Widget>.generate(submissions.length, (int i) {
                final QuizSubmission sub = submissions[i];
                final Color scoreColor = sub.hasPendingManualReview
                    ? AppColors.primary
                    : (sub.passed
                          ? AppColors.onSuccessContainer
                          : AppColors.onSurface);
                final String scoreLabel = sub.hasPendingManualReview
                    ? '${formatQuizMarks(sub.earnedMarks)} / ${formatQuizMarks(sub.totalMarks)} (Pending)'
                    : '${formatQuizMarks(sub.earnedMarks)} / ${formatQuizMarks(sub.totalMarks)}';

                return Column(
                  children: <Widget>[
                    if (i > 0)
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: AppColors.outlineVariant,
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  '${sub.studentName} · ${sub.studentAcademicId}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodyMd,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Text(
                                scoreLabel,
                                style: AppTypography.labelLg.tabular.copyWith(
                                  color: scoreColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      sub.hasPendingManualReview
                                          ? switch (viewModel
                                                .primaryAiStatusForSubmission(
                                                  sub.submissionId,
                                                )) {
                                              AiGradingJobStatus
                                                  .awaitingTeacherApproval =>
                                                'AI suggestion ready · Review',
                                              AiGradingJobStatus.processing =>
                                                'AI grading in progress...',
                                              AiGradingJobStatus.pending =>
                                                'Essay answer pending review · AI queued',
                                              AiGradingJobStatus.requiresReview =>
                                                viewModel
                                                        .aiJobsForSubmission(
                                                          sub.submissionId,
                                                        )
                                                        .any(
                                                          (AiGradingJob j) =>
                                                              j.errorCode ==
                                                              'NO_APPROVED_RUBRIC',
                                                        )
                                                    ? 'Manual grading · No rubric attached'
                                                    : 'AI unavailable · Manual review',
                                              AiGradingJobStatus.failed =>
                                                'AI unavailable · Manual review',
                                              _ => 'Essay answer pending review',
                                            }
                                          : '${sub.score}/${sub.totalQuestions} questions correct',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.bodySm.copyWith(
                                        color: sub.hasPendingManualReview
                                            ? AppColors.primary
                                            : AppColors.onSurfaceVariant,
                                      ),
                                    ),
                                    if (sub.hasPendingManualReview &&
                                        viewModel.primaryAiStatusForSubmission(
                                              sub.submissionId,
                                            ) !=
                                            null) ...<Widget>[
                                      const SizedBox(height: 6),
                                      AppStatusBadge(
                                        label: viewModel
                                            .primaryAiStatusForSubmission(
                                              sub.submissionId,
                                            )!
                                            .teacherBadgeLabel,
                                        tone: switch (viewModel
                                            .primaryAiStatusForSubmission(
                                              sub.submissionId,
                                            )!) {
                                          AiGradingJobStatus
                                              .awaitingTeacherApproval =>
                                            AppStatusTone.info,
                                          AiGradingJobStatus.processing ||
                                          AiGradingJobStatus.pending ||
                                          AiGradingJobStatus.requiresReview =>
                                            AppStatusTone.primary,
                                          AiGradingJobStatus.failed ||
                                          AiGradingJobStatus.rejected =>
                                            AppStatusTone.error,
                                          AiGradingJobStatus.approved =>
                                            AppStatusTone.success,
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              ElevatedButton.icon(
                                onPressed: () {
                                  Navigator.of(context).pushNamed(
                                    AppRoutes.submissionReview,
                                    arguments: SubmissionReviewArgs(
                                      classSummary:
                                          viewModel.classSummary ?? classSummary,
                                      submission: sub,
                                      quiz: viewModel.quiz,
                                      teacher: viewModel.teacher,
                                    ),
                                  );
                                },
                                icon: const Icon(
                                  Icons.rate_review_outlined,
                                  size: 16,
                                ),
                                label: const Text('View Answers'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: sub.hasPendingManualReview
                                      ? AppColors.primary
                                      : AppColors.secondaryButton,
                                  foregroundColor: sub.hasPendingManualReview
                                      ? AppColors.onPrimary
                                      : AppColors.onSurface,
                                  elevation: 0,
                                  shadowColor: Colors.transparent,
                                  surfaceTintColor: Colors.transparent,
                                  side: BorderSide.none,
                                  minimumSize: const Size(0, 40),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: AppSpacing.xs,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppRadii.mdRadius,
                                  ),
                                  textStyle: AppTypography.labelMd,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
      ],
    );
  }
}
