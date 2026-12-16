import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../attendance/models/attendance_record.dart';
import '../../attendance/models/attendance_session.dart';
import '../../attendance/repositories/attendance_repository.dart';
import '../../teacher_classes/models/class_summary.dart';
import '../../teacher_classes/repositories/class_repository.dart';
import '../models/class_detail.dart';
import '../models/enrolled_student.dart';
import '../repositories/enrollment_repository.dart';

/// ViewModel managing Class Details state, live enrollments stream, and join-code copy feedback.
class ClassDetailsViewModel extends ChangeNotifier {
  final ClassRepository _classRepository;
  final EnrollmentRepository _enrollmentRepository;
  final AttendanceRepository? _attendanceRepository;

  ClassDetailsViewModel(
    this._classRepository,
    this._enrollmentRepository, [
    this._attendanceRepository,
  ]);

  ClassDetail? _detail;
  bool _isLoading = false;
  String? _errorMessage;
  bool _codeCopied = false;
  int? _pastSessionCount;
  int? _averageAttendancePercent;
  Timer? _copiedResetTimer;
  StreamSubscription<ClassSummary?>? _classSubscription;
  StreamSubscription<List<EnrolledStudent>>? _enrollmentsSubscription;

  ClassDetail? get detail => _detail;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get codeCopied => _codeCopied;
  int? get pastSessionCount => _pastSessionCount;
  int? get averageAttendancePercent => _averageAttendancePercent;

  String get historySummarySubtitle {
    final int? count = _pastSessionCount;
    if (count == null) {
      return 'View past sessions & quiz results';
    }
    if (count == 0) {
      return 'No past sessions yet · View history';
    }
    final String label = count == 1 ? 'past session' : 'past sessions';
    final int? avg = _averageAttendancePercent;
    if (avg == null) {
      return '$count $label';
    }
    return '$count $label · $avg% avg attendance';
  }

  Future<void> loadClassDetail(String classId) async {
    await _cancelStreams();

    _isLoading = true;
    _errorMessage = null;
    _codeCopied = false;
    _pastSessionCount = null;
    _averageAttendancePercent = null;
    _copiedResetTimer?.cancel();
    notifyListeners();

    try {
      final ClassSummary? summary = await _classRepository.getClassById(classId);
      if (summary == null) {
        _errorMessage = 'Class not found.';
        _detail = null;
        _isLoading = false;
        notifyListeners();
        return;
      }

      final List<EnrolledStudent> initialRoster = await _enrollmentRepository
          .fetchClassEnrollments(
            classId: classId,
            teacherId: summary.teacherId,
          );

      _detail = ClassDetail(
        summary: summary,
        enrolledStudents: initialRoster,
      );
      _isLoading = false;
      notifyListeners();

      unawaited(_loadHistorySummary(classId, summary.teacherId, initialRoster));

      _classSubscription = _classRepository.watchClassById(classId).listen((
        ClassSummary? updatedSummary,
      ) {
        if (updatedSummary == null || _detail == null) return;
        _detail = ClassDetail(
          summary: updatedSummary,
          enrolledStudents: _detail!.enrolledStudents,
        );
        notifyListeners();
      });

      _enrollmentsSubscription = _enrollmentRepository
          .watchClassEnrollments(
            classId: classId,
            teacherId: summary.teacherId,
          )
          .listen((List<EnrolledStudent> updatedRoster) {
            if (_detail == null) return;
            _detail = ClassDetail(
              summary: _detail!.summary,
              enrolledStudents: updatedRoster,
            );
            notifyListeners();
          });
    } catch (_) {
      _errorMessage = 'Unable to load class details.';
      _detail = null;
      _isLoading = false;
      notifyListeners();
    }
  }

  void markCodeCopied() {
    _copiedResetTimer?.cancel();
    _codeCopied = true;
    notifyListeners();
    _copiedResetTimer = Timer(const Duration(milliseconds: 1500), () {
      _codeCopied = false;
      notifyListeners();
    });
  }

  Future<void> _loadHistorySummary(
    String classId,
    String teacherId,
    List<EnrolledStudent> initialRoster,
  ) async {
    final AttendanceRepository? attendanceRepo = _attendanceRepository;
    if (attendanceRepo == null) return;
    try {
      final List<AttendanceSession> sessions = await attendanceRepo
          .fetchClassSessions(classId: classId, teacherId: teacherId);
      if (_detail?.summary.id != classId) return;

      if (sessions.isEmpty) {
        _pastSessionCount = 0;
        _averageAttendancePercent = null;
        notifyListeners();
        return;
      }

      final List<List<AttendanceRecord>> recordsPerSession = await Future.wait(
        sessions.map(
          (AttendanceSession s) => attendanceRepo.fetchSessionAttendanceRecords(
            sessionId: s.sessionId,
            teacherId: teacherId,
          ),
        ),
      );
      if (_detail?.summary.id != classId) return;

      final List<EnrolledStudent> roster = _detail?.enrolledStudents ?? initialRoster;
      int totalPresent = 0;
      int totalExpected = 0;
      for (final List<AttendanceRecord> records in recordsPerSession) {
        final int present = records
            .where((AttendanceRecord r) => r.status == AttendanceRecordStatus.present)
            .length;
        final int rejected = records
            .where((AttendanceRecord r) => r.status == AttendanceRecordStatus.rejected)
            .length;
        final Set<String> checkedInIds = records
            .where((AttendanceRecord r) => r.status != AttendanceRecordStatus.absent)
            .map((AttendanceRecord r) => r.studentId)
            .toSet();
        final int missingCount = roster
            .where(
              (EnrolledStudent s) =>
                  !checkedInIds.any((String uid) => s.matchesUid(uid)),
            )
            .length;
        final int explicitAbsent = records
            .where((AttendanceRecord r) => r.status == AttendanceRecordStatus.absent)
            .length;
        final int absent = missingCount > 0 ? missingCount : explicitAbsent;

        totalPresent += present;
        totalExpected += present + rejected + absent;
      }

      _pastSessionCount = sessions.length;
      _averageAttendancePercent = totalExpected > 0
          ? ((totalPresent / totalExpected) * 100).round()
          : null;
      notifyListeners();
    } catch (_) {
      // Non-fatal: keep fallback subtitle on Screen 04 when offline/unavailable.
    }
  }

  Future<void> _cancelStreams() async {
    await _classSubscription?.cancel();
    await _enrollmentsSubscription?.cancel();
    _classSubscription = null;
    _enrollmentsSubscription = null;
  }

  @override
  void dispose() {
    _copiedResetTimer?.cancel();
    unawaited(_cancelStreams());
    super.dispose();
  }
}
