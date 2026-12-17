import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/services/location_service.dart';
import '../../authentication/models/auth_user.dart';
import '../../quiz/models/quiz.dart';
import '../../quiz/models/quiz_draft.dart';
import '../../teacher_classes/models/class_summary.dart';
import '../models/attendance_session.dart';
import '../repositories/attendance_repository.dart';

/// Route arguments opening Screen 05 (`StartSessionScreen`).
class StartSessionArgs {
  final ClassSummary classSummary;
  final AuthUser? teacher;

  const StartSessionArgs({
    required this.classSummary,
    this.teacher,
  });
}

/// ViewModel managing Feature 05 (Start Attendance Session) state and workflow.
class StartSessionViewModel extends ChangeNotifier {
  final AttendanceRepository _attendanceRepository;
  final LocationService _locationService;

  StartSessionViewModel(this._attendanceRepository, this._locationService);

  static const List<int> radiusOptionsMeters = <int>[15, 25, 50, 100];
  static const Duration defaultSessionDuration = Duration(seconds: 120);

  ClassSummary? _classSummary;
  AttendanceSessionMode _selectedMode =
      AttendanceSessionMode.locationRestrictedQuiz;
  int _selectedRadiusMeters = 25;
  QuizEditorResult? _savedQuizResult;
  LocationReading? _locationReading;
  bool _isLocating = false;
  LocationErrorType? _locationErrorType;
  String? _locationErrorMessage;
  bool _isStarting = false;
  String? _errorMessage;
  AttendanceSession? _startedSession;
  StreamSubscription<bool>? _serviceStatusSub;
  StreamSubscription<void>? _foregroundResumeSub;
  bool _isDisposed = false;
  int _locationRequestToken = 0;

  ClassSummary? get classSummary => _classSummary;
  AttendanceSessionMode get selectedMode => _selectedMode;
  int get selectedRadiusMeters => _selectedRadiusMeters;
  QuizEditorResult? get savedQuizResult => _savedQuizResult;
  bool get hasCompleteQuiz =>
      _savedQuizResult != null &&
      _savedQuizResult!.quiz.questionCount >= 1 &&
      _savedQuizResult!.questions.isNotEmpty;
  LocationReading? get locationReading => _locationReading;
  bool get isLocating => _isLocating;
  LocationErrorType? get locationErrorType => _locationErrorType;
  String? get locationErrorMessage => _locationErrorMessage;
  bool get isStarting => _isStarting;
  String? get errorMessage => _errorMessage;
  AttendanceSession? get startedSession => _startedSession;

  Duration get effectiveSessionDuration =>
      (_selectedMode == AttendanceSessionMode.locationRestrictedQuiz &&
          hasCompleteQuiz)
      ? Duration(seconds: _savedQuizResult!.quiz.timeLimitSeconds)
      : defaultSessionDuration;

  String get sessionDurationLabel {
    final int secs = effectiveSessionDuration.inSeconds;
    final int mins = secs ~/ 60;
    final int remSecs = secs % 60;
    final String mm = mins.toString().padLeft(2, '0');
    final String ss = remSecs.toString().padLeft(2, '0');
    return '$secs seconds ($mm:$ss)';
  }

  String get quizCardTitle =>
      _savedQuizResult?.quiz.title ??
      '${_classSummary?.courseCode ?? 'Class'} Quick Check';

  String get quizReadinessLabel => hasCompleteQuiz
      ? '${_savedQuizResult!.quiz.questionCount} question${_savedQuizResult!.quiz.questionCount == 1 ? '' : 's'} · ${formatQuizMarks(_savedQuizResult!.quiz.totalMarks)} pts ready'
      : 'No quiz configured · Tap Edit Quiz';

  bool get isLocationServiceDisabled =>
      _locationErrorType == LocationErrorType.serviceDisabled ||
      !_locationService.isServiceEnabled;

