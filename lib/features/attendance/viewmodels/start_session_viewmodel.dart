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
    notifyListeners();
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
    _isLocating = true;
    _locationErrorType = null;
    _locationErrorMessage = null;
    notifyListeners();

    try {
      _locationReading = await _locationService.getCurrentLocation();
    } on LocationException catch (e) {
      _locationReading = null;
      _locationErrorType = e.type;
      _locationErrorMessage = e.message;
    } catch (_) {
      _locationReading = null;
      _locationErrorType = LocationErrorType.unavailable;
      _locationErrorMessage =
          'Unable to capture teacher GPS position. Try again.';
    } finally {
      _isLocating = false;
      notifyListeners();
    }
  }

  Future<void> openRecoverySettings() async {
    if (_locationErrorType == LocationErrorType.serviceDisabled) {
      await _locationService.openLocationSettings();
      return;
    }
    if (_locationErrorType == LocationErrorType.permissionDeniedForever) {
      await _locationService.openAppSettings();
      return;
    }
    await captureTeacherLocation();
  }

  Future<AttendanceSession?> startSession(AuthUser? currentTeacher) async {
    final ClassSummary? summary = _classSummary;
    if (summary == null) {
      _errorMessage = 'Class details are missing for this session.';
      notifyListeners();
      return null;
    }

    if (_selectedMode == AttendanceSessionMode.locationRestrictedQuiz &&
        !hasCompleteQuiz) {
      _errorMessage =
          'Create and save a quiz before starting a Mode 2 session.';
      notifyListeners();
      return null;
    }

    if (_locationReading == null) {
      await captureTeacherLocation();
      if (_locationReading == null) {
        _errorMessage =
            _locationErrorMessage ??
            'Teacher GPS location is required before starting a session.';
        notifyListeners();
        return null;
      }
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
    notifyListeners();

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
      notifyListeners();
      return created;
    } catch (_) {
      _errorMessage =
          'Unable to start attendance session. Verify connection and permissions.';
      _isStarting = false;
      notifyListeners();
      return null;
    }
  }

  void clear() {
    _classSummary = null;
    _savedQuizResult = null;
    _locationReading = null;
    _startedSession = null;
    _errorMessage = null;
    _locationErrorType = null;
    _locationErrorMessage = null;
    _isLocating = false;
    _isStarting = false;
    notifyListeners();
  }
}
