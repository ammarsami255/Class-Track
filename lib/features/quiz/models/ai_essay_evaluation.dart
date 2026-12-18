import '../../../core/utils/firestore_helpers.dart';

/// Qualitative per-criterion evaluation level (`YES` / `PARTIAL` / `NO`).
enum AiCriterionResult {
  yes,
  partial,
  no;

  String get storageValue => switch (this) {
    AiCriterionResult.yes => 'YES',
    AiCriterionResult.partial => 'PARTIAL',
    AiCriterionResult.no => 'NO',
  };

  String get displayLabel => storageValue;

  /// Mirrors the authoritative backend scoring policy (`100% / 50% / 0%`).
  double get multiplier => switch (this) {
    AiCriterionResult.yes => 1.0,
    AiCriterionResult.partial => 0.5,
    AiCriterionResult.no => 0.0,
  };

  double marksFor(double maxMarks) {
    final double raw = maxMarks * multiplier;
    return (raw * 100.0).roundToDouble() / 100.0;
  }

  static AiCriterionResult fromStorage(String? value) {
    return switch (value?.toUpperCase()) {
      'YES' => AiCriterionResult.yes,
      'PARTIAL' => AiCriterionResult.partial,
      _ => AiCriterionResult.no,
    };
  }
}

/// Lifecycle state tracked in `ai_grading_jobs/{jobId}` & `ai_evaluations/{id}`.
enum AiGradingJobStatus {
  pending,
  processing,
  awaitingTeacherApproval,
  approved,
  rejected,
  failed,
  requiresReview;

  String get storageValue => switch (this) {
    AiGradingJobStatus.pending => 'pending',
    AiGradingJobStatus.processing => 'processing',
    AiGradingJobStatus.awaitingTeacherApproval => 'awaiting_teacher_approval',
    AiGradingJobStatus.approved => 'approved',
    AiGradingJobStatus.rejected => 'rejected',
    AiGradingJobStatus.failed => 'failed',
    AiGradingJobStatus.requiresReview => 'requires_review',
  };

  String get teacherBadgeLabel => switch (this) {
    AiGradingJobStatus.pending => 'AI QUEUED',
    AiGradingJobStatus.processing => 'AI GRADING...',
    AiGradingJobStatus.awaitingTeacherApproval => 'AI READY · REVIEW',
    AiGradingJobStatus.approved => 'APPROVED',
    AiGradingJobStatus.rejected => 'REJECTED',
    AiGradingJobStatus.failed => 'AI FAILED',
    AiGradingJobStatus.requiresReview => 'MANUAL REVIEW',
  };

  String get studentStatusLabel => switch (this) {
    AiGradingJobStatus.pending => 'AI grading queued (waiting for local worker)',
    AiGradingJobStatus.processing => 'AI evaluation in progress',
    AiGradingJobStatus.awaitingTeacherApproval => 'Awaiting teacher approval',
    AiGradingJobStatus.approved => 'Teacher approved',
    AiGradingJobStatus.rejected ||
    AiGradingJobStatus.failed ||
    AiGradingJobStatus.requiresReview => 'Pending teacher review',
  };

  static AiGradingJobStatus fromStorage(String? value) {
    return switch (value) {
      'processing' => AiGradingJobStatus.processing,
      'awaiting_teacher_approval' =>
        AiGradingJobStatus.awaitingTeacherApproval,
      'approved' => AiGradingJobStatus.approved,
      'rejected' => AiGradingJobStatus.rejected,
      'failed' => AiGradingJobStatus.failed,
      'requires_review' => AiGradingJobStatus.requiresReview,
      _ => AiGradingJobStatus.pending,
    };
  }
}

/// Criterion-level assessment inside `ai_evaluations/{evaluationId}`.
class AiCriterionEvaluation {
  final String criterionId;
  final String title;
  final double maxMarks;
  final AiCriterionResult result;
  final double awardMarks;
  final String explanation;
  final String evidence;
  final List<String> missingConcepts;
  final AiCriterionResult? teacherOverrideResult;
  final double finalAwardMarks;

