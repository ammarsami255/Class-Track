import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../attendance/models/attendance_session.dart';
import '../../attendance/repositories/attendance_repository.dart';
import '../../authentication/models/auth_user.dart';
import '../../class_details/models/enrolled_student.dart';
import '../../class_details/repositories/enrollment_repository.dart';
import '../../teacher_classes/models/class_summary.dart';
import '../../teacher_classes/repositories/class_repository.dart';
import '../models/student_enrolled_class.dart';

/// ViewModel managing Screen 08 (Student Classes Home) live enrollments, active sessions, and class joining.
class StudentClassesViewModel extends ChangeNotifier {
  final EnrollmentRepository _enrollmentRepository;
  final ClassRepository _classRepository;
  final AttendanceRepository _attendanceRepository;

  StudentClassesViewModel(
    this._enrollmentRepository,
    this._classRepository,
    this._attendanceRepository,
  );

  List<StudentEnrolledClass> _classes = const <StudentEnrolledClass>[];
  List<EnrolledStudent> _enrollments = const <EnrolledStudent>[];
  final Map<String, ClassSummary> _classesById = <String, ClassSummary>{};
  final Map<String, AttendanceSession> _sessionsById =
      <String, AttendanceSession>{};

  StreamSubscription<List<EnrolledStudent>>? _enrollmentsSubscription;
  final Map<String, StreamSubscription<ClassSummary?>> _classSubscriptions =
      <String, StreamSubscription<ClassSummary?>>{};
  final Map<String, StreamSubscription<AttendanceSession?>>
  _sessionSubscriptions = <String, StreamSubscription<AttendanceSession?>>{};
  Timer? _countdownTicker;

  bool _isLoading = false;
  bool _isJoining = false;
  String? _errorMessage;
  String? _joinErrorMessage;
  String? _loadedForStudentId;
  bool _disposed = false;

  List<StudentEnrolledClass> get classes => _classes;
  bool get isLoading => _isLoading;
  bool get isJoining => _isJoining;
  String? get errorMessage => _errorMessage;
  String? get joinErrorMessage => _joinErrorMessage;

  void clearJoinError() {
    if (_joinErrorMessage == null) return;
    _joinErrorMessage = null;
    _safeNotify();
  }

  Future<void> loadClasses(String studentId, {bool force = false}) async {
    if (!force &&
        _loadedForStudentId == studentId &&
        _enrollmentsSubscription != null &&
        _errorMessage == null) {
      return;
    }

    await _cancelSubscriptions();
    if (_disposed) return;

    if (force || _loadedForStudentId != studentId) {
      _enrollments = const <EnrolledStudent>[];
      _classesById.clear();
      _sessionsById.clear();
      _classes = const <StudentEnrolledClass>[];
    }

    _isLoading = true;
    _errorMessage = null;
    _loadedForStudentId = studentId;
    _safeNotify();

    try {
      final List<EnrolledStudent> initial = await _enrollmentRepository
          .fetchStudentEnrollments(studentId);
      if (_disposed) return;

      await _applyEnrollments(initial);
      if (_disposed) return;

      _isLoading = false;
      _safeNotify();

      _enrollmentsSubscription = _enrollmentRepository
          .watchStudentEnrollments(studentId)
          .listen(
            (List<EnrolledStudent> updated) {
              unawaited(_applyEnrollments(updated));
            },
            onError: (_) {
              _errorMessage =
                  'Unable to sync your enrolled classes. Please try again.';
              _isLoading = false;
              _safeNotify();
            },
          );
    } catch (_) {
      if (_disposed) return;
      _errorMessage = 'Unable to load your enrolled classes. Please try again.';
      _isLoading = false;
      _safeNotify();
    }
  }

