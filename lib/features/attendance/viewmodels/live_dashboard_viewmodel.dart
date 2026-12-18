import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../authentication/models/auth_user.dart';
import '../../class_details/models/enrolled_student.dart';
import '../../class_details/repositories/enrollment_repository.dart';
import '../../quiz/models/quiz.dart';
import '../../quiz/models/ai_essay_evaluation.dart';
import '../../quiz/models/quiz_submission.dart';
import '../../quiz/repositories/quiz_repository.dart';
import '../../teacher_classes/models/class_summary.dart';
import '../models/attendance_record.dart';
import '../models/attendance_session.dart';
import '../repositories/attendance_repository.dart';

/// Arguments opening Feature 07 (`LiveAttendanceDashboardScreen`).
class LiveDashboardArgs {
  final ClassSummary classSummary;
  final AttendanceSession? session;
  final String? sessionId;
  final AuthUser? teacher;

  const LiveDashboardArgs({
    required this.classSummary,
    this.session,
    this.sessionId,
    this.teacher,
  });
}

enum LiveDashboardTab { attendance, quizResults }

class ScoreDistributionBucket {
  final String label;
  final int count;
  final double ratio;

  const ScoreDistributionBucket({
    required this.label,
    required this.count,
    required this.ratio,
  });
}

/// ViewModel powering Feature 07 — Live Attendance Dashboard (`07_live_attendance_dashboard`).
class LiveDashboardViewModel extends ChangeNotifier {
  final AttendanceRepository _attendanceRepository;
  final EnrollmentRepository _enrollmentRepository;
  final QuizRepository _quizRepository;

  LiveDashboardViewModel(
    this._attendanceRepository,
    this._enrollmentRepository,
    this._quizRepository,
  );

  LiveDashboardArgs? _args;
  AttendanceSession? _session;
  Quiz? _quiz;
  List<AttendanceRecord> _records = const <AttendanceRecord>[];
  List<EnrolledStudent> _roster = const <EnrolledStudent>[];
  List<QuizSubmission> _submissions = const <QuizSubmission>[];
  LiveDashboardTab _selectedTab = LiveDashboardTab.attendance;

  bool _isLoading = false;
  bool _isClosing = false;
  String? _errorMessage;
  int _remainingSeconds = 0;

  Timer? _countdownTimer;
  StreamSubscription<AttendanceSession?>? _sessionSub;
  StreamSubscription<List<AttendanceRecord>>? _recordsSub;
  StreamSubscription<List<EnrolledStudent>>? _rosterSub;
  StreamSubscription<List<QuizSubmission>>? _submissionsSub;
  StreamSubscription<List<AiGradingJob>>? _aiJobsSub;
  Map<String, List<AiGradingJob>> _aiJobsBySubmission =
      <String, List<AiGradingJob>>{};

  ClassSummary? get classSummary => _args?.classSummary;
  AuthUser? get teacher => _args?.teacher;
  AttendanceSession? get session => _session;
  Quiz? get quiz => _quiz;
  List<AttendanceRecord> get records => List<AttendanceRecord>.unmodifiable(_records);
  List<EnrolledStudent> get roster => List<EnrolledStudent>.unmodifiable(_roster);
  List<QuizSubmission> get submissions =>
      List<QuizSubmission>.unmodifiable(_submissions);
  LiveDashboardTab get selectedTab => _selectedTab;
  bool get isLoading => _isLoading;
  bool get isClosing => _isClosing;
  String? get errorMessage => _errorMessage;
  int get remainingSeconds => _remainingSeconds;

  bool get isQuizMode =>
      _session?.mode == AttendanceSessionMode.locationRestrictedQuiz;

  bool get isSessionActive =>
      _session != null &&
      _session!.status == AttendanceSessionStatus.active &&
      _remainingSeconds > 0;

  /// Enforces FR8: full quiz results unlock once the session closes or expires.
  bool get canViewQuizResults => _session != null && !isSessionActive;

  String get sessionStatusLabel {
    final AttendanceSession? current = _session;
    if (current == null) return 'LOADING';
    if (isSessionActive) return 'SESSION ACTIVE';
    if (current.status == AttendanceSessionStatus.closed) {
      return 'SESSION CLOSED';
    }
    return 'SESSION EXPIRED';
  }

