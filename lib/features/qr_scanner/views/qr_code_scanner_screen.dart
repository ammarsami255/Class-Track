import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../../class_details/models/enrolled_student.dart';
import '../../teacher_classes/models/class_summary.dart';
import '../viewmodels/qr_scanner_viewmodel.dart';

/// Feature 09 — On-device ML Kit QR Code Scanner (`09_qr_code_scanner/code.html`).
class QrCodeScannerScreen extends StatefulWidget {
  final QrScannerArgs args;

  /// Optional test hook overriding native [MobileScanner] platform channel view.
  final Widget Function(BuildContext context, QrScannerViewModel viewModel)?
  scannerViewBuilder;

  const QrCodeScannerScreen({
    super.key,
    required this.args,
    this.scannerViewBuilder,
  });

  @override
  State<QrCodeScannerScreen> createState() => _QrCodeScannerScreenState();
}

class _QrCodeScannerScreenState extends State<QrCodeScannerScreen> {
  MobileScannerController? _scannerController;
  QrScannerViewModel? _viewModel;

  @override
  void initState() {
    super.initState();
    if (widget.scannerViewBuilder == null) {
      _scannerController = MobileScannerController(
        formats: const <BarcodeFormat>[BarcodeFormat.qrCode],
        detectionSpeed: DetectionSpeed.normal,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final QrScannerViewModel vm = context.read<QrScannerViewModel>();
      _viewModel = vm;
      vm.initialize(widget.args);
    });
  }

  @override
  void dispose() {
    _scannerController?.dispose();
    _viewModel?.clear(notify: false);
    super.dispose();
  }

  Future<void> _toggleFlash(QrScannerViewModel viewModel) async {
    final bool next = !viewModel.torchEnabled;
    viewModel.setTorchEnabled(next);
    if (_scannerController != null) {
      try {
        await _scannerController!.toggleTorch();
      } catch (_) {
        // Torch unavailable on some devices/emulators; fail silently.
      }
    }
  }

  Future<void> _handleJoinClass(QrScannerViewModel viewModel) async {
    final EnrolledStudent? enrolled = await viewModel.confirmJoinClass();
    if (!mounted || enrolled == null) return;
    Navigator.of(context).pop(enrolled);
  }

