import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_bottom_nav_bar.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../../authentication/models/auth_user.dart';
import '../models/class_summary.dart';
import '../viewmodels/teacher_classes_viewmodel.dart';
import 'create_class_dialog.dart';

/// Feature 03 — Teacher Classes Home dashboard listing managed classes and class creation.
class TeacherClassesHomeScreen extends StatefulWidget {
  final AuthUser teacher;
  final void Function(ClassSummary selectedClass) onClassSelected;
  final VoidCallback onProfileTabSelected;
  final bool showBottomNavigation;

  const TeacherClassesHomeScreen({
    super.key,
    required this.teacher,
    required this.onClassSelected,
    required this.onProfileTabSelected,
    this.showBottomNavigation = true,
  });

  @override
  State<TeacherClassesHomeScreen> createState() =>
      _TeacherClassesHomeScreenState();
}

class _TeacherClassesHomeScreenState extends State<TeacherClassesHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TeacherClassesViewModel>().loadClasses(widget.teacher.uid);
    });
  }

  Future<void> _openCreateClassModal(
    TeacherClassesViewModel viewModel,
  ) async {
    final CreateClassInput? input = await CreateClassDialog.show(context);
    if (input == null || !mounted) return;

    final ClassSummary? created = await viewModel.createClass(
      teacher: widget.teacher,
      courseCode: input.courseCode,
      courseName: input.courseName,
      section: input.section,
    );

    if (!mounted) return;

    if (created != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Created ${created.courseCode} · Join Code: ${created.joinCode}',
            ),
          ),
        );
    } else if (viewModel.createErrorMessage != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(viewModel.createErrorMessage!)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final TeacherClassesViewModel viewModel =
        context.watch<TeacherClassesViewModel>();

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
            // Compact Identity & Page Header
            _TeacherClassesHeader(
              teacher: widget.teacher,
              isCreating: viewModel.isCreating,
              onCreatePressed: () => _openCreateClassModal(viewModel),
            ),

            // Classes List / State Views
            Expanded(
              child: _buildBody(viewModel),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(TeacherClassesViewModel viewModel) {
    if (viewModel.isLoading && viewModel.classes.isEmpty) {
      return const AppLoadingView(message: 'Loading your classes...');
    }

    if (viewModel.errorMessage != null && viewModel.classes.isEmpty) {
      return AppErrorStateView(
        title: 'Unable to load classes',
        message: viewModel.errorMessage!,
        onRetry: () =>
            viewModel.loadClasses(widget.teacher.uid, force: true),
      );
    }

    if (viewModel.classes.isEmpty) {
      return AppEmptyStateView(
        icon: Icons.class_outlined,
        title: 'No classes yet',
        message:
            'Create your first class to generate a join code and QR code for students.',
        actionLabel: 'Create Class',
        onAction: () => _openCreateClassModal(viewModel),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surfaceElevated,
      onRefresh: () =>
          viewModel.loadClasses(widget.teacher.uid, force: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageX,
          vertical: AppSpacing.lg,
        ),
        itemCount: viewModel.classes.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (BuildContext context, int index) {
          final ClassSummary item = viewModel.classes[index];
          return _ClassSummaryCard(
            classSummary: item,
            onTap: () => widget.onClassSelected(item),
          );
        },
      ),
    );
  }
}

class _TeacherClassesHeader extends StatelessWidget {
  final AuthUser teacher;
  final bool isCreating;
  final VoidCallback onCreatePressed;

  const _TeacherClassesHeader({
    required this.teacher,
    required this.isCreating,
    required this.onCreatePressed,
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
            teacher.fullIdentityLine,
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
                  'My Classes',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.headlineLg,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              AppPrimaryButton(
                label: 'Create Class',
                icon: Icons.add,
                expand: false,
                minHeight: 42,
                isLoading: isCreating,
                onPressed: onCreatePressed,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ClassSummaryCard extends StatelessWidget {
  final ClassSummary classSummary;
  final VoidCallback onTap;

  const _ClassSummaryCard({
    required this.classSummary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasActiveSession = classSummary.isSessionCurrentlyActive;
    final String? remainingTime = classSummary.formattedRemainingTime;

    return Material(
      color: AppColors.surface,
      borderRadius: AppRadii.lgRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.lgRadius,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: AppRadii.lgRadius,
            border: Border.all(
              color: hasActiveSession
                  ? AppColors.outline
                  : AppColors.outlineVariant,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Top Title & Chevron
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          classSummary.displayTitle,
                          style: AppTypography.titleLg,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          classSummary.subtitle,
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
              const SizedBox(height: AppSpacing.sm),

              // Bottom Status & Student Count Row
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
                      child: hasActiveSession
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
                                const SizedBox(width: 6),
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
                      classSummary.enrolledCountLabel,
                      style: AppTypography.bodySm.tabular,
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
