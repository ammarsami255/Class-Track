import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../models/system_error_case.dart';
import '../viewmodels/error_edge_case_viewmodel.dart';
import 'error_edge_case_view.dart';

/// Feature 13 — Standardized Error & Edge Cases Screen (`13_error_edge_cases/code.html`).
class ErrorEdgeCaseScreen extends StatefulWidget {
  final ErrorEdgeCaseArgs args;

  const ErrorEdgeCaseScreen({
    super.key,
    this.args = const ErrorEdgeCaseArgs(),
  });

  @override
  State<ErrorEdgeCaseScreen> createState() => _ErrorEdgeCaseScreenState();
}

class _ErrorEdgeCaseScreenState extends State<ErrorEdgeCaseScreen> {
  ErrorEdgeCaseViewModel? _viewModel;
  bool _poppedOnRecovery = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ErrorEdgeCaseViewModel vm = context.read<ErrorEdgeCaseViewModel>();
      _viewModel = vm;
      vm.addListener(_handleAutoRecovery);
      vm.initialize(widget.args);
    });
  }

  void _handleAutoRecovery() {
    if (!mounted || _viewModel == null || _poppedOnRecovery) return;
    if (!widget.args.showStateSelector &&
        _viewModel!.resolved &&
        (_viewModel!.selectedCase == SystemErrorCase.gpsOff ||
            _viewModel!.selectedCase == SystemErrorCase.gpsDenied ||
            _viewModel!.selectedCase == SystemErrorCase.gpsPermanent)) {
      _poppedOnRecovery = true;
      Navigator.of(context).pop(true);
    }
  }

  @override
  void dispose() {
    _viewModel?.removeListener(_handleAutoRecovery);
    _viewModel?.stopMonitoring();
    super.dispose();
  }

  Future<void> _handlePrimary(ErrorEdgeCaseViewModel viewModel) async {
    final bool shouldExit = await viewModel.performPrimaryAction(
      onRetry: widget.args.onRetry,
    );
    if (!mounted) return;
    if (shouldExit) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ErrorEdgeCaseViewModel viewModel =
        context.watch<ErrorEdgeCaseViewModel>();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: ErrorEdgeCaseView(
          errorCase: viewModel.selectedCase,
          courseCode: viewModel.courseCode ?? widget.args.courseCode,
          customTitle: widget.args.customTitle,
          customDescription: widget.args.customDescription,
          showStateSelector: widget.args.showStateSelector,
          onCaseSelected: viewModel.selectCase,
          isProcessing: viewModel.isProcessing,
          onPrimaryPressed: () => _handlePrimary(viewModel),
          onReturnToClassesPressed: () => Navigator.of(context).pop(false),
        ),
      ),
    );
  }
}
