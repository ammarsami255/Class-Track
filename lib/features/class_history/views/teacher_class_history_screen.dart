import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../../attendance/models/attendance_record.dart';
import '../../attendance/viewmodels/live_dashboard_viewmodel.dart';
import '../models/class_history_models.dart';
import '../viewmodels/teacher_class_history_viewmodel.dart';
import 'widgets/history_filter_tabs.dart';

/// Feature 14 — Teacher Class History (`14_teacher_class_history/code.html`).
class TeacherClassHistoryScreen extends StatefulWidget {
  final TeacherClassHistoryArgs args;

  const TeacherClassHistoryScreen({super.key, required this.args});

  @override
  State<TeacherClassHistoryScreen> createState() =>
      _TeacherClassHistoryScreenState();
}

class _TeacherClassHistoryScreenState extends State<TeacherClassHistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TeacherClassHistoryViewModel>().loadHistory(widget.args);
    });
  }

  Future<void> _openFullSessionBreakdown(TeacherSessionHistoryItem item) async {
    await Navigator.of(context).pushNamed(
      AppRoutes.liveDashboard,
      arguments: LiveDashboardArgs(
        classSummary: widget.args.classSummary,
        session: item.session,
        teacher: widget.args.teacher,
      ),
    );
    if (mounted) {
      await context.read<TeacherClassHistoryViewModel>().loadHistory(
        widget.args,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final TeacherClassHistoryViewModel viewModel =
        context.watch<TeacherClassHistoryViewModel>();
    final String courseCode = widget.args.classSummary.courseCode;
    final String teacherName =
        widget.args.teacher?.fullName ?? widget.args.classSummary.teacherName;
    final String teacherAcademicId =
        widget.args.teacher?.academicId ??
        widget.args.classSummary.teacherAcademicId;
    final String teacherIdentity = teacherAcademicId.trim().isNotEmpty
        ? '$teacherName · $teacherAcademicId'
        : teacherName;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            // Contextual Header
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
                          teacherIdentity,
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySm.tabular,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const Text('Session History', style: AppTypography.headlineLg),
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

  Widget _buildBody(TeacherClassHistoryViewModel viewModel) {
    if (viewModel.isLoading) {
      return const AppLoadingView(message: 'Loading session history...');
    }

    if (viewModel.errorMessage != null) {
      return AppErrorStateView(
        title: 'History unavailable',
        message: viewModel.errorMessage!,
        onRetry: () => viewModel.loadHistory(widget.args),
      );
    }

    final List<TeacherSessionHistoryItem> filtered = viewModel.filteredSessions;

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
          // Class Summary Metrics (3-column compact strip)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: _SummaryMetricTile(
                    label: 'Sessions',
                    value: '${viewModel.totalSessionsCount}',
                    valueColor: AppColors.onSurface,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _SummaryMetricTile(
                    label: 'Attendance',
                    value: viewModel.overallAttendanceLabel,
                    valueColor: viewModel.overallAttendancePercent != null
                        ? AppColors.onSuccessContainer
                        : AppColors.onSurface,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _SummaryMetricTile(
                    label: 'Quiz Avg',
                    value: viewModel.overallQuizAvgLabel,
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
              title: 'No past sessions yet',
              message:
                  'Attendance sessions you start for this class will appear here.',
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
              (TeacherSessionHistoryItem item) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _TeacherHistorySessionCard(
                  item: item,
                  expanded: viewModel.isSessionExpanded(
                    item.session.sessionId,
                  ),
                  onToggleExpanded: () =>
                      viewModel.toggleSessionExpanded(item.session.sessionId),
                  onOpenFullBreakdown: () => _openFullSessionBreakdown(item),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SummaryMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _SummaryMetricTile({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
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
              style: AppTypography.titleLg.tabular.copyWith(color: valueColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _TeacherHistorySessionCard extends StatelessWidget {
  final TeacherSessionHistoryItem item;
  final bool expanded;
  final VoidCallback onToggleExpanded;
  final VoidCallback onOpenFullBreakdown;

  const _TeacherHistorySessionCard({
    required this.item,
    required this.expanded,
    required this.onToggleExpanded,
    required this.onOpenFullBreakdown,
  });

  @override
  Widget build(BuildContext context) {
    final List<TeacherSessionStudentBreakdown> previewRows =
        item.studentBreakdowns.take(5).toList(growable: false);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lgRadius,
        border: Border.all(color: AppColors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          InkWell(
            onTap: onToggleExpanded,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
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
                            Text(
                              item.title,
                              style: AppTypography.titleMd,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              item.metadataLabel,
                              style: AppTypography.bodySm.tabular,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      AppStatusBadge(
                        label: item.isQuizMode ? 'MODE 2 · QUIZ' : 'MODE 1',
                        tone: item.isQuizMode
                            ? AppStatusTone.info
                            : AppStatusTone.neutral,
                      ),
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
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            item.countsSummaryLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySm.tabular.copyWith(
                              color: AppColors.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          item.rightSummaryLabel,
                          style: item.isQuizMode
                              ? AppTypography.labelMd.tabular.copyWith(
                                  color: AppColors.primary,
                                )
                              : AppTypography.bodySm.tabular,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (expanded)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: const BoxDecoration(
                color: AppColors.surfaceElevated,
                border: Border(
                  top: BorderSide(color: AppColors.outlineVariant),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (previewRows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      child: Text(
                        'No student attendance entries recorded for this session.',
                        style: AppTypography.bodySm,
                      ),
                    )
                  else
                    for (int i = 0; i < previewRows.length; i++) ...<Widget>[
                      if (i > 0)
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: AppColors.outlineVariant,
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs + 2,
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '${previewRows[i].studentName} · '
                                '${previewRows[i].studentAcademicId}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              previewRows[i].detailLabel,
                              style: AppTypography.labelMd.tabular.copyWith(
                                color:
                                    previewRows[i].status ==
                                        AttendanceRecordStatus.present
                                    ? AppColors.onSuccessContainer
                                    : AppColors.onErrorContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  const SizedBox(height: AppSpacing.xs),
                  InkWell(
                    onTap: onOpenFullBreakdown,
                    borderRadius: AppRadii.smRadius,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              'View full session breakdown',
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelMd.copyWith(
                                color: AppColors.onSecondaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          const Icon(
                            Icons.arrow_forward,
                            size: 16,
                            color: AppColors.onSecondaryContainer,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
