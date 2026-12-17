import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../../attendance/models/attendance_record.dart';
import '../../quiz/models/quiz.dart';
import '../../quiz/models/quiz_submission.dart';
import '../../quiz/viewmodels/location_quiz_viewmodel.dart';
import '../models/class_history_models.dart';
import '../viewmodels/student_class_history_viewmodel.dart';
import 'widgets/history_filter_tabs.dart';

/// Feature 15 — Student Class History (`15_student_class_history/code.html`).
class StudentClassHistoryScreen extends StatefulWidget {
  final StudentClassHistoryArgs args;

  const StudentClassHistoryScreen({super.key, required this.args});

  @override
  State<StudentClassHistoryScreen> createState() =>
      _StudentClassHistoryScreenState();
}

class _StudentClassHistoryScreenState extends State<StudentClassHistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<StudentClassHistoryViewModel>().loadHistory(widget.args);
    });
  }

  Future<void> _openQuizReview(
    StudentClassHistoryViewModel viewModel,
    StudentSessionHistoryItem item,
  ) async {
    final QuizResultArgs? resultArgs = await viewModel.prepareQuizReview(item);
    if (!mounted) return;
    if (resultArgs == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to load quiz answers right now.'),
        ),
      );
      return;
    }
    await Navigator.of(context).pushNamed(
      AppRoutes.quizResult,
      arguments: resultArgs,
    );
  }

  @override
  Widget build(BuildContext context) {
    final StudentClassHistoryViewModel viewModel =
        context.watch<StudentClassHistoryViewModel>();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            // Contextual Header (`15_student_class_history/code.html`)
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
                        onTap: () => Navigator.of(context).pop(),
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
                          '${widget.args.student.fullName} · '
                          '${widget.args.student.academicId}',
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySm.tabular,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const Text('Class History', style: AppTypography.headlineLg),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${widget.args.classSummary.displayTitle} · '
                    '${widget.args.classSummary.section}',
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),

            // Body
            Expanded(
              child: _buildBody(viewModel),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(StudentClassHistoryViewModel viewModel) {
    if (viewModel.isLoading) {
      return const AppLoadingView(message: 'Loading class history...');
    }

    if (viewModel.errorMessage != null) {
      return AppErrorStateView(
        title: 'History unavailable',
        message: viewModel.errorMessage!,
        onRetry: () => viewModel.loadHistory(widget.args),
      );
    }

    final List<StudentSessionHistoryItem> filtered = viewModel.filteredItems;

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surfaceElevated,
      onRefresh: () => viewModel.loadHistory(widget.args),
      child: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageX,
          vertical: AppSpacing.lg,
        ),
        children: <Widget>[
          // Personal 2-Column Summary Strip
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: _StudentSummaryTile(
                    label: 'Attendance',
                    value: viewModel.attendanceSummaryLabel,
                    valueColor: viewModel.attendancePercent != null
                        ? AppColors.onSuccessContainer
                        : AppColors.onSurface,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _StudentSummaryTile(
                    label: 'Quiz Average',
                    value: viewModel.quizAverageSummaryLabel,
                    valueColor: AppColors.onSurface,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.md),

          // Filter Tabs
          HistoryFilterTabs(
            selectedFilter: viewModel.filter,
            allCount: viewModel.totalSessionsCount,
            quizCount: viewModel.quizSessionsCount,
            punchCount: viewModel.punchInSessionsCount,
            onFilterChanged: viewModel.setFilter,
          ),

          const SizedBox(height: AppSpacing.md),

          if (viewModel.totalSessionsCount == 0)
            const AppEmptyStateView(
              icon: Icons.history,
              title: 'No session history yet',
              message:
                  'Attendance sessions started in this class will appear here.',
            )
          else if (filtered.isEmpty)
            AppEmptyStateView(
              icon: Icons.filter_list_off,
              title: viewModel.filter == ClassHistoryFilter.quiz
                  ? 'No quiz sessions'
                  : 'No punch-in sessions',
              message: 'Switch filter tabs to view other sessions.',
            )
          else
            ...filtered.map(
              (StudentSessionHistoryItem item) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _StudentHistorySessionCard(
                  item: item,
                  isLoadingReview:
                      viewModel.openingReviewSessionId ==
                      item.session.sessionId,
                  onReviewAnswers: item.hasSubmittedQuiz
                      ? () => _openQuizReview(viewModel, item)
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StudentSummaryTile extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _StudentSummaryTile({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.mdRadius,
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelMd.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTypography.headlineMd.tabular.copyWith(
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StudentHistorySessionCard extends StatelessWidget {
  final StudentSessionHistoryItem item;
  final bool isLoadingReview;
  final VoidCallback? onReviewAnswers;

  const _StudentHistorySessionCard({
    required this.item,
    required this.isLoadingReview,
    this.onReviewAnswers,
  });

  @override
  Widget build(BuildContext context) {
    final AppStatusTone badgeTone;
    if (item.isOngoingWithoutCheckIn) {
      badgeTone = AppStatusTone.primary;
    } else {
      badgeTone = switch (item.effectiveStatus) {
        AttendanceRecordStatus.present => AppStatusTone.success,
        AttendanceRecordStatus.rejected ||
        AttendanceRecordStatus.absent ||
        null => AppStatusTone.error,
      };
    }

    final QuizSubmission? sub = item.submission;

    return Container(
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(item.title, style: AppTypography.titleMd),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      item.subtitleLabel,
                      style: AppTypography.bodySm.tabular,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AppStatusBadge(label: item.badgeLabel, tone: badgeTone),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: AppColors.outlineVariant),
              ),
            ),
            child: sub != null && item.isQuizMode
                ? Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          sub.hasPendingManualReview
                              ? 'Quiz Score: ${formatQuizMarks(sub.earnedMarks)} / '
                                    '${formatQuizMarks(sub.totalMarks)} · Pending review'
                              : 'Quiz Score: ${formatQuizMarks(sub.earnedMarks)} / '
                                    '${formatQuizMarks(sub.totalMarks)} '
                                    '(${sub.percentage.round()}%)',
                          style: AppTypography.bodyMd.tabular,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      ElevatedButton(
                        onPressed: isLoadingReview ? null : onReviewAnswers,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.secondaryButton,
                          foregroundColor: AppColors.onSurface,
                          elevation: 0,
                          shadowColor: Colors.transparent,
                          surfaceTintColor: Colors.transparent,
                          side: BorderSide.none,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          minimumSize: const Size(0, 36),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.mdRadius,
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: isLoadingReview
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                'Review Answers',
                                style: AppTypography.labelMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                      ),
                    ],
                  )
                : Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          item.isQuizMode
                              ? 'Mode 2 · Location Quiz'
                              : 'Mode 1 · Location Punch-In',
                          style: AppTypography.bodySm,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        '${item.session.allowedRadius.round()}m radius',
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
