import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../authentication/models/auth_user.dart';
import '../models/class_summary.dart';
import '../repositories/class_repository.dart';

/// ViewModel managing Teacher Classes Home state with real-time Firestore stream updates.
class TeacherClassesViewModel extends ChangeNotifier {
  final ClassRepository _repository;

  TeacherClassesViewModel(this._repository);

  List<ClassSummary> _classes = const <ClassSummary>[];
  bool _isLoading = false;
  bool _isCreating = false;
  String? _errorMessage;
  String? _createErrorMessage;
  String? _loadedForTeacherId;
  StreamSubscription<List<ClassSummary>>? _classesSubscription;
  Timer? _countdownTicker;

  List<ClassSummary> get classes => _classes;
  bool get isLoading => _isLoading;
  bool get isCreating => _isCreating;
  String? get errorMessage => _errorMessage;
  String? get createErrorMessage => _createErrorMessage;

  Future<void> loadClasses(String teacherId, {bool force = false}) async {
    if (!force &&
        _loadedForTeacherId == teacherId &&
        _classesSubscription != null &&
        _errorMessage == null) {
      return;
    }

    await _classesSubscription?.cancel();
    _classesSubscription = null;

    _isLoading = true;
    _errorMessage = null;
    _loadedForTeacherId = teacherId;
    notifyListeners();

    try {
      _classes = await _repository.fetchTeacherClasses(teacherId);
      _isLoading = false;
      _syncCountdownTicker();
      notifyListeners();

      _classesSubscription = _repository
          .watchTeacherClasses(teacherId)
          .listen(
            (List<ClassSummary> updated) {
              _classes = updated;
              _errorMessage = null;
              _isLoading = false;
              _syncCountdownTicker();
              notifyListeners();
            },
            onError: (_) {
              _errorMessage = 'Unable to sync your classes. Please try again.';
              _isLoading = false;
              notifyListeners();
            },
          );
    } catch (_) {
      _errorMessage = 'Unable to load your classes. Please try again.';
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<ClassSummary?> createClass({
    required AuthUser teacher,
    required String courseCode,
    required String courseName,
    required String section,
  }) async {
    _isCreating = true;
    _createErrorMessage = null;
    notifyListeners();

    try {
      final ClassSummary created = await _repository.createClass(
        teacher: teacher,
        courseCode: courseCode,
        courseName: courseName,
        section: section,
      );
      if (!_classes.any((ClassSummary item) => item.id == created.id)) {
        _classes = <ClassSummary>[created, ..._classes];
      }
      _syncCountdownTicker();
      _loadedForTeacherId = teacher.uid;
      return created;
    } catch (_) {
      _createErrorMessage = 'Could not create class. Please try again.';
      return null;
    } finally {
      _isCreating = false;
      notifyListeners();
    }
  }

  void _syncCountdownTicker() {
    final bool hasLiveCountdown = _classes.any(
      (ClassSummary item) =>
          item.isSessionCurrentlyActive && item.activeSessionExpiry != null,
    );
    if (!hasLiveCountdown) {
      _countdownTicker?.cancel();
      _countdownTicker = null;
      return;
    }
    _countdownTicker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      notifyListeners();
      final bool stillActive = _classes.any(
        (ClassSummary item) =>
            item.isSessionCurrentlyActive && item.activeSessionExpiry != null,
      );
      if (!stillActive) {
        _countdownTicker?.cancel();
        _countdownTicker = null;
      }
    });
  }

  void clear() {
    _countdownTicker?.cancel();
    _countdownTicker = null;
    unawaited(_classesSubscription?.cancel());
    _classesSubscription = null;
    _classes = const <ClassSummary>[];
    _errorMessage = null;
    _createErrorMessage = null;
    _loadedForTeacherId = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _countdownTicker?.cancel();
    _countdownTicker = null;
    unawaited(_classesSubscription?.cancel());
    super.dispose();
  }
}
