import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Labeled form field adhering to NCTU Design System tokens and mobile touch targets.
class AppLabeledTextField extends StatelessWidget {
  final String label;
  final Widget? trailingLabelAction;
  final TextEditingController controller;
  final String hintText;
  final IconData? prefixIcon;
  final bool obscureText;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final String? Function(String?)? validator;
  final void Function(String)? onFieldSubmitted;
  final void Function(String)? onChanged;
  final bool tabularNumbers;
  final Color fillColor;
  final bool enabled;

  const AppLabeledTextField({
    super.key,
    required this.label,
    required this.controller,
    required this.hintText,
    this.trailingLabelAction,
    this.prefixIcon,
    this.obscureText = false,
    this.suffixIcon,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.validator,
    this.onFieldSubmitted,
    this.onChanged,
    this.tabularNumbers = false,
    this.fillColor = AppColors.surfaceElevated,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final TextStyle inputStyle = tabularNumbers
        ? AppTypography.bodyLg.tabular
        : AppTypography.bodyLg;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelMd,
              ),
            ),
            if (trailingLabelAction != null) const SizedBox(width: AppSpacing.sm),
            ?trailingLabelAction,
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          controller: controller,
          enabled: enabled,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          textCapitalization: textCapitalization,
          autofillHints: autofillHints,
          validator: validator,
          onFieldSubmitted: onFieldSubmitted,
          onChanged: onChanged,
          style: inputStyle,
          cursorColor: AppColors.primary,
          decoration: InputDecoration(
            filled: true,
            fillColor: fillColor,
            hintText: hintText,
            prefixIcon: prefixIcon != null
                ? Icon(prefixIcon, size: 20, color: AppColors.onSurfaceVariant)
                : null,
            prefixIconConstraints: const BoxConstraints(
              minWidth: 48,
              minHeight: 48,
            ),
            suffixIcon: suffixIcon,
            constraints: const BoxConstraints(minHeight: 48),
          ),
        ),
      ],
    );
  }
}
