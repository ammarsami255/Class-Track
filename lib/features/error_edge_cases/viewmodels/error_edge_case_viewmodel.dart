import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/services/device_permissions_service.dart';
import '../../../core/services/location_service.dart';
import '../../profile_identity/models/device_permission_item.dart';
import '../models/system_error_case.dart';

/// Arguments opening standalone Feature 13 ([ErrorEdgeCaseScreen]).
class ErrorEdgeCaseArgs {
  final SystemErrorCase initialCase;
  final String? courseCode;
  final bool showStateSelector;
  final String? customTitle;
  final String? customDescription;
  final Future<void> Function()? onRetry;

  const ErrorEdgeCaseArgs({
    this.initialCase = SystemErrorCase.gpsOff,
    this.courseCode,
    this.showStateSelector = false,
    this.customTitle,
    this.customDescription,
    this.onRetry,
  });
}

/// ViewModel powering Feature 13 (`13_error_edge_cases/code.html`), coordinating
/// OS permission/location recovery via constructor-injected services.
class ErrorEdgeCaseViewModel extends ChangeNotifier {
  final LocationService _locationService;
  final DevicePermissionsService _permissionsService;

  ErrorEdgeCaseViewModel(this._locationService, this._permissionsService);

  SystemErrorCase _selectedCase = SystemErrorCase.gpsOff;
  String? _courseCode;
  bool _isProcessing = false;
  bool _resolved = false;
  bool _showStateSelector = false;
  bool _isDisposed = false;
  StreamSubscription<bool>? _serviceStatusSub;
  StreamSubscription<void>? _foregroundResumeSub;

  SystemErrorCase get selectedCase => _selectedCase;
  String? get courseCode => _courseCode;
  bool get isProcessing => _isProcessing;
  bool get resolved => _resolved;

  void initialize(ErrorEdgeCaseArgs args) {
    unawaited(_cancelLocationMonitoring());
    _selectedCase = args.initialCase;
    _courseCode = args.courseCode;
    _isProcessing = false;
    _resolved = false;
    _showStateSelector = args.showStateSelector;

    if (!_showStateSelector && _isLocationRelatedCase(_selectedCase)) {
      _attachLocationMonitoring();
    }
    notifyListeners();
  }

  bool _isLocationRelatedCase(SystemErrorCase errorCase) {
    return errorCase == SystemErrorCase.gpsOff ||
        errorCase == SystemErrorCase.gpsDenied ||
        errorCase == SystemErrorCase.gpsPermanent;
  }

  void _attachLocationMonitoring() {
    _serviceStatusSub = _locationService.serviceStatusStream.listen((
      bool enabled,
    ) {
      if (_isDisposed || _showStateSelector) return;
      if (!enabled && _isLocationRelatedCase(_selectedCase)) {
        _selectedCase = SystemErrorCase.gpsOff;
        _resolved = false;
        notifyListeners();
      } else if (enabled && _isLocationRelatedCase(_selectedCase)) {
        unawaited(_recheckLocationRecovery());
      }
    });

    _foregroundResumeSub = _locationService.onForegroundResume.listen((_) {
      if (_isDisposed ||
          _showStateSelector ||
          !_isLocationRelatedCase(_selectedCase)) {
        return;
      }
      unawaited(_recheckLocationRecovery());
    });
  }

  Future<void> _recheckLocationRecovery() async {
    final LocationErrorType? accessError = await _locationService
        .checkAccessWithoutPrompt();
    if (_isDisposed || _showStateSelector) return;

    if (accessError == null) {
      _resolved = true;
      notifyListeners();
      return;
    }

    final SystemErrorCase mapped = SystemErrorCase.fromLocationError(
      accessError,
    );
    if (mapped != _selectedCase || _resolved) {
      _selectedCase = mapped;
      _resolved = false;
      notifyListeners();
    }
  }

  Future<void> _cancelLocationMonitoring() async {
    final StreamSubscription<bool>? serviceSub = _serviceStatusSub;
    final StreamSubscription<void>? resumeSub = _foregroundResumeSub;
    _serviceStatusSub = null;
    _foregroundResumeSub = null;
    await Future.wait(<Future<void>>[
      if (serviceSub != null) serviceSub.cancel(),
      if (resumeSub != null) resumeSub.cancel(),
    ]);
  }

  void selectCase(SystemErrorCase nextCase) {
    if (_selectedCase == nextCase) return;
    _selectedCase = nextCase;
    _resolved = false;
    notifyListeners();
  }

  /// Executes the primary OS recovery action corresponding to [selectedCase].
  /// Returns `true` if a caller should navigate back/exit (e.g. `sessionExpired`).
  Future<bool> performPrimaryAction({
    Future<void> Function()? onRetry,
  }) async {
    _isProcessing = true;
    notifyListeners();

    try {
      switch (_selectedCase) {
        case SystemErrorCase.gpsOff:
          await _locationService.openLocationSettings();
          _resolved = false;
          return false;
        case SystemErrorCase.gpsDenied:
          if (!await _locationService.isLocationServiceEnabled()) {
            _selectedCase = SystemErrorCase.gpsOff;
            _resolved = false;
            return false;
          }
          final DevicePermissionItem item = await _permissionsService
              .requestPermission(DevicePermissionType.location);
          _resolved = item.status == DevicePermissionStatus.granted;
          return _resolved;
        case SystemErrorCase.gpsPermanent:
        case SystemErrorCase.cameraDenied:
          await _locationService.openAppSettings();
          _resolved = false;
          return false;
        case SystemErrorCase.noInternet:
          if (onRetry != null) {
            await onRetry();
          }
          _resolved = true;
          return false;
        case SystemErrorCase.sessionExpired:
          return true;
      }
    } finally {
      _isProcessing = false;
      if (!_isDisposed) {
        notifyListeners();
      }
    }
  }

  void stopMonitoring() {
    unawaited(_cancelLocationMonitoring());
  }

  @override
  void dispose() {
    _isDisposed = true;
    unawaited(_serviceStatusSub?.cancel());
    _serviceStatusSub = null;
    unawaited(_foregroundResumeSub?.cancel());
    _foregroundResumeSub = null;
    super.dispose();
  }
}
