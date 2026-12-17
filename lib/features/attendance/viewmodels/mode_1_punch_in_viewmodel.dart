import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/services/location_service.dart';
import '../../authentication/models/auth_user.dart';
import '../../teacher_classes/models/class_summary.dart';
import '../models/attendance_record.dart';
import '../models/attendance_session.dart';
import '../repositories/attendance_repository.dart';

/// Arguments opening Feature 10 (`Mode1LocationPunchInScreen`).
class Mode1PunchInArgs {
  final ClassSummary classSummary;
  final AttendanceSession? session;
  final String? sessionId;
  final AuthUser student;

  const Mode1PunchInArgs({
    required this.classSummary,
    this.session,
    this.sessionId,
    required this.student,
  });
}

enum PunchInUiState {
  loading,
  ready,
  submitting,
  accepted,
  rejected,
  expired,
  alreadyRecorded,
}

/// ViewModel powering Feature 10 — Mode 1 Location Punch-In (`10_mode_1_location_punch_in`).
class Mode1PunchInViewModel extends ChangeNotifier {
  final AttendanceRepository _attendanceRepository;
  final LocationService _locationService;

  Mode1PunchInViewModel(this._attendanceRepository, this._locationService);

  /// Boundary-inclusive radius validation helper (`distance <= radius`).
  static bool isWithinRadius(double distanceMeters, double allowedRadiusMeters) {
    if (distanceMeters.isNaN || allowedRadiusMeters.isNaN) return false;
    if (distanceMeters < 0 || allowedRadiusMeters <= 0) return false;
    return distanceMeters <= allowedRadiusMeters;
  }

  Mode1PunchInArgs? _args;
  AttendanceSession? _session;
  AttendanceRecord? _recordedAttendance;
  PunchInUiState _uiState = PunchInUiState.loading;
  LocationReading? _lastReading;
  double? _distanceMeters;
  LocationErrorType? _locationErrorType;
  String? _errorMessage;
  int _totalDurationSeconds = 120;
  int _remainingSeconds = 0;

  Timer? _countdownTimer;
  StreamSubscription<AttendanceSession?>? _sessionSub;
  StreamSubscription<bool>? _serviceStatusSub;
  StreamSubscription<void>? _foregroundResumeSub;
  bool _isDisposed = false;
  int _locationRequestToken = 0;

  ClassSummary? get classSummary => _args?.classSummary;
  AuthUser? get student => _args?.student;
  AttendanceSession? get session => _session;
  AttendanceRecord? get recordedAttendance => _recordedAttendance;
  PunchInUiState get uiState => _uiState;
  double? get distanceMeters => _distanceMeters;
  double? get gpsAccuracyMeters => _lastReading?.accuracyMeters;
  LocationErrorType? get locationErrorType => _locationErrorType;
  bool get isLocationServiceDisabled =>
      _locationErrorType == LocationErrorType.serviceDisabled ||
      !_locationService.isServiceEnabled;
  String? get errorMessage => _errorMessage;
  int get remainingSeconds => _remainingSeconds;
  int get totalDurationSeconds =>
      _totalDurationSeconds <= 0 ? 120 : _totalDurationSeconds;

  double get remainingProgress {
    if (_uiState == PunchInUiState.expired || _remainingSeconds <= 0) {
      return 0.0;
    }
    return (_remainingSeconds / totalDurationSeconds).clamp(0.0, 1.0);
  }