  const AiCriterionEvaluation({
    required this.criterionId,
    required this.title,
    required this.maxMarks,
    required this.result,
    required this.awardMarks,
    required this.explanation,
    this.evidence = '',
    this.missingConcepts = const <String>[],
    this.teacherOverrideResult,
    double? finalAwardMarks,
  }) : finalAwardMarks = finalAwardMarks ?? awardMarks;

  AiCriterionResult get effectiveResult => teacherOverrideResult ?? result;

  bool get isOverridden =>
      teacherOverrideResult != null && teacherOverrideResult != result;

  AiCriterionEvaluation withTeacherOverride(AiCriterionResult? overrideResult) {
    final AiCriterionResult effective = overrideResult ?? result;
    return AiCriterionEvaluation(
      criterionId: criterionId,
      title: title,
      maxMarks: maxMarks,
      result: result,
      awardMarks: awardMarks,
      explanation: explanation,
      evidence: evidence,
      missingConcepts: missingConcepts,
      teacherOverrideResult: overrideResult,
      finalAwardMarks: effective.marksFor(maxMarks),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'criterionId': criterionId,
      'title': title,
      'maxMarks': maxMarks,
      'result': result.storageValue,
      'awardMarks': awardMarks,
      'explanation': explanation,
      'evidence': evidence,
      'missingConcepts': missingConcepts,
      if (teacherOverrideResult != null)
        'teacherOverrideResult': teacherOverrideResult!.storageValue,
      'finalAwardMarks': finalAwardMarks,
    };
  }

  factory AiCriterionEvaluation.fromMap(Map<String, dynamic> map) {
    final AiCriterionResult aiRes = AiCriterionResult.fromStorage(
      map['result'] as String?,
    );
    final String? rawOverride = map['teacherOverrideResult'] as String?;
    final AiCriterionResult? overrideRes = rawOverride == null
        ? null
        : AiCriterionResult.fromStorage(rawOverride);
    final double maxM = (map['maxMarks'] as num?)?.toDouble() ?? 1.0;
    final double awarded =
        (map['awardMarks'] as num?)?.toDouble() ?? aiRes.marksFor(maxM);
    final List<dynamic> rawMissing =
        map['missingConcepts'] as List<dynamic>? ?? const <dynamic>[];

    return AiCriterionEvaluation(
      criterionId: map['criterionId'] as String? ?? '',
      title: map['title'] as String? ?? '',
      maxMarks: maxM,
      result: aiRes,
      awardMarks: awarded,
      explanation: map['explanation'] as String? ?? '',
      evidence: map['evidence'] as String? ?? '',
      missingConcepts: rawMissing.map((dynamic e) => e.toString()).toList(),
      teacherOverrideResult: overrideRes,
      finalAwardMarks:
          (map['finalAwardMarks'] as num?)?.toDouble() ??
          (overrideRes ?? aiRes).marksFor(maxM),
    );
  }
}

/// Queue state document stored in `ai_grading_jobs/{submissionId}_{questionId}`.
class AiGradingJob {
  final String jobId;
  final String submissionId;
  final String quizId;
  final String sessionId;
  final String classId;
  final String teacherId;
  final String studentId;
  final String questionId;
  final String rubricId;
  final int rubricVersion;
  final AiGradingJobStatus status;
  final int attempts;
  final int maxAttempts;
  final String? errorCode;
  final String? errorMessage;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const AiGradingJob({
    required this.jobId,
    required this.submissionId,
    required this.quizId,
    required this.sessionId,
    required this.classId,
    required this.teacherId,
    required this.studentId,
    required this.questionId,
    required this.rubricId,
    this.rubricVersion = 1,
    required this.status,
    this.attempts = 0,
    this.maxAttempts = 3,
    this.errorCode,
    this.errorMessage,
    this.createdAt,
    this.updatedAt,
  });

