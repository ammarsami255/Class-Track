import 'package:flutter/foundation.dart';

import '../../../core/services/device_permissions_service.dart';
import '../../authentication/models/auth_user.dart';
import '../../class_details/models/enrolled_student.dart';
import '../../class_details/repositories/enrollment_repository.dart';
import '../../profile_identity/models/device_permission_item.dart';
import '../../teacher_classes/models/class_summary.dart';
import '../../teacher_classes/repositories/class_repository.dart';

/// Arguments opening Feature 09 (`QrCodeScannerScreen`).
class QrScannerArgs {
  final AuthUser student;

  const QrScannerArgs({required this.student});
}

enum QrScanStage {
  checkingPermission,
  permissionDenied,
  scanning,
  resolving,
  detected,
  joining,
  error,
}

/// ViewModel powering Feature 09 — On-device ML Kit QR Code Scanner (`09_qr_code_scanner`).
class QrScannerViewModel extends ChangeNotifier {
  final ClassRepository _classRepository;
  final EnrollmentRepository _enrollmentRepository;
  final DevicePermissionsService _permissionsService;

  QrScannerViewModel(
    this._classRepository,
    this._enrollmentRepository,
    this._permissionsService,
  );

  QrScannerArgs? _args;
  QrScanStage _stage = QrScanStage.checkingPermission;
  bool _torchEnabled = false;
  String? _detectedCode;
  ClassSummary? _detectedClass;
  String? _errorMessage;

  QrScanStage get stage => _stage;
  bool get torchEnabled => _torchEnabled;
  String? get detectedCode => _detectedCode;
  ClassSummary? get detectedClass => _detectedClass;
  String? get errorMessage => _errorMessage;

  String get statusLabel => switch (_stage) {
    QrScanStage.checkingPermission => 'Checking camera access...',
    QrScanStage.permissionDenied => 'Camera access is required',
    QrScanStage.scanning => 'Point camera at class QR code',
    QrScanStage.resolving => 'Verifying class join code...',
    QrScanStage.detected => 'Valid class QR code detected',
    QrScanStage.joining => 'Enrolling in class...',
    QrScanStage.error => _errorMessage ?? 'Unable to verify QR code',
  };

  /// Parses raw barcode content (supports plain `CT-XXXX` or invite/URL payloads).
  static String extractJoinCode(String rawPayload) {
    final String trimmed = rawPayload.trim().toUpperCase();
    if (trimmed.isEmpty) return '';
    final RegExp codePattern = RegExp(r'\bCT-[A-Z0-9]{4,8}\b');
    final RegExpMatch? match = codePattern.firstMatch(trimmed);
    if (match != null) {
      return match.group(0)!;
    }
    return trimmed;
  }

  Future<void> initialize(QrScannerArgs args) async {
    _args = args;
    _torchEnabled = false;
    _detectedCode = null;
    _detectedClass = null;
    _errorMessage = null;
    await checkOrRequestPermission(autoRequest: true);
  }

  Future<void> checkOrRequestPermission({bool autoRequest = false}) async {
    _stage = QrScanStage.checkingPermission;
    _errorMessage = null;
    notifyListeners();

    try {
      final List<DevicePermissionItem> perms =
          await _permissionsService.getPermissions();
      DevicePermissionItem? cameraItem;
      for (final DevicePermissionItem item in perms) {
        if (item.type == DevicePermissionType.camera) {
          cameraItem = item;
          break;
        }
      }

      if (cameraItem?.status == DevicePermissionStatus.granted) {
        _stage = QrScanStage.scanning;
        notifyListeners();
        return;
      }

      if (autoRequest) {
        final DevicePermissionItem requested =
            await _permissionsService.requestPermission(
          DevicePermissionType.camera,
        );
        if (requested.status == DevicePermissionStatus.granted) {
          _stage = QrScanStage.scanning;
          notifyListeners();
          return;
        }
      }

      _stage = QrScanStage.permissionDenied;
      _errorMessage = 'Camera permission denied. Enable Camera access to scan QR codes.';
      notifyListeners();
    } catch (_) {
      _stage = QrScanStage.permissionDenied;
      _errorMessage = 'Unable to access camera permissions.';
      notifyListeners();
    }
  }

  Future<void> openCameraSettings() async {
    await _permissionsService.openSettings();
    await checkOrRequestPermission(autoRequest: false);
  }

  void markCameraHardwareError(String message) {
    _stage = QrScanStage.permissionDenied;
    _errorMessage = message;
    notifyListeners();
  }

  void setTorchEnabled(bool enabled) {
    if (_torchEnabled == enabled) return;
    _torchEnabled = enabled;
    notifyListeners();
  }

  Future<void> handleBarcodeValue(String rawValue) async {
    if (_stage == QrScanStage.resolving ||
        _stage == QrScanStage.joining ||
        _stage == QrScanStage.detected) {
      return;
    }

    final String code = extractJoinCode(rawValue);
    if (code.isEmpty) return;
    if (code == _detectedCode && _stage == QrScanStage.error) return;

    _detectedCode = code;
    _detectedClass = null;
    _errorMessage = null;
    _stage = QrScanStage.resolving;
    notifyListeners();

    try {
      final ClassSummary? found = await _classRepository.findClassByJoinCode(code);
      if (found == null) {
        _stage = QrScanStage.error;
        _errorMessage = 'No active class found for QR code $code.';
      } else {
        _detectedClass = found;
        _stage = QrScanStage.detected;
      }
    } catch (_) {
      _stage = QrScanStage.error;
      _errorMessage = 'Unable to verify QR code right now. Try again.';
    }
    notifyListeners();
  }

  Future<EnrolledStudent?> confirmJoinClass() async {
    final AuthUser? student = _args?.student;
    final String? code = _detectedCode;
    if (student == null || code == null || _detectedClass == null) {
      return null;
    }
    if (_stage == QrScanStage.joining) return null;

    _stage = QrScanStage.joining;
    _errorMessage = null;
    notifyListeners();

    try {
      final EnrolledStudent enrolled = await _enrollmentRepository
          .joinClassByCode(student: student, joinCode: code);
      return enrolled;
    } on StateError catch (e) {
      _errorMessage = e.message;
      _stage = QrScanStage.error;
      notifyListeners();
      return null;
    } on ArgumentError catch (e) {
      _errorMessage = e.message?.toString() ?? 'Invalid QR join code.';
      _stage = QrScanStage.error;
      notifyListeners();
      return null;
    } catch (_) {
      _errorMessage = 'Could not enroll in class right now.';
      _stage = QrScanStage.error;
      notifyListeners();
      return null;
    }
  }

  void resetScan() {
    _detectedCode = null;
    _detectedClass = null;
    _errorMessage = null;
    _stage = QrScanStage.scanning;
    notifyListeners();
  }

  void clear({bool notify = true}) {
    _args = null;
    _stage = QrScanStage.checkingPermission;
    _torchEnabled = false;
    _detectedCode = null;
    _detectedClass = null;
    _errorMessage = null;
    if (notify) {
      notifyListeners();
    }
  }
}
