import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../teacher_classes/models/class_summary.dart';
import '../../teacher_classes/repositories/class_repository.dart';
import '../models/class_detail.dart';
import '../models/enrolled_student.dart';
import '../repositories/enrollment_repository.dart';

/// ViewModel managing Class Details state, live enrollments stream, and join-code copy feedback.
class ClassDetailsViewModel extends ChangeNotifier {
  final ClassRepository _classRepository;
  final EnrollmentRepository _enrollmentRepository;

  ClassDetailsViewModel(this._classRepository, this._enrollmentRepository);

  ClassDetail? _detail;
  bool _isLoading = false;
  String? _errorMessage;
  bool _codeCopied = false;
  Timer? _copiedResetTimer;
  StreamSubscription<ClassSummary?>? _classSubscription;
  StreamSubscription<List<EnrolledStudent>>? _enrollmentsSubscription;

  ClassDetail? get detail => _detail;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get codeCopied => _codeCopied;

  Future<void> loadClassDetail(String classId) async {
    await _cancelStreams();

    _isLoading = true;
    _errorMessage = null;
    _codeCopied = false;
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