  Future<StudentEnrolledClass?> joinClassByCode({
    required AuthUser student,
    required String joinCode,
  }) async {
    final String normalized = joinCode.trim().toUpperCase();
    if (normalized.isEmpty) {
      _joinErrorMessage = 'Enter a class join code (e.g. CT-8492).';
      _safeNotify();
      return null;
    }

    _isJoining = true;
    _joinErrorMessage = null;
    _safeNotify();

    try {
      final EnrolledStudent enrollment = await _enrollmentRepository
          .joinClassByCode(student: student, joinCode: normalized);
      if (_disposed) return null;

      final ClassSummary? summary = enrollment.classId.isNotEmpty
          ? await _classRepository.getClassById(enrollment.classId)
          : null;
      if (_disposed) return null;

      if (summary != null) {
        _classesById[summary.id] = summary;
      }

      if (!_enrollments.any(
        (EnrolledStudent item) => item.classId == enrollment.classId,
      )) {
        _enrollments = <EnrolledStudent>[enrollment, ..._enrollments];
      }

      await _syncClassSubscriptions();
      await _syncSessionSubscriptions();
      if (_disposed) return null;

      _rebuildClassesList();
      _syncCountdownTicker();
      _loadedForStudentId = student.uid;

      for (final StudentEnrolledClass item in _classes) {
        if (item.classSummary.id == enrollment.classId) {
          return item;
        }
      }

      if (summary != null) {
        final String? sessionId = summary.activeSessionId;
        return StudentEnrolledClass(
          classSummary: summary,
          enrollment: enrollment,
          activeSession: sessionId != null ? _sessionsById[sessionId] : null,
        );
      }
      return null;
    } catch (error) {
      _joinErrorMessage = _formatJoinError(error);
      return null;
    } finally {
      _isJoining = false;
      _safeNotify();
    }
  }

  Future<void> _applyEnrollments(List<EnrolledStudent> enrollments) async {
    if (_disposed) return;
    _enrollments = enrollments;
    _errorMessage = null;

    await _syncClassSubscriptions();
    if (_disposed) return;

    await _syncSessionSubscriptions();
    if (_disposed) return;

    _rebuildClassesList();
    _syncCountdownTicker();
    _safeNotify();
  }

  Future<void> _syncClassSubscriptions() async {
    final Set<String> activeClassIds = _enrollments
        .map((EnrolledStudent e) => e.classId)
        .where((String id) => id.isNotEmpty)
        .toSet();

    final List<String> removedIds = _classSubscriptions.keys
        .where((String id) => !activeClassIds.contains(id))
        .toList(growable: false);
    for (final String removedId in removedIds) {
      await _classSubscriptions.remove(removedId)?.cancel();
      _classesById.remove(removedId);
    }

    final List<String> missingIds = activeClassIds
        .where((String id) => !_classesById.containsKey(id))
        .toList(growable: false);
    if (missingIds.isNotEmpty) {
      final List<ClassSummary?> fetched = await Future.wait(
        missingIds.map((String id) async {
          try {
            return await _classRepository.getClassById(id);
          } catch (_) {
            return null;
          }
        }),
      );
      if (_disposed) return;
      for (final ClassSummary? item in fetched) {
        if (item != null) {
          _classesById[item.id] = item;
        }
      }
    }

    for (final String classId in activeClassIds) {
      if (_classSubscriptions.containsKey(classId)) continue;
      _classSubscriptions[classId] = _classRepository
          .watchClassById(classId)
          .listen(
            (ClassSummary? updated) {
              if (_disposed) return;
              if (updated == null) {
                _classesById.remove(classId);
              } else {
                _classesById[classId] = updated;
              }
              unawaited(_handleClassesUpdated());
            },
            onError: (_) {
              // Keep existing rendered class card if a background watcher errors.
            },
          );
    }
  }

  Future<void> _handleClassesUpdated() async {
    if (_disposed) return;
    await _syncSessionSubscriptions();
    if (_disposed) return;
    _rebuildClassesList();
    _syncCountdownTicker();
    _safeNotify();
  }