  String get formattedRemainingTime {
    final int safe = _remainingSeconds < 0 ? 0 : _remainingSeconds;
    final int mins = safe ~/ 60;
    final int secs = safe % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  String get modeAndRadiusLabel {
    final AttendanceSession? current = _session;
    if (current == null) return '';
    final int modeNum = current.mode == AttendanceSessionMode.locationPunchIn
        ? 1
        : 2;
    return 'MODE $modeNum · ${current.allowedRadius.round()}m radius';
  }

  List<AttendanceRecord> get checkedInRecords {
    return _records
        .where((AttendanceRecord r) => r.status != AttendanceRecordStatus.absent)
        .toList(growable: false);
  }

  List<EnrolledStudent> get absentStudents {
    final Set<String> checkedInIds = checkedInRecords
        .map((AttendanceRecord r) => r.studentId)
        .toSet();
    final List<EnrolledStudent> missing = _roster
        .where(
          (EnrolledStudent s) =>
              !checkedInIds.any((String uid) => s.matchesUid(uid)),
        )
        .toList(growable: false);
    if (missing.isNotEmpty) return missing;

    // Preserve explicit absent records if any were persisted directly.
    return _records
        .where((AttendanceRecord r) => r.status == AttendanceRecordStatus.absent)
        .map(
          (AttendanceRecord r) => EnrolledStudent(
            id: r.studentId,
            fullName: r.studentName,
            studentId: r.studentAcademicId,
            attendancePercent: 0,
          ),
        )
        .toList(growable: false);
  }

  int get presentCount => _records
      .where((AttendanceRecord r) => r.status == AttendanceRecordStatus.present)
      .length;

  int get rejectedCount => _records
      .where((AttendanceRecord r) => r.status == AttendanceRecordStatus.rejected)
      .length;

  int get absentCount => absentStudents.length;

  double get averageQuizMarks {
    if (_submissions.isEmpty) return 0.0;
    final double totalEarned = _submissions.fold<double>(
      0.0,
      (double sum, QuizSubmission s) => sum + s.earnedMarks,
    );
    return totalEarned / _submissions.length;
  }

  double get quizMaxMarks {
    if (_quiz != null && _quiz!.totalMarks > 0) {
      return _quiz!.totalMarks;
    }
    if (_submissions.isNotEmpty && _submissions.first.totalMarks > 0) {
      return _submissions.first.totalMarks;
    }
    return 5.0;
  }

  double get averageQuizPercent {
    final double max = quizMaxMarks;
    if (_submissions.isEmpty || max <= 0) return 0.0;
    return (averageQuizMarks / max) * 100.0;
  }

  int get pendingManualReviewCount => _submissions
      .where((QuizSubmission s) => s.hasPendingManualReview)
      .length;

  List<AiGradingJob> aiJobsForSubmission(String submissionId) {
    return _aiJobsBySubmission[submissionId] ?? const <AiGradingJob>[];
  }

  AiGradingJobStatus? primaryAiStatusForSubmission(String submissionId) {
    final List<AiGradingJob> jobs = aiJobsForSubmission(submissionId);
    if (jobs.isEmpty) return null;
    const List<AiGradingJobStatus> priority = <AiGradingJobStatus>[
      AiGradingJobStatus.awaitingTeacherApproval,
      AiGradingJobStatus.processing,
      AiGradingJobStatus.pending,
      AiGradingJobStatus.requiresReview,
      AiGradingJobStatus.failed,
      AiGradingJobStatus.rejected,
      AiGradingJobStatus.approved,
    ];
    for (final AiGradingJobStatus status in priority) {
      if (jobs.any((AiGradingJob j) => j.status == status)) {
        return status;
      }
    }
    return jobs.first.status;
  }

  int get aiReadyReviewCount => _submissions.where((QuizSubmission s) {
    if (!s.hasPendingManualReview) return false;
    return primaryAiStatusForSubmission(s.submissionId) ==
        AiGradingJobStatus.awaitingTeacherApproval;
  }).length;

  List<ScoreDistributionBucket> get scoreDistribution {
    final int total = _submissions.length;
    final bool useLegacyFiveScale =
        (_quiz?.questionCount == 5 ||
            (_submissions.isNotEmpty && _submissions.first.totalQuestions == 5)) &&
        (quizMaxMarks - 5.0).abs() < 0.01;

    final List<int> counts = <int>[0, 0, 0, 0];
    for (final QuizSubmission sub in _submissions) {
      final double pct = sub.percentage;
      if (useLegacyFiveScale) {
        if (sub.score >= 5) {
          counts[0]++;
        } else if (sub.score == 4) {
          counts[1]++;
        } else if (sub.score == 3) {
          counts[2]++;
        } else {
          counts[3]++;
        }
      } else {
        if (pct >= 90.0) {
          counts[0]++;
        } else if (pct >= 75.0) {
          counts[1]++;
        } else if (pct >= 60.0) {
          counts[2]++;
        } else {
          counts[3]++;
        }
      }
    }

    final List<String> labels = useLegacyFiveScale
        ? const <String>['5/5', '4/5', '3/5', '≤2/5']
        : const <String>['90–100%', '75–89%', '60–74%', '<60%'];

    return List<ScoreDistributionBucket>.generate(4, (int i) {
      return ScoreDistributionBucket(
        label: labels[i],
        count: counts[i],
        ratio: total == 0 ? 0.0 : counts[i] / total,
      );
    }, growable: false);
  }

  List<QuizSubmission> get sortedSubmissions {
    final List<QuizSubmission> copy = List<QuizSubmission>.from(_submissions);
    copy.sort((QuizSubmission a, QuizSubmission b) {
      final int cmp = b.earnedMarks.compareTo(a.earnedMarks);
      if (cmp != 0) return cmp;
      return b.submittedAt.compareTo(a.submittedAt);
    });
    return List<QuizSubmission>.unmodifiable(copy);
  }

  Future<void> initialize(LiveDashboardArgs args) async {
    await _cancelSubscriptions();
    _args = args;
    _selectedTab = LiveDashboardTab.attendance;
    _isLoading = true;
    _isClosing = false;
    _errorMessage = null;
    _records = const <AttendanceRecord>[];
    _roster = const <EnrolledStudent>[];
    _submissions = const <QuizSubmission>[];
    _aiJobsBySubmission = <String, List<AiGradingJob>>{};
    _quiz = null;
    _session = args.session;
    notifyListeners();

    final String? sessionId =
        args.session?.sessionId ?? args.sessionId ?? args.classSummary.activeSessionId;
    if (sessionId == null || sessionId.isEmpty) {
      _errorMessage = 'No attendance session found for this class.';
      _isLoading = false;
      notifyListeners();
      return;
    }

    try {
      final AttendanceSession? resolvedSession =
          _session ?? await _attendanceRepository.getSession(sessionId);
      if (resolvedSession == null) {
        _errorMessage = 'Attendance session not found or no longer accessible.';
        _isLoading = false;
        notifyListeners();
        return;
      }

      _session = resolvedSession;
      _syncRemainingSeconds(resolvedSession);
      _startOrStopTimer();

      final String teacherId = resolvedSession.teacherId.isNotEmpty
          ? resolvedSession.teacherId
          : args.classSummary.teacherId;

      if (resolvedSession.quizId != null &&
          resolvedSession.quizId!.isNotEmpty) {
        _quiz = await _quizRepository.getQuiz(resolvedSession.quizId!);
      }

      _roster = await _enrollmentRepository.fetchClassEnrollments(
        classId: resolvedSession.classId,
        teacherId: teacherId,
      );

      _isLoading = false;
      notifyListeners();

      _sessionSub = _attendanceRepository
          .watchSession(resolvedSession.sessionId)
          .listen(
            (AttendanceSession? updated) {
              if (updated == null) return;
              _session = updated;
              _syncRemainingSeconds(updated);
              _startOrStopTimer();
              notifyListeners();
            },
            onError: (_) {
              _errorMessage = 'Lost real-time session status updates.';
              notifyListeners();
            },
          );

      _recordsSub = _attendanceRepository
          .watchSessionAttendanceRecords(
            sessionId: resolvedSession.sessionId,
            teacherId: teacherId,
          )
          .listen(
            (List<AttendanceRecord> updatedRecords) {
              _records = updatedRecords;
              _errorMessage = null;
              notifyListeners();
            },
            onError: (_) {
              _errorMessage = 'Unable to stream live attendance records.';
              notifyListeners();
            },
          );

      _rosterSub = _enrollmentRepository
          .watchClassEnrollments(
            classId: resolvedSession.classId,
            teacherId: teacherId,
          )
          .listen((List<EnrolledStudent> updatedRoster) {
            _roster = updatedRoster;
            notifyListeners();
          });

      if (resolvedSession.mode == AttendanceSessionMode.locationRestrictedQuiz) {
        _submissionsSub = _quizRepository
            .watchSessionQuizSubmissions(
              sessionId: resolvedSession.sessionId,
              teacherId: teacherId,
            )
            .listen((List<QuizSubmission> updatedSubmissions) {
              _submissions = updatedSubmissions;
              notifyListeners();
            });
        _aiJobsSub = _quizRepository
            .watchSessionAiGradingJobs(
              sessionId: resolvedSession.sessionId,
              teacherId: teacherId,
            )
            .listen(
              (List<AiGradingJob> updatedJobs) {
                final Map<String, List<AiGradingJob>> grouped =
                    <String, List<AiGradingJob>>{};
                for (final AiGradingJob job in updatedJobs) {
                  grouped
                      .putIfAbsent(job.submissionId, () => <AiGradingJob>[])
                      .add(job);
                }
                _aiJobsBySubmission = grouped;
                notifyListeners();
              },
              onError: (_) {
                // Non-fatal: manual review remains available if worker jobs aren't created yet.
              },
            );
      }
    } catch (_) {
      _errorMessage = 'Unable to load the live attendance dashboard.';
      _isLoading = false;
      notifyListeners();
    }
  }

  void selectTab(LiveDashboardTab tab) {
    if (_selectedTab == tab) return;
    _selectedTab = tab;
    notifyListeners();
  }

  Future<void> closeSession() async {
    final AttendanceSession? current = _session;
    if (current == null || _isClosing || !isSessionActive) return;

    _isClosing = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _attendanceRepository.closeSession(
        sessionId: current.sessionId,
        classId: current.classId,
      );
      _countdownTimer?.cancel();
      _countdownTimer = null;
      _remainingSeconds = 0;
      _session = AttendanceSession(
        sessionId: current.sessionId,
        classId: current.classId,
        teacherId: current.teacherId,
        mode: current.mode,
        teacherLocation: current.teacherLocation,
        allowedRadius: current.allowedRadius,
        startTime: current.startTime,
        expiryTime: current.expiryTime,
        status: AttendanceSessionStatus.closed,
        quizId: current.quizId,
      );
    } catch (_) {
      _errorMessage = 'Unable to close the session right now. Try again.';
    } finally {
      _isClosing = false;
      notifyListeners();
    }
  }

