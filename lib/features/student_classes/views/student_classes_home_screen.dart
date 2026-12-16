import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_bottom_nav_bar.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../../authentication/models/auth_user.dart';
import '../models/student_enrolled_class.dart';
import '../viewmodels/student_classes_viewmodel.dart';
import 'join_class_sheet.dart';

/// Feature 08 — Student Classes Home listing enrolled classes, active sessions, and Join Class entry.
class StudentClassesHomeScreen extends StatefulWidget {
  final AuthUser student;
  final void Function(StudentEnrolledClass enrolledClass) onOpenSession;
  final VoidCallback onOpenQrScanner;
  final VoidCallback onProfileTabSelected;
  final bool showBottomNavigation;

  const StudentClassesHomeScreen({
    super.key,
    required this.student,
    required this.onOpenSession,
    required this.onOpenQrScanner,
    required this.onProfileTabSelected,
    this.showBottomNavigation = true,
  });

  @override
  State<StudentClassesHomeScreen> createState() =>
      _StudentClassesHomeScreenState();
}

class _StudentClassesHomeScreenState extends State<StudentClassesHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<StudentClassesViewModel>().loadClasses(widget.student.uid);
    });
  }

  Future<void> _openJoinClassSheet() async {
    final StudentEnrolledClass? joined = await JoinClassBottomSheet.show(
      context,
      student: widget.student,
      onScanQrSelected: widget.onOpenQrScanner,
    );

    if (!mounted || joined == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Joined ${joined.classSummary.courseCode} · ${joined.classSummary.courseName}',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final StudentClassesViewModel viewModel =
        context.watch<StudentClassesViewModel>();

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: widget.showBottomNavigation
          ? AppBottomNavBar(
              currentTab: AppNavTab.classes,
              onTabSelected: (AppNavTab tab) {
                if (tab == AppNavTab.profile) {
                  widget.onProfileTabSelected();
                }
              },
            )
          : null,
      body: SafeArea(
        bottom: !widget.showBottomNavigation,
        child: Column(
          children: <Widget>[
            _StudentClassesHeader(
              student: widget.student,
              isJoining: viewModel.isJoining,
              onJoinPressed: _openJoinClassSheet,
            ),
            Expanded(
              child: _buildBody(viewModel),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(StudentClassesViewModel viewModel) {
    if (viewModel.isLoading && viewModel.classes.isEmpty) {
      return const AppLoadingView(message: 'Loading your enrolled classes...');
    }

    if (viewModel.errorMessage != null && viewModel.classes.isEmpty) {
      return AppErrorStateView(
        title: 'Unable to load classes',
        message: viewModel.errorMessage!,
        onRetry: () =>
            viewModel.loadClasses(widget.student.uid, force: true),
      );
    }

    if (viewModel.classes.isEmpty) {
      return AppEmptyStateView(
        icon: Icons.school_outlined,
        title: 'No enrolled classes yet',
        message:
            'Join a class using your instructor\'s QR code or 6-character join code.',
        actionLabel: 'Join Class',
        onAction: _openJoinClassSheet,
      );
    }

    final bool hasBannerError = viewModel.errorMessage != null;
    final int totalItems =
        viewModel.classes.length + (hasBannerError ? 1 : 0);

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surfaceElevated,
      onRefresh: () =>
          viewModel.loadClasses(widget.student.uid, force: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageX,
          vertical: AppSpacing.lg,
        ),
        itemCount: totalItems,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (BuildContext context, int index) {
          if (hasBannerError && index == 0) {
            return AppErrorBanner(message: viewModel.errorMessage!);
          }
          final int classIndex = hasBannerError ? index - 1 : index;
          final StudentEnrolledClass item = viewModel.classes[classIndex];
          return _StudentClassCard(
            enrolledClass: item,
            onOpenSession: () => widget.onOpenSession(item),
          );
        },
      ),
    );
  }
}

class _StudentClassesHeader extends StatelessWidget {
  final AuthUser student;
  final bool isJoining;
  final VoidCallback onJoinPressed;

  const _StudentClassesHeader({
    required this.student,
    required this.isJoining,
    required this.onJoinPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
          Text(
            student.fullIdentityLine,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySm.tabular,
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Enrolled Classes',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.headlineLg,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              _JoinClassHeaderButton(
                isLoading: isJoining,
                onPressed: onJoinPressed,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Secondary Cobalt-Blue CTA matching `button-secondary` in `08_student_classes_home/code.html`.
class _JoinClassHeaderButton extends StatelessWidget {
  final bool isLoading;
  final VoidCallback onPressed;

  const _JoinClassHeaderButton({
    required this.isLoading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: isLoading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.secondary,
        foregroundColor: AppColors.onSecondary,
        disabledBackgroundColor: AppColors.secondary.withValues(alpha: 0.6),
        disabledForegroundColor: AppColors.onSecondary,
        elevation: 0,
        shadowColor: Colors.transparent,
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        shape: RoundedRectangleBorder(borderRadius: AppRadii.mdRadius),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.add, size: 18, color: AppColors.onSecondary),
          const SizedBox(width: AppSpacing.xs),
          Text(
            'Join Class',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelLg.copyWith(color: AppColors.onSecondary),
          ),
        ],
      ),
    );
  }
}

class _StudentClassCard extends StatelessWidget {
  final StudentEnrolledClass enrolledClass;
  final VoidCallback onOpenSession;

  const _StudentClassCard({
    required this.enrolledClass,
    required this.onOpenSession,
  });

  @override
  Widget build(BuildContext context) {
    final bool isActive = enrolledClass.isSessionActive;
    final String? remainingTime = enrolledClass.formattedRemainingTime;

    return AnimatedContainer(
      duration: AppDurations.stateChange,
      curve: AppCurves.stateChange,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lgRadius,
        border: Border.all(
          color: isActive ? AppColors.outline : AppColors.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            enrolledClass.classSummary.displayTitle,
            style: AppTypography.titleLg,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            enrolledClass.instructorAndSectionLabel,
            style: AppTypography.bodySm,
          ),
          SizedBox(height: isActive ? AppSpacing.md : AppSpacing.sm),

          // Status & Telemetry / Attendance Percentage Row
          Container(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: AppColors.outlineVariant),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Flexible(
                  child: isActive
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.success,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Flexible(
                              child: Text(
                                remainingTime != null
                                    ? 'SESSION ACTIVE · $remainingTime'
                                    : 'SESSION ACTIVE',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelSm.tabular.copyWith(
                                  color: AppColors.onSuccessContainer,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                          ],
                        )
                      : const Text(
                          'No active session',
                          style: AppTypography.bodySm,
                        ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  isActive
                      ? enrolledClass.sessionModeAndRadiusLabel
                      : enrolledClass.enrollment.attendanceLabel,
                  style: AppTypography.bodySm.tabular,
                ),
              ],
            ),
          ),

          AnimatedSwitcher(
            duration: AppDurations.stateChange,
            switchInCurve: AppCurves.stateChange,
            switchOutCurve: AppCurves.stateChange,
            child: isActive
                ? Padding(
                    key: const ValueKey<String>('open-session-cta'),
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: AppPrimaryButton(
                      label: 'Open Attendance Session',
                      minHeight: 44,
                      onPressed: onOpenSession,
                    ),
                  )
                : const SizedBox.shrink(key: ValueKey<String>('idle-spacer')),
          ),
        ],
      ),
    );
  }
}