  Future<void> _syncSessionSubscriptions() async {
    final Set<String> activeSessionIds = <String>{};
    for (final ClassSummary summary in _classesById.values) {
      final String? sessionId = summary.activeSessionId;
      if (summary.isSessionCurrentlyActive &&
          sessionId != null &&
          sessionId.isNotEmpty) {
        activeSessionIds.add(sessionId);
      }
    }

    final List<String> staleSessionIds = _sessionSubscriptions.keys
        .where((String id) => !activeSessionIds.contains(id))
        .toList(growable: false);
    for (final String staleId in staleSessionIds) {
      await _sessionSubscriptions.remove(staleId)?.cancel();
      _sessionsById.remove(staleId);
    }

    final List<String> missingSessionIds = activeSessionIds
        .where((String id) => !_sessionsById.containsKey(id))
        .toList(growable: false);
    if (missingSessionIds.isNotEmpty) {
      final List<AttendanceSession?> fetchedSessions = await Future.wait(
        missingSessionIds.map((String id) async {
          try {
            return await _attendanceRepository.getSession(id);
          } catch (_) {
            return null;
          }
        }),
      );
      if (_disposed) return;
      for (final AttendanceSession? session in fetchedSessions) {
        if (session != null) {
          _sessionsById[session.sessionId] = session;
        }
      }
    }

    for (final String sessionId in activeSessionIds) {
      if (_sessionSubscriptions.containsKey(sessionId)) continue;
      _sessionSubscriptions[sessionId] = _attendanceRepository
          .watchSession(sessionId)
          .listen(
            (AttendanceSession? updated) {
              if (_disposed) return;
              if (updated == null) {
                _sessionsById.remove(sessionId);
              } else {
                _sessionsById[sessionId] = updated;
              }
              _rebuildClassesList();
              _syncCountdownTicker();
              _safeNotify();
            },
            onError: (_) {
              // Keep existing session metadata if transient stream error occurs.
            },
          );
    }
  }

  void _rebuildClassesList() {
    final List<StudentEnrolledClass> activeItems = <StudentEnrolledClass>[];
    final List<StudentEnrolledClass> idleItems = <StudentEnrolledClass>[];

    for (final EnrolledStudent enrollment in _enrollments) {
      final ClassSummary? summary = _classesById[enrollment.classId];
      if (summary == null) continue;
      final String? sessionId = summary.activeSessionId;
      final AttendanceSession? session = sessionId != null
          ? _sessionsById[sessionId]
          : null;
      final StudentEnrolledClass combined = StudentEnrolledClass(
        classSummary: summary,
        enrollment: enrollment,
        activeSession: session,
      );
      if (combined.isSessionActive) {
        activeItems.add(combined);
      } else {
        idleItems.add(combined);
      }
    }

    _classes = List<StudentEnrolledClass>.unmodifiable(<StudentEnrolledClass>[
      ...activeItems,
      ...idleItems,
    ]);
  }

  void _syncCountdownTicker() {
    final bool hasLiveCountdown = _classes.any(
      (StudentEnrolledClass item) =>
          item.isSessionActive && item.countdownExpiry != null,
    );
    if (!hasLiveCountdown) {
      _countdownTicker?.cancel();
      _countdownTicker = null;
      return;
    }

    _countdownTicker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) return;
      _rebuildClassesList();
      _safeNotify();
      final bool stillActive = _classes.any(
        (StudentEnrolledClass item) =>
            item.isSessionActive && item.countdownExpiry != null,
      );
      if (!stillActive) {
        _countdownTicker?.cancel();
        _countdownTicker = null;
      }
    });
  }

  String _formatJoinError(Object error) {
    if (error is ArgumentError) {
      return 'Enter a class join code (e.g. CT-8492).';
    }
    if (error is StateError) {
      return error.message;
    }
    return 'Could not join class. Check the join code and try again.';
  }

  Future<void> _cancelSubscriptions() async {
    _countdownTicker?.cancel();
    _countdownTicker = null;
    await _enrollmentsSubscription?.cancel();
    _enrollmentsSubscription = null;
    for (final StreamSubscription<ClassSummary?> sub
        in _classSubscriptions.values) {
      await sub.cancel();
    }
    _classSubscriptions.clear();
    for (final StreamSubscription<AttendanceSession?> sub
        in _sessionSubscriptions.values) {
      await sub.cancel();
    }
    _sessionSubscriptions.clear();
  }

  void clear() {
    unawaited(_cancelSubscriptions());
    _enrollments = const <EnrolledStudent>[];
    _classesById.clear();
    _sessionsById.clear();
    _classes = const <StudentEnrolledClass>[];
    _errorMessage = null;
    _joinErrorMessage = null;
    _loadedForStudentId = null;
    _isLoading = false;
    _isJoining = false;
    _safeNotify();
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _countdownTicker?.cancel();
    _countdownTicker = null;
    unawaited(_enrollmentsSubscription?.cancel());
    for (final StreamSubscription<ClassSummary?> sub
        in _classSubscriptions.values) {
      unawaited(sub.cancel());
    }
    for (final StreamSubscription<AttendanceSession?> sub
        in _sessionSubscriptions.values) {
      unawaited(sub.cancel());
    }
    super.dispose();
  }
}