  String get gpsAccuracyStatusText {
    if (_isLocating) return 'Locating...';
    if (_locationReading != null) return _locationReading!.accuracyBadgeLabel;
    return switch (_locationErrorType) {
      LocationErrorType.serviceDisabled => 'Location Off',
      LocationErrorType.permissionDenied => 'Permission Denied',
      LocationErrorType.permissionDeniedForever => 'Permission Required',
      LocationErrorType.mockedLocation => 'Mock GPS Blocked',
      LocationErrorType.unavailable || null => 'GPS Unavailable',
    };
  }

  void _attachLocationMonitoring() {
    unawaited(_serviceStatusSub?.cancel());
    unawaited(_foregroundResumeSub?.cancel());
    _serviceStatusSub = _locationService.serviceStatusStream.listen((
      bool enabled,
    ) {
      if (_isDisposed || _classSummary == null) return;
      if (!enabled) {
        _applyServiceDisabledState(setActionError: false);
      } else {
        unawaited(captureTeacherLocation());
      }
    });
    _foregroundResumeSub = _locationService.onForegroundResume.listen((_) {
      if (_isDisposed || _classSummary == null) return;
      unawaited(_verifyLocationAccessOnResume());
    });
  }

  void _applyServiceDisabledState({required bool setActionError}) {
    _locationRequestToken++;
    _locationReading = null;
    _isLocating = false;
    _locationErrorType = LocationErrorType.serviceDisabled;
    _locationErrorMessage = LocationService.serviceDisabledMessage;
    _errorMessage = setActionError ? LocationService.serviceDisabledMessage : null;
    _safeNotify();
  }

  Future<void> _verifyLocationAccessOnResume() async {
    final LocationErrorType? accessError = await _locationService
        .checkAccessWithoutPrompt();
    if (_isDisposed || _classSummary == null) return;

    if (accessError != null) {
      _locationRequestToken++;
      _locationReading = null;
      _isLocating = false;
      _locationErrorType = accessError;
      _locationErrorMessage = LocationService.messageForError(accessError);
      _errorMessage = null;
      _safeNotify();
      return;
    }

    if (_locationReading == null || _locationErrorType != null) {
      await captureTeacherLocation();
    }
  }

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  Future<void> initialize(ClassSummary summary) async {
    final bool isDifferentClass = _classSummary?.id != summary.id;
    _classSummary = summary;
    if (isDifferentClass) {
      _selectedMode = AttendanceSessionMode.locationRestrictedQuiz;
      _selectedRadiusMeters = 25;
      _savedQuizResult = null;
      _locationReading = null;
      _startedSession = null;
    }
    _errorMessage = null;
    _locationErrorType = null;
    _locationErrorMessage = null;
    _attachLocationMonitoring();
    _safeNotify();
    await captureTeacherLocation();
  }

  void selectMode(AttendanceSessionMode mode) {
    if (_selectedMode == mode) return;
    _selectedMode = mode;
    _errorMessage = null;
    notifyListeners();
  }

  void selectRadius(int radiusMeters) {
    if (!radiusOptionsMeters.contains(radiusMeters)) return;
    if (_selectedRadiusMeters == radiusMeters) return;
    _selectedRadiusMeters = radiusMeters;
    _errorMessage = null;
    notifyListeners();
  }

