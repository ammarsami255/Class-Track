import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../models/class_detail.dart';

/// Classroom projection dialog displaying an enlarged high-contrast QR code and Join Code.
class ProjectorQrDialog extends StatelessWidget {
  final ClassDetail detail;

  const ProjectorQrDialog({
    super.key,
    required this.detail,
  });

  static Future<void> show(BuildContext context, ClassDetail detail) {
    return showDialog<void>(
      context: context,
      barrierColor: AppColors.background.withValues(alpha: 0.9),
      builder: (_) => ProjectorQrDialog(detail: detail),
    );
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          detail.summary.displayTitle,
                          style: AppTypography.titleLg,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Projector Mode · ${detail.summary.section}',
                          style: AppTypography.bodySm,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20),
                    color: AppColors.onSurfaceVariant,
                    tooltip: 'Close projector view',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.onBackground,
                  borderRadius: AppRadii.mdRadius,
                ),
                child: QrImageView(
                  data: detail.qrPayload,
                  version: QrVersions.auto,
                  size: 216,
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
              const SizedBox(height: AppSpacing.lg),
              const Text('Join Code', style: AppTypography.labelMd),
              const SizedBox(height: AppSpacing.xs),
              Text(
                detail.summary.joinCode,
                style: AppTypography.timerLg.copyWith(letterSpacing: 1.0),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppPrimaryButton(
                label: 'Done',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
