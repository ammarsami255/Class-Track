import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_grouped_card.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../../attendance/viewmodels/live_dashboard_viewmodel.dart';
import '../../attendance/viewmodels/start_session_viewmodel.dart';
import '../../authentication/viewmodels/authentication_viewmodel.dart';
import '../../class_history/models/class_history_models.dart';
import '../models/class_detail.dart';
import '../models/enrolled_student.dart';
import '../viewmodels/class_details_viewmodel.dart';
import 'projector_qr_dialog.dart';

/// Feature 04 — Class Details screen showing enrollment QR/code, actions, and student roster.
class ClassDetailsScreen extends StatefulWidget {
  final String classId;

  const ClassDetailsScreen({
    super.key,
    required this.classId,
  });

  @override
  State<ClassDetailsScreen> createState() => _ClassDetailsScreenState();
}

class _ClassDetailsScreenState extends State<ClassDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ClassDetailsViewModel>().loadClassDetail(widget.classId);
    });
  }

  Future<void> _copyJoinCode(
    ClassDetailsViewModel viewModel,
    String joinCode,
  ) async {
    viewModel.markCodeCopied();
    try {
      await Clipboard.setData(ClipboardData(text: joinCode));
    } catch (_) {
      // Clipboard channel may be unavailable in headless test environments.
    }
  }

  Future<void> _shareClassInvite(ClassDetail detail) async {
    try {
      await Clipboard.setData(ClipboardData(text: detail.shareMessage));
    } catch (_) {
      // Clipboard channel may be unavailable in headless test environments.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Class invite copied to clipboard (${detail.summary.joinCode}).',
          ),
        ),
      );
  }

  void _openStartSession(ClassDetail detail) {
    Navigator.of(context).pushNamed(
      AppRoutes.startSession,
      arguments: StartSessionArgs(
        classSummary: detail.summary,
        teacher: context.read<AuthenticationViewModel>().currentUser,
      ),
    );
  }

  void _openLiveDashboard(ClassDetail detail) {
    Navigator.of(context).pushNamed(
      AppRoutes.liveDashboard,
      arguments: LiveDashboardArgs(
        classSummary: detail.summary,
        sessionId: detail.summary.activeSessionId,
        teacher: context.read<AuthenticationViewModel>().currentUser,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ClassDetailsViewModel viewModel =
        context.watch<ClassDetailsViewModel>();
    final ClassDetail? detail = viewModel.detail;

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: detail == null
          ? null
          : _StickyLaunchSessionFooter(
              onLaunchPressed: () => _openStartSession(detail),
            ),
      body: SafeArea(
        bottom: detail == null,
        child: Column(
          children: <Widget>[
            _ClassDetailsHeader(
              detail: detail,
              onBackPressed: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: _buildBody(viewModel),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(ClassDetailsViewModel viewModel) {
    if (viewModel.isLoading) {
      return const AppLoadingView(message: 'Loading class details...');
    }

    if (viewModel.errorMessage != null || viewModel.detail == null) {
      return AppErrorStateView(
        title: 'Class details unavailable',
        message: viewModel.errorMessage ?? 'Unable to load this class.',
        onRetry: () => viewModel.loadClassDetail(widget.classId),
      );
    }

    final ClassDetail detail = viewModel.detail!;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageX,
        vertical: AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (detail.summary.isSessionCurrentlyActive &&
              detail.summary.activeSessionId != null) ...<Widget>[
            AppSecondaryButton(
              label: 'Open Live Attendance Dashboard',
              icon: Icons.sensors,
              onPressed: () => _openLiveDashboard(detail),
            ),
            const SizedBox(height: AppSpacing.md),
          ],

          // QR Code & Join Code Block
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadii.lgRadius,
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Column(
              children: <Widget>[
                // High-contrast QR frame
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.onBackground,
                    borderRadius: AppRadii.mdRadius,
                  ),
                  child: QrImageView(
                    data: detail.qrPayload,
                    version: QrVersions.auto,
                    size: 144,
                    padding: EdgeInsets.zero,
                    backgroundColor: AppColors.onBackground,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: AppColors.background,
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: AppColors.background,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Join Code Row
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: AppRadii.mdRadius,
                    border: Border.all(color: AppColors.outline),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text('Join Code', style: AppTypography.labelMd),
                            Text(
                              detail.summary.joinCode,
                              style: AppTypography.headlineMd.tabular,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      _CopyCodeButton(
                        copied: viewModel.codeCopied,
                        onPressed: () => _copyJoinCode(
                          viewModel,
                          detail.summary.joinCode,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Secondary Actions: Share & Projector
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AppSecondaryButton(
                        label: 'Share',
                        icon: Icons.share_outlined,
                        onPressed: () => _shareClassInvite(detail),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppSecondaryButton(
                        label: 'Projector',
                        icon: Icons.cast_outlined,
                        onPressed: () =>
                            ProjectorQrDialog.show(context, detail),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.md),

          // Session & Quiz History Link (04_class_details.html)
          Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.lgRadius,
              side: const BorderSide(color: AppColors.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () async {
                final navigator = Navigator.of(context);
                await navigator.pushNamed(
                  AppRoutes.teacherClassHistory,
                  arguments: TeacherClassHistoryArgs(
                    classSummary: detail.summary,
                    enrolledRoster: detail.enrolledStudents,
                    teacher: context.read<AuthenticationViewModel>().currentUser,
                  ),
                );
                if (!mounted) return;
                unawaited(viewModel.loadClassDetail(widget.classId));
              },
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.history,
                      size: 20,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Session & Quiz History',
                            style: AppTypography.titleMd,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            viewModel.historySummarySubtitle,
                            style: AppTypography.bodySm.tabular,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    const Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // Enrolled Students List
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Enrolled Students',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleMd,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(detail.totalLabel, style: AppTypography.bodySm.tabular),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          if (detail.enrolledStudents.isNotEmpty)
            AppGroupedCard(
              children: detail.enrolledStudents
                  .map((EnrolledStudent s) => _EnrolledStudentRow(student: s))
                  .toList(growable: false),
            )
          else
            AppGroupedCard(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.group_outlined,
                        size: 20,
                        color: AppColors.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          detail.summary.enrolledCount == 0
                              ? 'No students enrolled yet. Share the join code or QR code above.'
                              : '${detail.summary.enrolledCount} enrolled students · Roster details sync from Firestore.',
                          style: AppTypography.bodySm,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ClassDetailsHeader extends StatelessWidget {
  final ClassDetail? detail;
  final VoidCallback onBackPressed;

  const _ClassDetailsHeader({
    required this.detail,
    required this.onBackPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageX,
        AppSpacing.md,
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
              if (detail != null)
                Expanded(
                  child: Text(
                    detail!.teacherHeaderLabel,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySm.tabular,
                  ),
                ),
            ],
          ),
          if (detail != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              detail!.summary.displayTitle,
              style: AppTypography.headlineLg,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              detail!.sectionAndCountLabel,
              style: AppTypography.bodyMd.tabular.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CopyCodeButton extends StatelessWidget {
  final bool copied;
  final VoidCallback onPressed;

  const _CopyCodeButton({
    required this.copied,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor:
            copied ? AppColors.successButton : AppColors.secondary,
        foregroundColor: AppColors.onSecondary,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        side: BorderSide.none,
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        shape: RoundedRectangleBorder(borderRadius: AppRadii.mdRadius),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            copied ? Icons.check : Icons.content_copy,
            size: 16,
            color: AppColors.onSecondary,
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            copied ? 'Copied' : 'Copy',
            style: AppTypography.labelMd.copyWith(
              color: AppColors.onSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _EnrolledStudentRow extends StatelessWidget {
  final EnrolledStudent student;

  const _EnrolledStudentRow({required this.student});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 10,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(student.fullName, style: AppTypography.bodyMd),
                Text(student.studentId, style: AppTypography.bodySm.tabular),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            student.attendanceLabel,
            style: AppTypography.bodySm.tabular,
          ),
        ],
      ),
    );
  }
}

class _StickyLaunchSessionFooter extends StatelessWidget {
  final VoidCallback onLaunchPressed;

  const _StickyLaunchSessionFooter({required this.onLaunchPressed});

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
            label: 'Launch Session',
            icon: Icons.play_arrow,
            onPressed: onLaunchPressed,
          ),
        ),
      ),
    );
  }
}