  void applySavedQuiz(QuizEditorResult result) {
    _savedQuizResult = result;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> captureTeacherLocation() async {
    final int requestToken = ++_locationRequestToken;
    _isLocating = true;
    _locationErrorType = null;
    _locationErrorMessage = null;
    _safeNotify();

    try {
      final LocationReading reading = await _locationService.getCurrentLocation();
      if (_isDisposed || requestToken != _locationRequestToken) return;
      _locationReading = reading;
      if (_errorMessage == LocationService.serviceDisabledMessage) {
        _errorMessage = null;
      }
    } on LocationException catch (e) {
      if (_isDisposed || requestToken != _locationRequestToken) return;
      _locationReading = null;
      _locationErrorType = e.type;
      _locationErrorMessage = e.message;
    } catch (_) {
      if (_isDisposed || requestToken != _locationRequestToken) return;
      _locationReading = null;
      _locationErrorType = LocationErrorType.unavailable;
      _locationErrorMessage =
          'Unable to capture teacher GPS position. Try again.';
    } finally {
      if (!_isDisposed && requestToken == _locationRequestToken) {
        _isLocating = false;
        _safeNotify();
      }
    }
  }

  Future<void> openRecoverySettings() async {
    if (_locationErrorType == LocationErrorType.serviceDisabled) {
      await _locationService.openLocationSettings();
      await _verifyLocationAccessOnResume();
      return;
    }
    if (_locationErrorType == LocationErrorType.permissionDeniedForever) {
      await _locationService.openAppSettings();
      await _verifyLocationAccessOnResume();
      return;
    }
    await captureTeacherLocation();
  }

  Future<AttendanceSession?> startSession(AuthUser? currentTeacher) async {
    final ClassSummary? summary = _classSummary;
    if (summary == null) {
      _errorMessage = 'Class details are missing for this session.';
      _safeNotify();
      return null;
    }

    final bool gpsEnabled = await _locationService.isLocationServiceEnabled();
    if (_isDisposed) return null;
    if (!gpsEnabled) {
      _applyServiceDisabledState(setActionError: true);
      return null;
    }

    if (_selectedMode == AttendanceSessionMode.locationRestrictedQuiz &&
        !hasCompleteQuiz) {
      _errorMessage =
          'Create and save a quiz before starting a Mode 2 session.';
      _safeNotify();
      return null;
    }

    final LocationErrorType? accessError = await _locationService
        .checkAccessWithoutPrompt();
    if (_isDisposed) return null;
    if (accessError == LocationErrorType.serviceDisabled) {
      _applyServiceDisabledState(setActionError: true);
      return null;
    }

    if (_locationReading == null || accessError != null) {
      await captureTeacherLocation();
      if (_isDisposed) return null;
      if (_locationReading == null) {
        _errorMessage =
            _locationErrorMessage ??
            'Teacher GPS location is required before starting a session.';
        _safeNotify();
        return null;
      }
    }

    final bool stillEnabledBeforeWrite = await _locationService
        .isLocationServiceEnabled();
    if (_isDisposed) return null;
    if (!stillEnabledBeforeWrite) {
      _applyServiceDisabledState(setActionError: true);
      return null;
    }

    final AuthUser resolvedTeacher =
        currentTeacher ??
        AuthUser(
          uid: summary.teacherId,
          fullName: summary.teacherName,
          role: UserRole.teacher,
          academicId: summary.teacherAcademicId,
          email: '',
        );

    _isStarting = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final AttendanceSession created = await _attendanceRepository.startSession(
        classId: summary.id,
        teacher: resolvedTeacher,
        mode: _selectedMode,
        teacherLocation: _locationReading!.coordinates,
        allowedRadius: _selectedRadiusMeters.toDouble(),
        duration: effectiveSessionDuration,
        quizId: _selectedMode == AttendanceSessionMode.locationRestrictedQuiz
            ? _savedQuizResult!.quiz.quizId
            : null,
      );
      _startedSession = created;
      _isStarting = false;
      _safeNotify();
      return created;
    } catch (_) {
      _errorMessage =
          'Unable to start attendance session. Verify connection and permissions.';
      _isStarting = false;
      _safeNotify();
      return null;
    }
  }

  void stopLocationMonitoring() {
    _locationRequestToken++;
    unawaited(_serviceStatusSub?.cancel());
    _serviceStatusSub = null;
    unawaited(_foregroundResumeSub?.cancel());
    _foregroundResumeSub = null;
  }

  void clear({bool notify = true}) {
    stopLocationMonitoring();
    _classSummary = null;
    _savedQuizResult = null;
    _locationReading = null;
    _startedSession = null;
    _errorMessage = null;
    _locationErrorType = null;
    _locationErrorMessage = null;
    _isLocating = false;
    _isStarting = false;
    if (notify) {
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    stopLocationMonitoring();
    super.dispose();
  }
}
