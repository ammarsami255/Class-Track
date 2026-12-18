import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/ai_essay_evaluation.dart';
import '../models/quiz_submission.dart';
import '../repositories/quiz_repository.dart';
import 'location_quiz_viewmodel.dart';

/// ViewModel for Screen 12 ([QuizResultScreen]) tracking live student-safe
/// AI job queue status while essays are pending review and refreshing
/// finalized marks + approved feedback once a teacher approves.
class QuizResultViewModel extends ChangeNotifier {
  final QuizRepository _quizRepository;

  QuizResultViewModel(this._quizRepository);

  QuizResultArgs? _args;
  QuizSubmission? _liveSubmission;
  final Map<String, AiGradingJob> _aiJobsByQuestion =
      <String, AiGradingJob>{};
  StreamSubscription<List<AiGradingJob>>? _jobsSub;
  bool _isRefreshing = false;
  bool _isDisposed = false;

  QuizSubmission? get liveSubmission => _liveSubmission;
  bool get isRefreshing => _isRefreshing;

  AiGradingJob? aiJobFor(String questionId) => _aiJobsByQuestion[questionId];

  AiGradingJobStatus? get summaryAiStatus {
    if (_aiJobsByQuestion.isEmpty) return null;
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
      if (_aiJobsByQuestion.values.any((AiGradingJob j) => j.status == status)) {
        return status;
      }
    }
    return _aiJobsByQuestion.values.first.status;
  }

  void initialize(QuizResultArgs args) {
    unawaited(_jobsSub?.cancel());
    _jobsSub = null;
    _args = args;
    _liveSubmission = args.submission;
    _aiJobsByQuestion.clear();

    if (args.isPreviewMode || !args.submission.hasPendingManualReview) {
      _notifySafe();
      return;
    }

    _jobsSub = _quizRepository
        .watchSubmissionAiGradingJobs(
          submissionId: args.submission.submissionId,
          studentId: args.submission.studentId,
        )
        .listen(
          (List<AiGradingJob> jobs) {
            if (_isDisposed) return;
            _aiJobsByQuestion.clear();
            bool hasApprovedJob = false;
            for (final AiGradingJob job in jobs) {
              _aiJobsByQuestion[job.questionId] = job;
              if (job.status == AiGradingJobStatus.approved) {
                hasApprovedJob = true;
              }
            }
            if (hasApprovedJob &&
                (_liveSubmission?.hasPendingManualReview ?? true)) {
              unawaited(refreshSubmission());
            } else {
              _notifySafe();
            }
          },
          onError: (_) {
            // Non-fatal: student submission still shows pending-review status.
          },
        );
    _notifySafe();
  }

  Future<void> refreshSubmission() async {
    final QuizResultArgs? currentArgs = _args;
    if (currentArgs == null || currentArgs.isPreviewMode || _isRefreshing) {
      return;
    }
    _isRefreshing = true;
    _notifySafe();

    try {
      final QuizSubmission? latest = await _quizRepository
          .getStudentSubmission(
            sessionId: currentArgs.submission.sessionId,
            studentId: currentArgs.submission.studentId,
          );
      if (_isDisposed) return;
      if (latest != null) {
        _liveSubmission = latest;
      }
    } catch (_) {
      // Non-fatal: retain currently displayed submission snapshot.
    } finally {
      if (!_isDisposed) {
        _isRefreshing = false;
        _notifySafe();
      }
    }
  }

  void _notifySafe() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    unawaited(_jobsSub?.cancel());
    _jobsSub = null;
    super.dispose();
  }
}
