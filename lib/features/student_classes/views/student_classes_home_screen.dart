import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_bottom_nav_bar.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../../attendance/models/attendance_session.dart';
import '../../attendance/viewmodels/mode_1_punch_in_viewmodel.dart';
import '../../authentication/models/auth_user.dart';
import '../../class_history/models/class_history_models.dart';
import '../../qr_scanner/viewmodels/qr_scanner_viewmodel.dart';
import '../../quiz/viewmodels/location_quiz_viewmodel.dart';
import '../models/student_enrolled_class_item.dart';
import '../viewmodels/student_classes_viewmodel.dart';

/// Feature 08 — Student Classes Home (`08_student_classes_home/code.html`).
class StudentClassesHomeScreen extends StatefulWidget {
  final AuthUser student;
  final VoidCallback onProfileTabSelected;
  final bool showBottomNavigation;

  const StudentClassesHomeScreen({
    super.key,
    required this.student,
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
      context.read<StudentClassesViewModel>().loadEnrolledClasses(
        widget.student.uid,
      );
    });
  }

  Future<void> _openJoinSheet(StudentClassesViewModel viewModel) async {
    viewModel.clearJoinError();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
        side: BorderSide(color: AppColors.outline),
      ),
      builder: (BuildContext sheetContext) {
        return _JoinClassBottomSheet(
          student: widget.student,
          onOpenScanner: () async {
            Navigator.of(sheetContext).pop();
            final Object? enrolled = await Navigator.of(context).pushNamed(
              AppRoutes.qrScanner,
              arguments: QrScannerArgs(student: widget.student),
            );
            if (mounted && enrolled != null) {
              await viewModel.loadEnrolledClasses(
                widget.student.uid,
                force: true,
              );
            }
          },
        );
      },
    );
  }

  void _openAttendanceSession(StudentEnrolledClassItem item) {
    final AttendanceSession? active = item.activeSession;
    if (active != null &&
        active.mode == AttendanceSessionMode.locationRestrictedQuiz) {
      Navigator.of(context).pushNamed(
        AppRoutes.locationQuiz,
        arguments: LocationQuizArgs(
          classSummary: item.summary,
          quizId: active.quizId,
          session: active,
          student: widget.student,
        ),
      );
      return;
    }

    Navigator.of(context).pushNamed(
      AppRoutes.mode1PunchIn,
      arguments: Mode1PunchInArgs(
        classSummary: item.summary,
        session: active,
        sessionId: active?.sessionId ?? item.summary.activeSessionId,
        student: widget.student,
      ),
    );
  }

  void _openClassHistory(StudentEnrolledClassItem item) {
    Navigator.of(context).pushNamed(
      AppRoutes.studentClassHistory,
      arguments: StudentClassHistoryArgs(
        classSummary: item.summary,
        student: widget.student,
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
              onJoinPressed: () => _openJoinSheet(viewModel),
            ),
            Expanded(child: _buildBody(viewModel)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(StudentClassesViewModel viewModel) {
    final List<StudentEnrolledClassItem> classes = viewModel.enrolledClasses;

    if (viewModel.isLoading && classes.isEmpty) {
      return const AppLoadingView(message: 'Loading enrolled classes...');
    }

    if (viewModel.errorMessage != null && classes.isEmpty) {
      return AppErrorStateView(
        title: 'Unable to load classes',
        message: viewModel.errorMessage!,
        onRetry: () =>
            viewModel.loadEnrolledClasses(widget.student.uid, force: true),
      );
    }

    if (classes.isEmpty) {
      return AppEmptyStateView(
        icon: Icons.class_outlined,
        title: 'No enrolled classes yet',
        message:
            'Tap Join Class to scan your instructor QR code or enter a 6-character join code.',
        actionLabel: 'Join Class',
        onAction: () => _openJoinSheet(viewModel),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surfaceElevated,
      onRefresh: () =>
          viewModel.loadEnrolledClasses(widget.student.uid, force: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageX,
          vertical: AppSpacing.lg,
        ),
        itemCount: classes.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (BuildContext context, int index) {
          final StudentEnrolledClassItem item = classes[index];
          return _StudentClassCard(
            item: item,
            onOpenSession: () => _openAttendanceSession(item),
            onOpenHistory: () => _openClassHistory(item),
          );
        },
      ),
    );
  }
}

class _StudentClassesHeader extends StatelessWidget {
  final AuthUser student;
  final VoidCallback onJoinPressed;

  const _StudentClassesHeader({
    required this.student,
    required this.onJoinPressed,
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
              ElevatedButton.icon(
                onPressed: onJoinPressed,
                icon: const Icon(Icons.add, size: 18, color: AppColors.onSecondary),
                label: Text(
                  'Join Class',
                  style: AppTypography.labelLg.copyWith(
                    color: AppColors.onSecondary,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  foregroundColor: AppColors.onSecondary,
                  elevation: 0,
                  shadowColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  side: BorderSide.none,
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  shape: RoundedRectangleBorder(borderRadius: AppRadii.mdRadius),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StudentClassCard extends StatelessWidget {
  final StudentEnrolledClassItem item;
  final VoidCallback onOpenSession;
  final VoidCallback onOpenHistory;

  const _StudentClassCard({
    required this.item,
    required this.onOpenSession,
    required this.onOpenHistory,
  });

  @override
  Widget build(BuildContext context) {
    final bool isActive = item.isSessionActive;
    final String? remaining = item.formattedRemainingTime;

    final Widget content = Padding(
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
                      item.summary.displayTitle,
                      style: AppTypography.titleLg,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${item.summary.teacherName} · ${item.summary.section}',
                      style: AppTypography.bodySm,
                    ),
                  ],
                ),
              ),
              if (!isActive) ...<Widget>[
                const SizedBox(width: AppSpacing.sm),
                const Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: AppColors.onSurfaceVariant,
                ),
              ],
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
                  child: isActive
                      ? Row(
                          children: <Widget>[
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.success,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                remaining != null
                                    ? 'SESSION ACTIVE · $remaining'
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
                Flexible(
                  child: Text(
                    isActive
                        ? item.sessionModeAndRadiusLabel
                        : '${item.attendancePercent}% attendance · History',
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySm.tabular,
                  ),
                ),
              ],
            ),
          ),

          if (isActive) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: AppPrimaryButton(
                    label: 'Open Session',
                    minHeight: 44,
                    onPressed: onOpenSession,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                AppSecondaryButton(
                  label: 'History',
                  minHeight: 44,
                  expand: false,
                  onPressed: onOpenHistory,
                ),
              ],
            ),
          ],
        ],
      ),
    );

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.lgRadius,
        side: BorderSide(
          color: isActive ? AppColors.outline : AppColors.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: isActive
          ? content
          : InkWell(
              onTap: onOpenHistory,
              child: content,
            ),
    );
  }
}

