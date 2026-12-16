import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_bottom_nav_bar.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_grouped_card.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../../authentication/models/auth_user.dart';
import '../models/device_permission_item.dart';
import '../viewmodels/profile_viewmodel.dart';

/// Feature 02 — Profile & Identity screen presenting academic identity and device permissions.
class ProfileIdentityScreen extends StatefulWidget {
  final VoidCallback onSignedOut;
  final VoidCallback? onClassesTabSelected;
  final bool showBottomNavigation;

  const ProfileIdentityScreen({
    super.key,
    required this.onSignedOut,
    this.onClassesTabSelected,
    this.showBottomNavigation = true,
  });

  @override
  State<ProfileIdentityScreen> createState() => _ProfileIdentityScreenState();
}

class _ProfileIdentityScreenState extends State<ProfileIdentityScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProfileViewModel>().loadProfile();
    });
  }

  Future<void> _handleSignOut(ProfileViewModel viewModel) async {
    final bool signedOut = await viewModel.signOut();
    if (signedOut && mounted) {
      widget.onSignedOut();
    }
  }

  void _handleBottomNavTap(AppNavTab tab) {
    if (tab == AppNavTab.profile) return;
    if (widget.onClassesTabSelected != null) {
      widget.onClassesTabSelected!();
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Student Classes Home belongs to Feature 08 and is not part of this 4-feature scope.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final ProfileViewModel viewModel = context.watch<ProfileViewModel>();

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: widget.showBottomNavigation
          ? AppBottomNavBar(
              currentTab: AppNavTab.profile,
              onTabSelected: _handleBottomNavTap,
            )
          : null,
      body: SafeArea(
        bottom: !widget.showBottomNavigation,
        child: Column(
          children: <Widget>[
            // Top App Header
            const _ProfileHeader(),

            // Scrollable Body
            Expanded(
              child: _buildBody(viewModel),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(ProfileViewModel viewModel) {
    if (viewModel.isLoading && viewModel.user == null) {
      return const AppLoadingView(message: 'Loading academic profile...');
    }

    if (viewModel.user == null) {
      return AppErrorStateView(
        title: 'Profile unavailable',
        message: viewModel.errorMessage ?? 'Unable to load your academic ID.',
        onRetry: () => viewModel.loadProfile(),
      );
    }

    final AuthUser user = viewModel.user!;

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surfaceElevated,
      onRefresh: () => viewModel.loadProfile(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageX,
          vertical: 20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Identity Summary
            _IdentitySummaryHeader(user: user),
            const SizedBox(height: AppSpacing.lg),

            // University Account Details
            const Text(
              'University Account',
              style: AppTypography.labelMd,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppGroupedCard(
              children: <Widget>[
                _AccountDetailRow(label: 'Full Name', value: user.fullName),
                _AccountDetailRow(
                  label: 'Role',
                  value: user.role.displayLabel,
                ),
                _AccountDetailRow(
                  label: user.role.academicIdLabel,
                  value: user.academicId,
                  tabularValue: true,
                ),
                _AccountDetailRow(label: 'Email', value: user.email),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            // Device Permissions
            const Text(
              'Device Permissions',
              style: AppTypography.labelMd,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppGroupedCard(
              children: viewModel.permissions
                  .map(
                    (DevicePermissionItem item) => _PermissionRow(
                      item: item,
                      onTap: () => viewModel.requestPermission(item.type),
                    ),
                  )
                  .toList(growable: false),
            ),

            if (viewModel.errorMessage != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              AppErrorBanner(message: viewModel.errorMessage!),
            ],

            const SizedBox(height: AppSpacing.lg),

            // Sign Out Action
            AppDestructiveButton(
              label: 'Sign Out',
              icon: Icons.logout,
              isLoading: viewModel.isSigningOut,
              onPressed: () => _handleSignOut(viewModel),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader();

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
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          const Text('Profile', style: AppTypography.headlineLg),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              AppConstants.academicIdSubtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: AppTypography.labelMd,
            ),
          ),
        ],
      ),
    );
  }
}

class _IdentitySummaryHeader extends StatelessWidget {
  final AuthUser user;

  const _IdentitySummaryHeader({required this.user});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.outline),
          ),
          alignment: Alignment.center,
          child: Text(
            user.initials,
            style: AppTypography.headlineMd.copyWith(color: AppColors.primary),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(user.fullName, style: AppTypography.titleLg),
              const SizedBox(height: AppSpacing.xs),
              Text(
                user.roleAndIdSummary,
                style: AppTypography.bodyMd.tabular.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AccountDetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool tabularValue;

  const _AccountDetailRow({
    required this.label,
    required this.value,
    this.tabularValue = false,
  });

  @override
  Widget build(BuildContext context) {
    final TextStyle valueStyle = tabularValue
        ? AppTypography.bodyMd.tabular
        : AppTypography.bodyMd;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 13,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: valueStyle,
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final DevicePermissionItem item;
  final VoidCallback onTap;

  const _PermissionRow({
    required this.item,
    required this.onTap,
  });

  IconData get _icon => switch (item.type) {
    DevicePermissionType.location => Icons.location_on_outlined,
    DevicePermissionType.camera => Icons.photo_camera_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 13,
        ),
        child: Row(
          children: <Widget>[
            Icon(_icon, size: 20, color: AppColors.onSurfaceVariant),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(item.title, style: AppTypography.bodyMd),
                  Text(item.subtitle, style: AppTypography.bodySm),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            AppStatusBadge(
              label: item.status.badgeLabel,
              tone: item.status.isGranted
                  ? AppStatusTone.success
                  : AppStatusTone.error,
            ),
          ],
        ),
      ),
    );
  }
}