  factory AiGradingJob.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    return AiGradingJob(
      jobId: documentId ?? map['jobId'] as String? ?? '',
      submissionId: map['submissionId'] as String? ?? '',
      quizId: map['quizId'] as String? ?? '',
      sessionId: map['sessionId'] as String? ?? '',
      classId: map['classId'] as String? ?? '',
      teacherId: map['teacherId'] as String? ?? '',
      studentId: map['studentId'] as String? ?? '',
      questionId: map['questionId'] as String? ?? '',
      rubricId: map['rubricId'] as String? ?? '',
      rubricVersion: (map['rubricVersion'] as num?)?.toInt() ?? 1,
      status: AiGradingJobStatus.fromStorage(map['status'] as String?),
      attempts: (map['attempts'] as num?)?.toInt() ?? 0,
      maxAttempts: (map['maxAttempts'] as num?)?.toInt() ?? 3,
      errorCode: map['errorCode'] as String?,
      errorMessage: map['errorMessage'] as String?,
      createdAt: parseFirestoreDateTime(map['createdAt']),
      updatedAt: parseFirestoreDateTime(map['updatedAt']),
    );
  }
}

/// Evaluation document stored in `ai_evaluations/{submissionId}_{questionId}`.
class AiEssayEvaluation {
  final String evaluationId;
  final String submissionId;
  final String quizId;
  final String sessionId;
  final String classId;
  final String teacherId;
  final String studentId;
  final String questionId;
  final String rubricId;
  final int rubricVersion;
  final double maximumMarks;
  final List<AiCriterionEvaluation> evaluations;
  final double proposedTotalMarks;
  final String generalFeedback;
  final String provider;
  final String model;
  final String promptVersion;
  final DateTime? evaluatedAt;
  final AiGradingJobStatus teacherApprovalStatus;
  final String? approvedBy;
  final DateTime? approvedAt;
  final double? finalMarks;
  final String? teacherFeedbackNote;

  const AiEssayEvaluation({
    required this.evaluationId,
    required this.submissionId,
    required this.quizId,
    required this.sessionId,
    required this.classId,
    required this.teacherId,
    required this.studentId,
    required this.questionId,
    required this.rubricId,
    required this.rubricVersion,
    required this.maximumMarks,
    required this.evaluations,
    required this.proposedTotalMarks,
    required this.generalFeedback,
    required this.provider,
    required this.model,
    required this.promptVersion,
    this.evaluatedAt,
    required this.teacherApprovalStatus,
    this.approvedBy,
    this.approvedAt,
    this.finalMarks,
    this.teacherFeedbackNote,
  });

  bool get isApproved => teacherApprovalStatus == AiGradingJobStatus.approved;
  bool get isRejected => teacherApprovalStatus == AiGradingJobStatus.rejected;

  double computeFinalMarksWith(
    Map<String, AiCriterionResult?> overrides,
  ) {
    double sum = 0.0;
    for (final AiCriterionEvaluation item in evaluations) {
      final AiCriterionResult? override = overrides[item.criterionId];
      final AiCriterionResult effective = override ?? item.effectiveResult;
      sum += effective.marksFor(item.maxMarks);
    }
    final double rounded = (sum * 100.0).roundToDouble() / 100.0;
    return rounded.clamp(0.0, maximumMarks);
  }

  List<AiCriterionEvaluation> applyOverrides(
    Map<String, AiCriterionResult?> overrides,
  ) {
    return evaluations
        .map((AiCriterionEvaluation item) {
          if (!overrides.containsKey(item.criterionId)) {
            return item;
          }
          return item.withTeacherOverride(overrides[item.criterionId]);
        })
        .toList(growable: false);
  }