class _JoinClassBottomSheet extends StatefulWidget {
  final AuthUser student;
  final VoidCallback onOpenScanner;

  const _JoinClassBottomSheet({
    required this.student,
    required this.onOpenScanner,
  });

  @override
  State<_JoinClassBottomSheet> createState() => _JoinClassBottomSheetState();
}

class _JoinClassBottomSheetState extends State<_JoinClassBottomSheet> {
  final TextEditingController _codeController = TextEditingController();
  bool _manualEntry = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submitJoinCode(StudentClassesViewModel viewModel) async {
    FocusScope.of(context).unfocus();
    final enrolled = await viewModel.joinClassByCode(
      student: widget.student,
      rawCode: _codeController.text,
    );
    if (!mounted || enrolled == null) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Joined class using code ${_codeController.text.trim().toUpperCase()}.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final StudentClassesViewModel viewModel =
        context.watch<StudentClassesViewModel>();
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg + bottomInset,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text('Join Class', style: AppTypography.titleLg),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20),
                    color: AppColors.onSurfaceVariant,
                    tooltip: 'Close bottom sheet',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              if (viewModel.joinErrorMessage != null) ...<Widget>[
                AppErrorBanner(message: viewModel.joinErrorMessage!),
                const SizedBox(height: AppSpacing.md),
              ],

              AnimatedSwitcher(
                duration: AppDurations.stateChange,
                child: !_manualEntry
                    ? Column(
                        key: const ValueKey<String>('join_options'),
                        children: <Widget>[
                          _JoinOptionCard(
                            icon: Icons.qr_code_scanner,
                            iconColor: AppColors.primary,
                            title: 'Scan Class QR Code',
                            subtitle:
                                'Point camera at your instructor\'s screen',
                            onTap: widget.onOpenScanner,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          _JoinOptionCard(
                            icon: Icons.keyboard,
                            iconColor: AppColors.secondary,
                            title: 'Enter Join Code Manually',
                            subtitle: 'Type the 6-character code (e.g. CT-8492)',
                            onTap: () {
                              viewModel.clearJoinError();
                              setState(() => _manualEntry = true);
                            },
                          ),
                        ],
                      )
                    : Column(
                        key: const ValueKey<String>('manual_entry'),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Class Join Code',
                            style: AppTypography.labelMd,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          TextFormField(
                            controller: _codeController,
                            textCapitalization: TextCapitalization.characters,
                            style: AppTypography.bodyLg.tabular,
                            decoration: const InputDecoration(
                              filled: true,
                              fillColor: AppColors.surface,
                              hintText: 'CT-8492',
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: AppSecondaryButton(
                                  label: 'Back',
                                  onPressed: viewModel.isJoining
                                      ? null
                                      : () {
                                          viewModel.clearJoinError();
                                          setState(() => _manualEntry = false);
                                        },
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: AppPrimaryButton(
                                  label: 'Join Class',
                                  minHeight: 44,
                                  isLoading: viewModel.isJoining,
                                  onPressed: () => _submitJoinCode(viewModel),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JoinOptionCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _JoinOptionCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.mdRadius,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.secondaryButton,
          borderRadius: AppRadii.mdRadius,
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 22, color: iconColor),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: AppTypography.labelLg),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppTypography.bodySm),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
