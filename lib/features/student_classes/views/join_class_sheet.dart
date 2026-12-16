import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../../authentication/models/auth_user.dart';
import '../models/student_enrolled_class.dart';
import '../viewmodels/student_classes_viewmodel.dart';

/// Modal bottom sheet matching `#join-sheet` from `08_student_classes_home/code.html`.
class JoinClassBottomSheet extends StatefulWidget {
  final AuthUser student;
  final VoidCallback onScanQrSelected;

  const JoinClassBottomSheet({
    super.key,
    required this.student,
    required this.onScanQrSelected,
  });

  static Future<StudentEnrolledClass?> show(
    BuildContext context, {
    required AuthUser student,
    required VoidCallback onScanQrSelected,
  }) {
    context.read<StudentClassesViewModel>().clearJoinError();
    return showModalBottomSheet<StudentEnrolledClass?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surfaceElevated,
      barrierColor: AppColors.background.withValues(alpha: 0.8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.xl),
        ),
      ),
      builder: (_) => JoinClassBottomSheet(
        student: student,
        onScanQrSelected: onScanQrSelected,
      ),
    );
  }

  @override
  State<JoinClassBottomSheet> createState() => _JoinClassBottomSheetState();
}

class _JoinClassBottomSheetState extends State<JoinClassBottomSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _joinCodeController = TextEditingController();
  bool _showManualEntry = false;

  @override
  void dispose() {
    _joinCodeController.dispose();
    super.dispose();
  }

  void _toggleManualEntry(bool showManual, StudentClassesViewModel viewModel) {
    viewModel.clearJoinError();
    setState(() {
      _showManualEntry = showManual;
    });
  }

  String? _validateJoinCode(String? value) {
    final String trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Enter a class join code (e.g. CT-8492).';
    }
    if (trimmed.length < 4) {
      return 'Enter a valid join code (e.g. CT-8492).';
    }
    return null;
  }

  Future<void> _submitManualJoin(StudentClassesViewModel viewModel) async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final StudentEnrolledClass? joined = await viewModel.joinClassByCode(
      student: widget.student,
      joinCode: _joinCodeController.text,
    );

    if (!mounted || joined == null) return;
    Navigator.of(context).pop(joined);
  }

  @override
  Widget build(BuildContext context) {
    final StudentClassesViewModel viewModel =
        context.watch<StudentClassesViewModel>();
    final double keyboardBottom = MediaQuery.viewInsetsOf(context).bottom;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.xl),
        ),
        border: Border(
          top: BorderSide(color: AppColors.outline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: keyboardBottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // Sheet Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Join Class',
                        style: AppTypography.titleLg,
                      ),
                    ),
                    IconButton(
                      onPressed: viewModel.isJoining
                          ? null
                          : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 20),
                      color: AppColors.onSurfaceVariant,
                      tooltip: 'Close bottom sheet',
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Options vs Manual Join Code Entry
                AnimatedSwitcher(
                  duration: AppDurations.stateChange,
                  switchInCurve: AppCurves.stateChange,
                  switchOutCurve: AppCurves.stateChange,
                  child: _showManualEntry
                      ? _ManualJoinCodeForm(
                          key: const ValueKey<String>('manual-entry'),
                          formKey: _formKey,
                          controller: _joinCodeController,
                          validator: _validateJoinCode,
                          isJoining: viewModel.isJoining,
                          errorMessage: viewModel.joinErrorMessage,
                          onChanged: (_) => viewModel.clearJoinError(),
                          onBackPressed: () =>
                              _toggleManualEntry(false, viewModel),
                          onSubmitPressed: () => _submitManualJoin(viewModel),
                        )
                      : _JoinMethodOptions(
                          key: const ValueKey<String>('join-options'),
                          onScanQrTap: () {
                            Navigator.of(context).pop();
                            widget.onScanQrSelected();
                          },
                          onManualEntryTap: () =>
                              _toggleManualEntry(true, viewModel),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _JoinMethodOptions extends StatelessWidget {
  final VoidCallback onScanQrTap;
  final VoidCallback onManualEntryTap;

  const _JoinMethodOptions({
    super.key,
    required this.onScanQrTap,
    required this.onManualEntryTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _JoinOptionTile(
          icon: Icons.qr_code_scanner,
          iconColor: AppColors.primary,
          title: 'Scan Class QR Code',
          subtitle: 'Point camera at your instructor\'s screen',
          onTap: onScanQrTap,
        ),
        const SizedBox(height: AppSpacing.sm),
        _JoinOptionTile(
          icon: Icons.keyboard_outlined,
          iconColor: AppColors.secondary,
          title: 'Enter Join Code Manually',
          subtitle: 'Type the 6-character code (e.g. CT-8492)',
          onTap: onManualEntryTap,
        ),
      ],
    );
  }
}

class _JoinOptionTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _JoinOptionTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: AppRadii.mdRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.mdRadius,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: AppRadii.mdRadius,
            border: Border.all(color: AppColors.outline),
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
      ),
    );
  }
}

class _ManualJoinCodeForm extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController controller;
  final String? Function(String?) validator;
  final bool isJoining;
  final String? errorMessage;
  final ValueChanged<String> onChanged;
  final VoidCallback onBackPressed;
  final VoidCallback onSubmitPressed;

  const _ManualJoinCodeForm({
    super.key,
    required this.formKey,
    required this.controller,
    required this.validator,
    required this.isJoining,
    required this.errorMessage,
    required this.onChanged,
    required this.onBackPressed,
    required this.onSubmitPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppLabeledTextField(
            label: 'Class Join Code',
            controller: controller,
            hintText: 'CT-8492',
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            tabularNumbers: true,
            fillColor: AppColors.surface,
            enabled: !isJoining,
            validator: validator,
            onChanged: onChanged,
            onFieldSubmitted: (_) => onSubmitPressed(),
          ),
          if (errorMessage != null) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            AppErrorBanner(message: errorMessage!),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: AppSecondaryButton(
                  label: 'Back',
                  backgroundColor: AppColors.surface,
                  minHeight: 44,
                  onPressed: isJoining ? null : onBackPressed,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppPrimaryButton(
                  label: 'Join Class',
                  minHeight: 44,
                  isLoading: isJoining,
                  onPressed: onSubmitPressed,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