  @override
  Widget build(BuildContext context) {
    final QrScannerViewModel viewModel = context.watch<QrScannerViewModel>();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _ScannerHeader(
              torchEnabled: viewModel.torchEnabled,
              onBackPressed: () => Navigator.of(context).pop(),
              onFlashPressed: () => _toggleFlash(viewModel),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.pageX,
                      vertical: AppSpacing.md,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - AppSpacing.md * 2)
                            .clamp(0.0, double.infinity),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          const SizedBox(height: AppSpacing.xs),
                          Column(
                            children: <Widget>[
                              _ScannerReticleFrame(
                                child: _buildCameraSurface(viewModel),
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              Text(
                                viewModel.statusLabel,
                                textAlign: TextAlign.center,
                                style: AppTypography.bodyMd.copyWith(
                                  color: viewModel.stage == QrScanStage.error
                                      ? AppColors.onErrorContainer
                                      : AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              const Text(
                                'On-device detection via Google ML Kit',
                                textAlign: TextAlign.center,
                                style: AppTypography.bodySm,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          _DetectionBottomCard(
                            viewModel: viewModel,
                            onJoinPressed: () => _handleJoinClass(viewModel),
                            onRetryScan: viewModel.resetScan,
                            onEnableCamera: () =>
                                viewModel.checkOrRequestPermission(
                                  autoRequest: true,
                                ),
                            onOpenSettings: viewModel.openCameraSettings,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraSurface(QrScannerViewModel viewModel) {
    if (viewModel.stage == QrScanStage.permissionDenied) {
      return const Center(
        child: Icon(
          Icons.videocam_off_outlined,
          size: 48,
          color: AppColors.onSurfaceVariant,
        ),
      );
    }

    if (viewModel.stage == QrScanStage.checkingPermission) {
      return const Center(child: CircularProgressIndicator());
    }

    if (widget.scannerViewBuilder != null) {
      return widget.scannerViewBuilder!(context, viewModel);
    }

    return MobileScanner(
      controller: _scannerController,
      fit: BoxFit.cover,
      onDetect: (BarcodeCapture capture) {
        for (final Barcode barcode in capture.barcodes) {
          final String? value = barcode.rawValue;
          if (value != null && value.trim().isNotEmpty) {
            viewModel.handleBarcodeValue(value);
            break;
          }
        }
      },
      errorBuilder: (BuildContext context, MobileScannerException error) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(
                  Icons.camera_alt_outlined,
                  size: 36,
                  color: AppColors.onErrorContainer,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  error.errorDetails?.message ?? 'Camera unavailable',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onErrorContainer,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ScannerHeader extends StatelessWidget {
  final bool torchEnabled;
  final VoidCallback onBackPressed;
  final VoidCallback onFlashPressed;

  const _ScannerHeader({
    required this.torchEnabled,
    required this.onBackPressed,
    required this.onFlashPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageX,
        AppSpacing.lg,
        AppSpacing.pageX,
        AppSpacing.md,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          _SquareHeaderButton(
            icon: Icons.arrow_back,
            tooltip: 'Back to classes',
            active: false,
            onTap: onBackPressed,
          ),
          const Expanded(
            child: Text(
              'Scan Class QR',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.titleLg,
            ),
          ),
          _SquareHeaderButton(
            icon: torchEnabled ? Icons.flash_on : Icons.flash_off,
            tooltip: 'Toggle flashlight',
            active: torchEnabled,
            onTap: onFlashPressed,
          ),
        ],
      ),
    );
  }
}

class _SquareHeaderButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;

  const _SquareHeaderButton({
    required this.icon,
    required this.tooltip,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.mdRadius,
        child: AnimatedContainer(
          duration: AppDurations.stateChange,
          curve: AppCurves.stateChange,
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: active ? AppColors.primary : AppColors.surfaceElevated,
            borderRadius: AppRadii.mdRadius,
            border: Border.all(
              color: active ? AppColors.primary : AppColors.outline,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: 20,
            color: active ? AppColors.onPrimary : AppColors.onSurface,
          ),
        ),
      ),
    );
  }
}

class _ScannerReticleFrame extends StatelessWidget {
  final Widget child;

  const _ScannerReticleFrame({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 256,
      height: 256,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lgRadius,
        border: Border.all(color: AppColors.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          child,
          // Four non-glowing amber reticle corner brackets matching Stitch 09
          const Positioned(
            top: 12,
            left: 12,
            child: _ReticleCorner(top: true, left: true),
          ),
          const Positioned(
            top: 12,
            right: 12,
            child: _ReticleCorner(top: true, left: false),
          ),
          const Positioned(
            bottom: 12,
            left: 12,
            child: _ReticleCorner(top: false, left: true),
          ),
          const Positioned(
            bottom: 12,
            right: 12,
            child: _ReticleCorner(top: false, left: false),
          ),
        ],
      ),
    );
  }
}

class _ReticleCorner extends StatelessWidget {
  final bool top;
  final bool left;

  const _ReticleCorner({required this.top, required this.left});

  @override
  Widget build(BuildContext context) {
    const BorderSide side = BorderSide(color: AppColors.primary, width: 2.5);
    return IgnorePointer(
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          border: Border(
            top: top ? side : BorderSide.none,
            bottom: top ? BorderSide.none : side,
            left: left ? side : BorderSide.none,
            right: left ? BorderSide.none : side,
          ),
          borderRadius: BorderRadius.only(
            topLeft: top && left ? const Radius.circular(8) : Radius.zero,
            topRight: top && !left ? const Radius.circular(8) : Radius.zero,
            bottomLeft: !top && left ? const Radius.circular(8) : Radius.zero,
            bottomRight: !top && !left ? const Radius.circular(8) : Radius.zero,
          ),
        ),
      ),
    );
  }
}

class _DetectionBottomCard extends StatelessWidget {
  final QrScannerViewModel viewModel;
  final VoidCallback onJoinPressed;
  final VoidCallback onRetryScan;
  final VoidCallback onEnableCamera;
  final VoidCallback onOpenSettings;

  const _DetectionBottomCard({
    required this.viewModel,
    required this.onJoinPressed,
    required this.onRetryScan,
    required this.onEnableCamera,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final ClassSummary? detectedClass = viewModel.detectedClass;
    final bool isJoining = viewModel.stage == QrScanStage.joining;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: AppRadii.lgRadius,
        border: Border.all(color: AppColors.outline),
      ),
      child: switch (viewModel.stage) {
        QrScanStage.permissionDenied => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const AppStatusBadge(
              label: 'CAMERA REQUIRED',
              tone: AppStatusTone.error,
            ),
            const SizedBox(height: AppSpacing.xs),
            const Text('Camera Permission Denied', style: AppTypography.titleMd),
            const SizedBox(height: AppSpacing.xs),
            Text(
              viewModel.errorMessage ??
                  'Grant camera access to scan your instructor\'s QR code.',
              style: AppTypography.bodySm,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: AppSecondaryButton(
                    label: 'Open Settings',
                    onPressed: onOpenSettings,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppPrimaryButton(
                    label: 'Allow Camera',
                    minHeight: 44,
                    onPressed: onEnableCamera,
                  ),
                ),
              ],
            ),
          ],
        ),
        QrScanStage.detected || QrScanStage.joining when detectedClass != null =>
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const AppStatusBadge(
                label: 'CODE DETECTED',
                tone: AppStatusTone.success,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(detectedClass.displayTitle, style: AppTypography.titleLg),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Join Code: ${detectedClass.joinCode} · ${detectedClass.section}',
                style: AppTypography.bodySm.tabular,
              ),
              const SizedBox(height: AppSpacing.md),
              AppPrimaryButton(
                label: 'Join Class',
                minHeight: 48,
                isLoading: isJoining,
                onPressed: onJoinPressed,
              ),
            ],
          ),
        QrScanStage.error => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            AppErrorBanner(
              message: viewModel.errorMessage ?? 'Unable to enroll using QR code.',
            ),
            const SizedBox(height: AppSpacing.md),
            AppSecondaryButton(
              label: 'Scan Again',
              icon: Icons.refresh,
              onPressed: onRetryScan,
            ),
          ],
        ),
        _ => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const AppStatusBadge(
              label: 'SCANNING ACTIVE',
              tone: AppStatusTone.info,
            ),
            const SizedBox(height: AppSpacing.xs),
            const Text('Ready to Scan', style: AppTypography.titleMd),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Hold your device steady over the projector QR code from your instructor.',
              style: AppTypography.bodySm,
            ),
          ],
        ),
      },
    );
  }
}