  AiEssayEvaluation copyWith({
    List<AiCriterionEvaluation>? evaluations,
    AiGradingJobStatus? teacherApprovalStatus,
    String? approvedBy,
    DateTime? approvedAt,
    double? finalMarks,
    String? teacherFeedbackNote,
  }) {
    return AiEssayEvaluation(
      evaluationId: evaluationId,
      submissionId: submissionId,
      quizId: quizId,
      sessionId: sessionId,
      classId: classId,
      teacherId: teacherId,
      studentId: studentId,
      questionId: questionId,
      rubricId: rubricId,
      rubricVersion: rubricVersion,
      maximumMarks: maximumMarks,
      evaluations: evaluations ?? this.evaluations,
      proposedTotalMarks: proposedTotalMarks,
      generalFeedback: generalFeedback,
      provider: provider,
      model: model,
      promptVersion: promptVersion,
      evaluatedAt: evaluatedAt,
      teacherApprovalStatus:
          teacherApprovalStatus ?? this.teacherApprovalStatus,
      approvedBy: approvedBy ?? this.approvedBy,
      approvedAt: approvedAt ?? this.approvedAt,
      finalMarks: finalMarks ?? this.finalMarks,
      teacherFeedbackNote: teacherFeedbackNote ?? this.teacherFeedbackNote,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'evaluationId': evaluationId,
      'submissionId': submissionId,
      'quizId': quizId,
      'sessionId': sessionId,
      'classId': classId,
      'teacherId': teacherId,
      'studentId': studentId,
      'questionId': questionId,
      'rubricId': rubricId,
      'rubricVersion': rubricVersion,
      'maximumMarks': maximumMarks,
      'evaluations': evaluations
          .map((AiCriterionEvaluation e) => e.toMap())
          .toList(growable: false),
      'proposedTotalMarks': proposedTotalMarks,
      'generalFeedback': generalFeedback,
      'provider': provider,
      'model': model,
      'promptVersion': promptVersion,
      if (evaluatedAt != null) 'evaluatedAt': evaluatedAt!.toIso8601String(),
      'teacherApprovalStatus': teacherApprovalStatus.storageValue,
      if (approvedBy != null) 'approvedBy': approvedBy,
      if (approvedAt != null) 'approvedAt': approvedAt!.toIso8601String(),
      if (finalMarks != null) 'finalMarks': finalMarks,
      if (teacherFeedbackNote != null)
        'teacherFeedbackNote': teacherFeedbackNote,
    };
  }

  factory AiEssayEvaluation.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final List<dynamic> rawEvals =
        map['evaluations'] as List<dynamic>? ?? const <dynamic>[];
    return AiEssayEvaluation(
      evaluationId: documentId ?? map['evaluationId'] as String? ?? '',
      submissionId: map['submissionId'] as String? ?? '',
      quizId: map['quizId'] as String? ?? '',
      sessionId: map['sessionId'] as String? ?? '',
      classId: map['classId'] as String? ?? '',
      teacherId: map['teacherId'] as String? ?? '',
      studentId: map['studentId'] as String? ?? '',
      questionId: map['questionId'] as String? ?? '',
      rubricId: map['rubricId'] as String? ?? '',
      rubricVersion: (map['rubricVersion'] as num?)?.toInt() ?? 1,
      maximumMarks: (map['maximumMarks'] as num?)?.toDouble() ?? 1.0,
      evaluations: rawEvals
          .map(
            (dynamic e) => AiCriterionEvaluation.fromMap(
              (e as Map<dynamic, dynamic>).cast<String, dynamic>(),
            ),
          )
          .toList(growable: false),
      proposedTotalMarks:
          (map['proposedTotalMarks'] as num?)?.toDouble() ?? 0.0,
      generalFeedback: map['generalFeedback'] as String? ?? '',
      provider: map['provider'] as String? ?? '',
      model: map['model'] as String? ?? '',
      promptVersion: map['promptVersion'] as String? ?? '',
      evaluatedAt: parseFirestoreDateTime(map['evaluatedAt']),
      teacherApprovalStatus: AiGradingJobStatus.fromStorage(
        map['teacherApprovalStatus'] as String?,
      ),
      approvedBy: map['approvedBy'] as String?,
      approvedAt: parseFirestoreDateTime(map['approvedAt']),
      finalMarks: (map['finalMarks'] as num?)?.toDouble(),
      teacherFeedbackNote: map['teacherFeedbackNote'] as String?,
    );
  }
}