  void _syncRemainingSeconds(AttendanceSession session) {
    if (session.status != AttendanceSessionStatus.active) {
      _remainingSeconds = 0;
      return;
    }
    final int wallMs = session.expiryTime
        .difference(DateTime.now())
        .inMilliseconds;
    _remainingSeconds = wallMs <= 0 ? 0 : (wallMs + 999) ~/ 1000;
  }

  void _startOrStopTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    if (!isSessionActive) return;

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final AttendanceSession? current = _session;
      if (current == null || current.status != AttendanceSessionStatus.active) {
        _countdownTimer?.cancel();
        _countdownTimer = null;
        return;
      }
      int nextSeconds = _remainingSeconds - 1;
      final int wallMs = current.expiryTime
          .difference(DateTime.now())
          .inMilliseconds;
      final int wallSeconds = wallMs <= 0 ? 0 : (wallMs + 999) ~/ 1000;
      nextSeconds = math.min(nextSeconds, wallSeconds);
      _remainingSeconds = nextSeconds < 0 ? 0 : nextSeconds;
      notifyListeners();
      if (_remainingSeconds <= 0) {
        _countdownTimer?.cancel();
        _countdownTimer = null;
      }
    });
  }

  Future<void> _cancelSubscriptions() async {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    await _sessionSub?.cancel();
    await _recordsSub?.cancel();
    await _rosterSub?.cancel();
    await _submissionsSub?.cancel();
    await _aiJobsSub?.cancel();
    _sessionSub = null;
    _recordsSub = null;
    _rosterSub = null;
    _submissionsSub = null;
    _aiJobsSub = null;
  }

  void clear({bool notify = true}) {
    unawaited(_cancelSubscriptions());
    _args = null;
    _session = null;
    _quiz = null;
    _records = const <AttendanceRecord>[];
    _roster = const <EnrolledStudent>[];
    _submissions = const <QuizSubmission>[];
    _isLoading = false;
    _isClosing = false;
    _errorMessage = null;
    _remainingSeconds = 0;
    if (notify) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    unawaited(_sessionSub?.cancel());
    unawaited(_recordsSub?.cancel());
    unawaited(_rosterSub?.cancel());
    unawaited(_submissionsSub?.cancel());
    unawaited(_aiJobsSub?.cancel());
    super.dispose();
  }
}
