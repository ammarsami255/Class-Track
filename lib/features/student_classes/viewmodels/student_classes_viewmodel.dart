import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../attendance/models/attendance_session.dart';
import '../../attendance/repositories/attendance_repository.dart';
import '../../authentication/models/auth_user.dart';
import '../../class_details/models/enrolled_student.dart';
import '../../class_details/repositories/enrollment_repository.dart';
import '../../teacher_classes/models/class_summary.dart';
import '../../teacher_classes/repositories/class_repository.dart';
import '../models/student_enrolled_class_item.dart';

/// ViewModel managing Screen 08 (`08_student_classes_home`) enrolled classes,
/// real-time active session monitoring, live 1s countdowns, and manual join-code enrollment.
class StudentClassesViewModel extends ChangeNotifier {
  final ClassRepository _classRepository;
  final EnrollmentRepository _enrollmentRepository;
  final AttendanceRepository _attendanceRepository;

  StudentClassesViewModel(
    this._classRepository,
    this._enrollmentRepository,
    this._attendanceRepository,
  );

  List<EnrolledStudent> _enrollments = const <EnrolledStudent>[];
  final Map<String, ClassSummary> _classSummariesById =
      <String, ClassSummary>{};
  final Map<String, AttendanceSession> _sessionsById =
      <String, AttendanceSession>{};

  final Map<String, StreamSubscription<ClassSummary?>> _classSubs =
      <String, StreamSubscription<ClassSummary?>>{};
  final Map<String, StreamSubscription<AttendanceSession?>> _sessionSubs =
      <String, StreamSubscription<AttendanceSession?>>{};
  StreamSubscription<List<EnrolledStudent>>? _enrollmentsSub;
  Timer? _countdownTicker;

  String? _loadedForStudentId;
  bool _isLoading = false;
  bool _isJoining = false;
  String? _errorMessage;
  String? _joinErrorMessage;

  bool get isLoading => _isLoading;
  bool get isJoining => _isJoining;
  String? get errorMessage => _errorMessage;
  String? get joinErrorMessage => _joinErrorMessage;

  List<StudentEnrolledClassItem> get enrolledClasses {
    final List<StudentEnrolledClassItem> items = <StudentEnrolledClassItem>[];
    for (final EnrolledStudent e in _enrollments) {
      final ClassSummary? summary = _classSummariesById[e.classId];
      if (summary == null) continue;
      final String? activeId = summary.activeSessionId;
      final AttendanceSession? activeSession = activeId != null
          ? _sessionsById[activeId]
          : null;
      items.add(
        StudentEnrolledClassItem(
          summary: summary,
          attendancePercent: e.attendancePercent,
          activeSession: activeSession,
        ),
      );
    }

    // Active sessions appear first just like Stitch 08_student_classes_home.
    items.sort((StudentEnrolledClassItem a, StudentEnrolledClassItem b) {
      if (a.isSessionActive != b.isSessionActive) {
        return a.isSessionActive ? -1 : 1;
      }
      return a.summary.courseCode.compareTo(b.summary.courseCode);
    });
    return List<StudentEnrolledClassItem>.unmodifiable(items);
  }