  String get formattedRemainingTime {
    final int safe = _remainingSeconds < 0 ? 0 : _remainingSeconds;
    final int mins = safe ~/ 60;
    final int secs = safe % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  bool get isDistanceWithinRadius {
    if (_session == null || _distanceMeters == null) return false;
    return isWithinRadius(_distanceMeters!, _session!.allowedRadius);
  }

  String get distanceDisplayText {
    if (_distanceMeters != null) {
      return '${_distanceMeters!.round()}m away';
    }
    if (_locationErrorType != null) {
      return 'Unavailable';
    }
    return 'Locating...';
  }

  String get allowedRadiusDisplayText =>
      _session != null ? '${_session!.allowedRadius.round()}m' : '--';

  String get accuracyDisplayText =>
      _lastReading != null ? '±${_lastReading!.accuracyMeters.round()}m' : '--';

  String get buttonLabel => switch (_uiState) {
    PunchInUiState.loading => 'LOADING...',
    PunchInUiState.ready => 'PUNCH IN',
    PunchInUiState.submitting => 'RECORDING...',
    PunchInUiState.accepted => 'ACCEPTED · PRESENT',
    PunchInUiState.rejected => 'OUTSIDE ALLOWED AREA',
    PunchInUiState.expired => 'SESSION EXPIRED',
    PunchInUiState.alreadyRecorded => 'ALREADY RECORDED',
  };

  bool get isSessionPillActive =>
      _session != null &&
      _session!.status == AttendanceSessionStatus.active &&
      _remainingSeconds > 0 &&
      _uiState != PunchInUiState.expired;

  String get sessionPillLabel =>
      isSessionPillActive ? 'ACTIVE' : 'EXPIRED';

  String? get recoveryActionLabel => switch (_locationErrorType) {
    LocationErrorType.serviceDisabled => 'Enable GPS',
    LocationErrorType.permissionDenied => 'Allow Location',
    LocationErrorType.permissionDeniedForever => 'Open App Settings',
    LocationErrorType.mockedLocation || LocationErrorType.unavailable => 'Retry GPS',
    null => null,
  };

  Future<void> initialize(Mode1PunchInArgs args) async {
    await _cancelSubscriptions();
    _args = args;
    _session = args.session;
    _recordedAttendance = null;
    _lastReading = null;
    _distanceMeters = null;
    _locationErrorType = null;
    _errorMessage = null;
    _uiState = PunchInUiState.loading;
    notifyListeners();

    final String? sessionId =
        args.session?.sessionId ?? args.sessionId ?? args.classSummary.activeSessionId;
    if (sessionId == null || sessionId.isEmpty) {
      _uiState = PunchInUiState.expired;
      _errorMessage = 'No active attendance session found for this class.';
      notifyListeners();
      return;
    }

    try {
      final AttendanceSession? resolved =
          _session ?? await _attendanceRepository.getSession(sessionId);
      if (resolved == null) {
        _uiState = PunchInUiState.expired;
        _errorMessage = 'Attendance session not found.';
        notifyListeners();
        return;
      }

      _session = resolved;
      _syncTiming(resolved);

      final AttendanceRecord? existing = await _attendanceRepository
          .getStudentSessionRecord(
            sessionId: resolved.sessionId,
            studentId: args.student.uid,
          );
      if (existing != null) {
        _recordedAttendance = existing;
        _distanceMeters = existing.distance;
        _uiState = PunchInUiState.alreadyRecorded;
        notifyListeners();
      } else if (resolved.status != AttendanceSessionStatus.active ||
          _remainingSeconds <= 0) {
        _uiState = PunchInUiState.expired;
        notifyListeners();
      } else {
        _uiState = PunchInUiState.ready;
        _startCountdownTimer();
        notifyListeners();
      }

      _sessionSub = _attendanceRepository
          .watchSession(resolved.sessionId)
          .listen((AttendanceSession? updated) {
            if (updated == null) return;
            _session = updated;
            _syncTiming(updated);
            if (_recordedAttendance == null &&
                (updated.status != AttendanceSessionStatus.active ||
                    _remainingSeconds <= 0) &&
                _uiState != PunchInUiState.accepted) {
              _uiState = PunchInUiState.expired;
              _countdownTimer?.cancel();
              _countdownTimer = null;
            }
            notifyListeners();
          });

      await refreshLocation();
      _attachLocationMonitoring();
    } catch (_) {
      _uiState = PunchInUiState.expired;
      _errorMessage = 'Unable to load attendance session.';
      _safeNotify();
    }
  }

  void _attachLocationMonitoring() {
    unawaited(_serviceStatusSub?.cancel());
    unawaited(_foregroundResumeSub?.cancel());
    _serviceStatusSub = _locationService.serviceStatusStream.listen((
      bool enabled,
    ) {
      if (_isDisposed || _session == null) return;
      if (_uiState == PunchInUiState.alreadyRecorded ||
          _uiState == PunchInUiState.accepted ||
          _uiState == PunchInUiState.expired) {
        return;
      }
      if (!enabled) {
        _applyServiceDisabledState();
      } else {
        unawaited(refreshLocation());
      }
    });
    _foregroundResumeSub = _locationService.onForegroundResume.listen((_) {
      if (_isDisposed || _session == null) return;
      if (_uiState == PunchInUiState.alreadyRecorded ||
          _uiState == PunchInUiState.accepted ||
          _uiState == PunchInUiState.expired) {
        return;
      }
      unawaited(_verifyLocationAccessOnResume());
    });
  }

  void _applyServiceDisabledState() {
    _locationRequestToken++;
    _lastReading = null;
    _distanceMeters = null;
    _locationErrorType = LocationErrorType.serviceDisabled;
    _errorMessage = LocationService.serviceDisabledMessage;
    if (_uiState == PunchInUiState.submitting) {
      _uiState = _remainingSeconds > 0
          ? PunchInUiState.ready
          : PunchInUiState.expired;
    }
    _safeNotify();
  }

  Future<void> _verifyLocationAccessOnResume() async {
    final LocationErrorType? accessError = await _locationService
        .checkAccessWithoutPrompt();
    if (_isDisposed || _session == null) return;
    if (_uiState == PunchInUiState.alreadyRecorded ||
        _uiState == PunchInUiState.accepted ||
        _uiState == PunchInUiState.expired) {
      return;
    }

    if (accessError != null) {
      _locationRequestToken++;
      _lastReading = null;
      _distanceMeters = null;
      _locationErrorType = accessError;
      _errorMessage = LocationService.messageForError(accessError);
      _safeNotify();
      return;
    }

    if (_lastReading == null || _locationErrorType != null) {
      await refreshLocation();
    }
  }

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  Future<void> refreshLocation() async {
    final AttendanceSession? current = _session;
    if (current == null) return;

    final int requestToken = ++_locationRequestToken;
    _locationErrorType = null;
    if (_uiState != PunchInUiState.rejected) {
      _errorMessage = null;
    }
    try {
      final LocationReading reading = await _locationService.getCurrentLocation();
      if (_isDisposed || requestToken != _locationRequestToken) return;
      _lastReading = reading;
      _distanceMeters = current.teacherLocation.distanceMetersTo(
        reading.coordinates,
      );
    } on LocationException catch (e) {
      if (_isDisposed || requestToken != _locationRequestToken) return;
      _lastReading = null;
      _distanceMeters = null;
      _locationErrorType = e.type;
      _errorMessage = e.message;
    } catch (_) {
      if (_isDisposed || requestToken != _locationRequestToken) return;
      _lastReading = null;
      _distanceMeters = null;
      _locationErrorType = LocationErrorType.unavailable;
      _errorMessage = 'Unable to read device GPS coordinates.';
    }
    _safeNotify();
  }

  Future<void> openRecoverySettings() async {
    switch (_locationErrorType) {
      case LocationErrorType.serviceDisabled:
        await _locationService.openLocationSettings();
        await _verifyLocationAccessOnResume();
        return;
      case LocationErrorType.permissionDeniedForever:
        await _locationService.openAppSettings();
        await _verifyLocationAccessOnResume();
        return;
      case LocationErrorType.permissionDenied:
      case LocationErrorType.mockedLocation:
      case LocationErrorType.unavailable:
      case null:
        break;
    }
    await refreshLocation();
  }

  Future<AttendanceRecord?> punchIn() async {
    final AttendanceSession? current = _session;
    final AuthUser? student = _args?.student;
    if (current == null || student == null) return null;

    if (_uiState == PunchInUiState.accepted ||
        _uiState == PunchInUiState.alreadyRecorded ||
        _uiState == PunchInUiState.submitting) {
      return _recordedAttendance;
    }

    if (current.status != AttendanceSessionStatus.active ||
        _remainingSeconds <= 0) {
      _uiState = PunchInUiState.expired;
      _errorMessage = 'Session expired. Attendance window has closed.';
      _safeNotify();
      return null;
    }

    final bool gpsEnabled = await _locationService.isLocationServiceEnabled();
    if (_isDisposed) return null;
    if (!gpsEnabled) {
      _applyServiceDisabledState();
      return null;
    }

    _uiState = PunchInUiState.submitting;
    _errorMessage = null;
    _locationErrorType = null;
    _safeNotify();

    try {
      final int requestToken = ++_locationRequestToken;
      final LocationReading reading = await _locationService.getCurrentLocation();
      if (_isDisposed) return null;
      final bool stillEnabled = await _locationService
          .isLocationServiceEnabled();
      if (_isDisposed) return null;
      if (!stillEnabled || requestToken != _locationRequestToken) {
        _applyServiceDisabledState();
        return null;
      }

      _lastReading = reading;
      _distanceMeters = current.teacherLocation.distanceMetersTo(
        reading.coordinates,
      );

      final AttendanceRecord record = await _attendanceRepository
          .submitAttendanceRecord(
            session: current,
            student: student,
            studentLocation: reading.coordinates,
          );
      if (_isDisposed) return null;
      _recordedAttendance = record;
      _distanceMeters = record.distance;

      if (record.status == AttendanceRecordStatus.present) {
        _uiState = PunchInUiState.accepted;
        _errorMessage = null;
      } else {
        _uiState = PunchInUiState.rejected;
        _errorMessage =
            'Outside allowed area (${record.distance.round()}m / ${current.allowedRadius.round()}m).';
      }
      _safeNotify();
      return record;
    } on LocationException catch (e) {
      if (_isDisposed) return null;
      _lastReading = null;
      _distanceMeters = null;
      _locationErrorType = e.type;
      _errorMessage = e.message;
      _uiState = _remainingSeconds > 0
          ? PunchInUiState.ready
          : PunchInUiState.expired;
      _safeNotify();
      return null;
    } on StateError catch (e) {
      if (_isDisposed) return null;
      final String msg = e.message.toLowerCase();
      if (msg.contains('duplicate') || msg.contains('already')) {
        _uiState = PunchInUiState.alreadyRecorded;
        _errorMessage = 'Your attendance was already recorded for this session.';
      } else {
        _uiState = PunchInUiState.rejected;
        _errorMessage = e.message;
      }
      _safeNotify();
      return null;
    } catch (_) {
      if (_isDisposed) return null;
      _uiState = _remainingSeconds > 0
          ? PunchInUiState.ready
          : PunchInUiState.expired;
      _errorMessage =
          'Could not submit punch-in right now. Check connection and try again.';
      _safeNotify();
      return null;
    }
  }

  void _syncTiming(AttendanceSession session) {
    final int configuredSpan = session.expiryTime
        .difference(session.startTime)
        .inSeconds;
    _totalDurationSeconds = configuredSpan >= 30 ? configuredSpan : 120;

    if (session.status != AttendanceSessionStatus.active) {
      _remainingSeconds = 0;
      return;
    }
    final int wallMs = session.expiryTime
        .difference(DateTime.now())
        .inMilliseconds;
    _remainingSeconds = wallMs <= 0 ? 0 : (wallMs + 999) ~/ 1000;
  }

  void _startCountdownTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final AttendanceSession? current = _session;
      if (current == null || current.status != AttendanceSessionStatus.active) {
        _countdownTimer?.cancel();
        return;
      }
      if (_remainingSeconds <= 0) {
        _countdownTimer?.cancel();
        if (_recordedAttendance == null &&
            _uiState != PunchInUiState.accepted) {
          _uiState = PunchInUiState.expired;
          notifyListeners();
        }
        return;
      }

      int nextSeconds = _remainingSeconds - 1;
      final int wallMs = current.expiryTime
          .difference(DateTime.now())
          .inMilliseconds;
      final int wallSeconds = wallMs <= 0 ? 0 : (wallMs + 999) ~/ 1000;
      nextSeconds = math.min(nextSeconds, wallSeconds);
      _remainingSeconds = nextSeconds < 0 ? 0 : nextSeconds;

      if (_remainingSeconds <= 0 &&
          _recordedAttendance == null &&
          _uiState != PunchInUiState.accepted) {
        _uiState = PunchInUiState.expired;
        _countdownTimer?.cancel();
      }
      notifyListeners();
    });
  }

  Future<void> _cancelSubscriptions() async {
    _locationRequestToken++;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    final StreamSubscription<AttendanceSession?>? sessionSub = _sessionSub;
    final StreamSubscription<bool>? serviceSub = _serviceStatusSub;
    final StreamSubscription<void>? resumeSub = _foregroundResumeSub;
    _sessionSub = null;
    _serviceStatusSub = null;
    _foregroundResumeSub = null;
    await Future.wait(<Future<void>>[
      if (sessionSub != null) sessionSub.cancel(),
      if (serviceSub != null) serviceSub.cancel(),
      if (resumeSub != null) resumeSub.cancel(),
    ]);
  }

  void clear({bool notify = true}) {
    unawaited(_cancelSubscriptions());
    _args = null;
    _session = null;
    _recordedAttendance = null;
    _lastReading = null;
    _distanceMeters = null;
    _locationErrorType = null;
    _errorMessage = null;
    _uiState = PunchInUiState.loading;
    _remainingSeconds = 0;
    if (notify) {
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    unawaited(_sessionSub?.cancel());
    _sessionSub = null;
    unawaited(_serviceStatusSub?.cancel());
    _serviceStatusSub = null;
    unawaited(_foregroundResumeSub?.cancel());
    _foregroundResumeSub = null;
    super.dispose();
  }
}
