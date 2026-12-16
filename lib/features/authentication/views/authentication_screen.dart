import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/nctu_logo_mark.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../models/auth_user.dart';
import '../viewmodels/authentication_viewmodel.dart';

/// Feature 01 — ClassTrack Authentication screen (Sign In & Sign Up).
class AuthenticationScreen extends StatefulWidget {
  final void Function(AuthUser user) onAuthenticated;

  const AuthenticationScreen({
    super.key,
    required this.onAuthenticated,
  });

  @override
  State<AuthenticationScreen> createState() => _AuthenticationScreenState();
}

class _AuthenticationScreenState extends State<AuthenticationScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _academicIdController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final AuthenticationViewModel viewModel =
          context.read<AuthenticationViewModel>();
      final AuthUser? restored = await viewModel.restoreSession();
      if (restored != null && mounted) {
        widget.onAuthenticated(restored);
      }
    });
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _academicIdController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthenticationViewModel viewModel) async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final AuthUser? user;
    if (viewModel.isSignUp) {
      user = await viewModel.signUp(
        fullName: _fullNameController.text,
        academicId: _academicIdController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
    } else {
      user = await viewModel.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
    }

    if (user != null && mounted) {
      _passwordController.clear();
      widget.onAuthenticated(user);
    }
  }

  Future<void> _showForgotPasswordDialog(
    AuthenticationViewModel viewModel,
  ) async {
    final TextEditingController resetEmailController = TextEditingController(
      text: _emailController.text.trim(),
    );
    final GlobalKey<FormState> resetFormKey = GlobalKey<FormState>();

    final String? emailToReset = await showDialog<String>(
      context: context,
      barrierColor: AppColors.background.withValues(alpha: 0.8),
      builder: (BuildContext dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.lg,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Form(
              key: resetFormKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Reset Password',
                              style: AppTypography.headlineMd,
                            ),
                            SizedBox(height: AppSpacing.xs),
                            Text(
                              'Enter your university email to receive reset instructions.',
                              style: AppTypography.bodySm,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        icon: const Icon(Icons.close, size: 20),
                        color: AppColors.onSurfaceVariant,
                        tooltip: 'Close dialog',
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppLabeledTextField(
                    label: 'University Email',
                    controller: resetEmailController,
                    hintText: viewModel.selectedRole.emailHint,
                    prefixIcon: Icons.mail_outline,
                    keyboardType: TextInputType.emailAddress,
                    fillColor: AppColors.surface,
                    validator: viewModel.validateEmail,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      AppSecondaryButton(
                        label: 'Cancel',
                        expand: false,
                        backgroundColor: AppColors.surface,
                        onPressed: () => Navigator.of(dialogContext).pop(),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      AppPrimaryButton(
                        label: 'Send Link',
                        expand: false,
                        minHeight: 44,
                        onPressed: () {
                          if (!resetFormKey.currentState!.validate()) return;
                          Navigator.of(dialogContext).pop(
                            resetEmailController.text.trim(),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    resetEmailController.dispose();

    if (emailToReset != null && mounted) {
      await viewModel.sendPasswordReset(emailToReset);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthenticationViewModel viewModel =
        context.watch<AuthenticationViewModel>();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: <Widget>[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.pageX,
                AppSpacing.xl,
                AppSpacing.pageX,
                AppSpacing.lg,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // Top Brand Header
                    const _AuthBrandHeader(),
                    const SizedBox(height: AppSpacing.lg),

                    // Sign In / Sign Up Switch
                    _AuthModeTabs(
                      mode: viewModel.mode,
                      onModeChanged: (AuthMode mode) {
                        _formKey.currentState?.reset();
                        viewModel.switchMode(mode);
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Authentication Form
                    Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          // Academic Role Selector
                          const Text(
                            'Academic Role',
                            style: AppTypography.labelMd,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: _RoleOptionCard(
                                  label: 'Student',
                                  icon: Icons.school_outlined,
                                  selected:
                                      viewModel.selectedRole == UserRole.student,
                                  onTap: () =>
                                      viewModel.selectRole(UserRole.student),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: _RoleOptionCard(
                                  label: 'Teacher',
                                  icon: Icons.co_present_outlined,
                                  selected:
                                      viewModel.selectedRole == UserRole.teacher,
                                  onTap: () =>
                                      viewModel.selectRole(UserRole.teacher),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),

                          // Sign Up Extra Fields
                          if (viewModel.isSignUp) ...<Widget>[
                            AppLabeledTextField(
                              label: 'Full Name',
                              controller: _fullNameController,
                              hintText: 'Tariq Mansour',
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              autofillHints: const <String>[AutofillHints.name],
                              validator: viewModel.validateFullName,
                              onChanged: (_) => viewModel.clearFeedback(),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            AppLabeledTextField(
                              label: viewModel.selectedRole.academicIdLabel,
                              controller: _academicIdController,
                              hintText: viewModel.selectedRole.academicIdHint,
                              keyboardType:
                                  viewModel.selectedRole == UserRole.student
                                  ? TextInputType.number
                                  : TextInputType.text,
                              textInputAction: TextInputAction.next,
                              tabularNumbers: true,
                              validator: viewModel.validateAcademicId,
                              onChanged: (_) => viewModel.clearFeedback(),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],

                          // University Email
                          AppLabeledTextField(
                            label: 'University Email',
                            controller: _emailController,
                            hintText: viewModel.selectedRole.emailHint,
                            prefixIcon: Icons.mail_outline,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const <String>[AutofillHints.email],
                            validator: viewModel.validateEmail,
                            onChanged: (_) => viewModel.clearFeedback(),
                          ),
                          const SizedBox(height: AppSpacing.md),

                          // Password
                          AppLabeledTextField(
                            label: 'Password',
                            trailingLabelAction: viewModel.isSignUp
                                ? null
                                : GestureDetector(
                                    onTap: () =>
                                        _showForgotPasswordDialog(viewModel),
                                    behavior: HitTestBehavior.opaque,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 2,
                                      ),
                                      child: Text(
                                        'Forgot password?',
                                        style: AppTypography.labelMd.copyWith(
                                          color: AppColors.onSecondaryContainer,
                                        ),
                                      ),
                                    ),
                                  ),
                            controller: _passwordController,
                            hintText: 'Enter your password',
                            prefixIcon: Icons.lock_outline,
                            obscureText: viewModel.isPasswordObscured,
                            textInputAction: TextInputAction.done,
                            autofillHints: <String>[
                              viewModel.isSignUp
                                  ? AutofillHints.newPassword
                                  : AutofillHints.password,
                            ],
                            suffixIcon: IconButton(
                              onPressed: viewModel.togglePasswordVisibility,
                              icon: Icon(
                                viewModel.isPasswordObscured
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 20,
                                color: AppColors.onSurfaceVariant,
                              ),
                              tooltip: viewModel.isPasswordObscured
                                  ? 'Show password'
                                  : 'Hide password',
                            ),
                            validator: viewModel.validatePassword,
                            onChanged: (_) => viewModel.clearFeedback(),
                            onFieldSubmitted: (_) => _submit(viewModel),
                          ),

                          if (viewModel.errorMessage != null) ...<Widget>[
                            const SizedBox(height: AppSpacing.md),
                            AppErrorBanner(message: viewModel.errorMessage!),
                          ],

                          if (viewModel.infoMessage != null) ...<Widget>[
                            const SizedBox(height: AppSpacing.md),
                            _AuthInfoBanner(message: viewModel.infoMessage!),
                          ],

                          const SizedBox(height: AppSpacing.lg),

                          // Primary CTA Button
                          AppPrimaryButton(
                            label: viewModel.submitButtonLabel,
                            isLoading: viewModel.isLoading,
                            onPressed: () => _submit(viewModel),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Footer pinned to bottom on tall viewports, scrollable on compact/keyboard viewports
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.pageX,
                    0,
                    AppSpacing.pageX,
                    AppSpacing.lg,
                  ),
                  child: _AuthFooter(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthBrandHeader extends StatelessWidget {
  const _AuthBrandHeader();

  @override
  Widget build(BuildContext context) {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        NctuLogoMark(size: 36),
        SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(AppConstants.appName, style: AppTypography.headlineLg),
              Text(
                AppConstants.universityName,
                style: AppTypography.bodySm,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AuthModeTabs extends StatelessWidget {
  final AuthMode mode;
  final ValueChanged<AuthMode> onModeChanged;

  const _AuthModeTabs({
    required this.mode,
    required this.onModeChanged,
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
            child: _ModeTabButton(
              label: 'Sign In',
              selected: mode == AuthMode.signIn,
              onTap: () => onModeChanged(AuthMode.signIn),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _ModeTabButton(
              label: 'Sign Up',
              selected: mode == AuthMode.signUp,
              onTap: () => onModeChanged(AuthMode.signUp),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.smRadius,
        child: AnimatedContainer(
          duration: AppDurations.stateChange,
          curve: AppCurves.stateChange,
          constraints: const BoxConstraints(minHeight: 42),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: BoxDecoration(
            color: selected ? AppColors.surfaceElevated : Colors.transparent,
            borderRadius: AppRadii.smRadius,
            border: Border.all(
              color: selected ? AppColors.outline : Colors.transparent,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelLg.copyWith(
              color: selected ? AppColors.primary : AppColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleOptionCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleOptionCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color fg = selected ? AppColors.primary : AppColors.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.mdRadius,
        child: AnimatedContainer(
          duration: AppDurations.stateChange,
          curve: AppCurves.stateChange,
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: BoxDecoration(
            color: selected ? AppColors.surfaceElevated : AppColors.surface,
            borderRadius: AppRadii.mdRadius,
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelLg.copyWith(color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AuthInfoBanner extends StatelessWidget {
  final String message;

  const _AuthInfoBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.infoContainer,
        borderRadius: AppRadii.mdRadius,
        border: Border.all(color: AppColors.info),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.info_outline,
            size: 20,
            color: AppColors.onInfoContainer,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.onInfoContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthFooter extends StatelessWidget {
  const _AuthFooter();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.outlineVariant),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          const Expanded(
            child: Text(
              AppConstants.academicTerm,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySm,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            AppConstants.appVersion,
            style: AppTypography.labelMd.tabular,
          ),
        ],
      ),
    );
  }
}