  Future<void> loadEnrolledClasses(
    String studentId, {
    bool force = false,
  }) async {
    if (!force &&
        _loadedForStudentId == studentId &&
        _enrollmentsSub != null &&
        _errorMessage == null) {
      return;
    }

    _cancelSubscriptions();
    _loadedForStudentId = studentId;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final List<String> initialClassIds = await _enrollmentRepository
          .fetchStudentEnrolledClassIds(studentId);
      final List<EnrolledStudent> initialList = initialClassIds
          .map(
            (String id) => EnrolledStudent(
              id: '${id}_$studentId',
              classId: id,
              fullName: '',
              studentId: '',
              attendancePercent: 100,
            ),
          )
          .toList(growable: false);

      for (final String classId in initialClassIds) {
        final ClassSummary? cls = await _classRepository.getClassById(classId);
        if (cls != null) {
          _classSummariesById[classId] = cls;
          if (cls.activeSessionId != null && cls.activeSessionId!.isNotEmpty) {
            try {
              final AttendanceSession? s = await _attendanceRepository
                  .getSession(cls.activeSessionId!);
              if (s != null) {
                _sessionsById[s.sessionId] = s;
              }
            } catch (_) {
              // Ignore missing/stale session lookup so class card still renders cleanly.
            }
          }
        }
      }
      if (_enrollments.isEmpty) {
        _enrollments = initialList;
      }

      _enrollmentsSub = _enrollmentRepository
          .watchStudentEnrollments(studentId)
          .listen(
            (List<EnrolledStudent> updatedEnrollments) {
              _enrollments = updatedEnrollments;
              _errorMessage = null;
              _isLoading = false;
              _syncClassSubscriptions(updatedEnrollments);
              _syncCountdownTicker();
              notifyListeners();
            },
            onError: (_) {
              _errorMessage =
                  'Unable to load enrolled classes. Check connection and try again.';
              _isLoading = false;
              notifyListeners();
            },
          );

      _syncClassSubscriptions(_enrollments);
      _syncCountdownTicker();
      _isLoading = false;
      notifyListeners();
    } catch (_) {
      _errorMessage = 'Unable to load enrolled classes. Please try again.';
      _isLoading = false;
      notifyListeners();
    }
  }

  void _syncClassSubscriptions(List<EnrolledStudent> enrollments) {
    final Set<String> desiredClassIds = enrollments
        .map((EnrolledStudent e) => e.classId)
        .where((String id) => id.isNotEmpty)
        .toSet();

    final List<String> removed = _classSubs.keys
        .where((String id) => !desiredClassIds.contains(id))
        .toList();
    for (final String classId in removed) {
      unawaited(_classSubs.remove(classId)?.cancel());
      _classSummariesById.remove(classId);
    }

    for (final String classId in desiredClassIds) {
      if (_classSubs.containsKey(classId)) continue;
      _classSubs[classId] = _classRepository.watchClassById(classId).listen(
        (ClassSummary? summary) {
          if (summary == null) return;
          _classSummariesById[classId] = summary;
          _syncSessionSubscriptions();
          _syncCountdownTicker();
          notifyListeners();
        },
        onError: (_) {},
      );
    }
    _syncSessionSubscriptions();
  }

  void _syncSessionSubscriptions() {
    final Set<String> desiredSessionIds = _classSummariesById.values
        .map((ClassSummary c) => c.activeSessionId)
        .whereType<String>()
        .where((String id) => id.isNotEmpty)
        .toSet();

    final List<String> removed = _sessionSubs.keys
        .where((String id) => !desiredSessionIds.contains(id))
        .toList();
    for (final String id in removed) {
      unawaited(_sessionSubs.remove(id)?.cancel());
      _sessionsById.remove(id);
    }

    for (final String sessionId in desiredSessionIds) {
      if (_sessionSubs.containsKey(sessionId)) continue;
      _sessionSubs[sessionId] = _attendanceRepository
          .watchSession(sessionId)
          .listen(
            (AttendanceSession? session) {
              if (session == null) return;
              _sessionsById[sessionId] = session;
              _syncCountdownTicker();
              notifyListeners();
            },
            onError: (_) {},
          );
    }
  }

  void _syncCountdownTicker() {
    final bool hasLive = enrolledClasses.any(
      (StudentEnrolledClassItem item) =>
          item.isSessionActive &&
          (item.activeSession?.expiryTime != null ||
              item.summary.activeSessionExpiry != null),
    );
    if (!hasLive) {
      _countdownTicker?.cancel();
      _countdownTicker = null;
      return;
    }
    _countdownTicker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      notifyListeners();
      final bool stillLive = enrolledClasses.any(
        (StudentEnrolledClassItem item) =>
            item.isSessionActive &&
            (item.activeSession?.expiryTime != null ||
                item.summary.activeSessionExpiry != null),
      );
      if (!stillLive) {
        _countdownTicker?.cancel();
        _countdownTicker = null;
      }
    });
  }

  Future<EnrolledStudent?> joinClassByCode({
    required AuthUser student,
    required String rawCode,
  }) async {
    final String normalized = rawCode.trim().toUpperCase();
    if (normalized.isEmpty) {
      _joinErrorMessage = 'Enter the class join code (e.g. CT-8492).';
      notifyListeners();
      return null;
    }

    _isJoining = true;
    _joinErrorMessage = null;
    notifyListeners();

    try {
      final EnrolledStudent joined = await _enrollmentRepository
          .joinClassByCode(student: student, joinCode: normalized);
      await loadEnrolledClasses(student.uid, force: true);
      return joined;
    } on StateError catch (e) {
      _joinErrorMessage = e.message;
      return null;
    } on ArgumentError catch (e) {
      _joinErrorMessage = e.message?.toString() ?? 'Invalid join code.';
      return null;
    } catch (_) {
      _joinErrorMessage = 'Could not join class. Check code and try again.';
      return null;
    } finally {
      _isJoining = false;
      notifyListeners();
    }
  }

  void clearJoinError() {
    if (_joinErrorMessage == null) return;
    _joinErrorMessage = null;
    notifyListeners();
  }

  void _cancelSubscriptions() {
    _countdownTicker?.cancel();
    _countdownTicker = null;
    final StreamSubscription<List<EnrolledStudent>>? enrollSub =
        _enrollmentsSub;
    _enrollmentsSub = null;
    if (enrollSub != null) {
      unawaited(enrollSub.cancel());
    }
    for (final StreamSubscription<ClassSummary?> sub in _classSubs.values) {
      unawaited(sub.cancel());
    }
    _classSubs.clear();
    for (final StreamSubscription<AttendanceSession?> sub
        in _sessionSubs.values) {
      unawaited(sub.cancel());
    }
    _sessionSubs.clear();
  }

  void clear({bool notify = true}) {
    _cancelSubscriptions();
    _loadedForStudentId = null;
    _enrollments = const <EnrolledStudent>[];
    _classSummariesById.clear();
    _sessionsById.clear();
    _isLoading = false;
    _isJoining = false;
    _errorMessage = null;
    _joinErrorMessage = null;
    if (notify) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _countdownTicker?.cancel();
    _countdownTicker = null;
    unawaited(_enrollmentsSub?.cancel());
    for (final StreamSubscription<ClassSummary?> sub in _classSubs.values) {
      unawaited(sub.cancel());
    }
    for (final StreamSubscription<AttendanceSession?> sub
        in _sessionSubs.values) {
      unawaited(sub.cancel());
    }
    super.dispose();
  }
}
