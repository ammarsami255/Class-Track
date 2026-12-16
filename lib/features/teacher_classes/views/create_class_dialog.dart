import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_text_field.dart';

/// Input payload returned by [CreateClassDialog].
class CreateClassInput {
  final String courseCode;
  final String courseName;
  final String section;

  const CreateClassInput({
    required this.courseCode,
    required this.courseName,
    required this.section,
  });
}

/// Modal dialog matching `#create-class-modal` from `03_teacher_classes_home`.
class CreateClassDialog extends StatefulWidget {
  const CreateClassDialog({super.key});

  static Future<CreateClassInput?> show(BuildContext context) {
    return showDialog<CreateClassInput>(
      context: context,
      barrierColor: AppColors.background.withValues(alpha: 0.8),
      builder: (_) => const CreateClassDialog(),
    );
  }

  @override
  State<CreateClassDialog> createState() => _CreateClassDialogState();
}

class _CreateClassDialogState extends State<CreateClassDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _courseCodeController = TextEditingController();
  final TextEditingController _courseNameController = TextEditingController();
  final TextEditingController _sectionController = TextEditingController();

  @override
  void dispose() {
    _courseCodeController.dispose();
    _courseNameController.dispose();
    _sectionController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      CreateClassInput(
        courseCode: _courseCodeController.text.trim().toUpperCase(),
        courseName: _courseNameController.text.trim(),
        section: _sectionController.text.trim(),
      ),
    );
  }

  String? _validateRequired(String? value, String fieldLabel) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter $fieldLabel.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.lg,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // Header
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Create Class', style: AppTypography.headlineMd),
                          SizedBox(height: AppSpacing.xs),
                          Text(
                            'A join code and QR code will be generated.',
                            style: AppTypography.bodySm,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 20),
                      color: AppColors.onSurfaceVariant,
                      tooltip: 'Close dialog',
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Form Fields
                AppLabeledTextField(
                  label: 'Course Code',
                  controller: _courseCodeController,
                  hintText: 'e.g. CS402',
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.next,
                  fillColor: AppColors.surface,
                  validator: (String? v) =>
                      _validateRequired(v, 'a course code'),
                ),
                const SizedBox(height: AppSpacing.md),
                AppLabeledTextField(
                  label: 'Course Name',
                  controller: _courseNameController,
                  hintText: 'e.g. Mobile Programming II',
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  fillColor: AppColors.surface,
                  validator: (String? v) =>
                      _validateRequired(v, 'a course name'),
                ),
                const SizedBox(height: AppSpacing.md),
                AppLabeledTextField(
                  label: 'Section',
                  controller: _sectionController,
                  hintText: 'e.g. Section A',
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  fillColor: AppColors.surface,
                  validator: (String? v) => _validateRequired(v, 'a section'),
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Footer Actions
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    AppSecondaryButton(
                      label: 'Cancel',
                      expand: false,
                      backgroundColor: AppColors.surface,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    AppPrimaryButton(
                      label: 'Create',
                      expand: false,
                      minHeight: 44,
                      onPressed: _submit,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
