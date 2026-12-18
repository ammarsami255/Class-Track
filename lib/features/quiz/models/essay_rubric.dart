import '../../../core/utils/firestore_helpers.dart';

/// Authorship origin of an Essay question's grading rubric.
enum RubricSource {
  manual,
  aiSuggestedEdited;

  String get storageValue => switch (this) {
    RubricSource.manual => 'manual',
    RubricSource.aiSuggestedEdited => 'ai_suggested_edited',
  };

  static RubricSource fromStorage(String? value) {
    return value == 'ai_suggested_edited'
        ? RubricSource.aiSuggestedEdited
        : RubricSource.manual;
  }
}

/// Lifecycle status of a versioned `essay_rubrics/{rubricId}` document.
enum RubricStatus {
  approved,
  archived;

  String get storageValue => switch (this) {
    RubricStatus.approved => 'approved',
    RubricStatus.archived => 'archived',
  };

  static RubricStatus fromStorage(String? value) {
    return value == 'archived' ? RubricStatus.archived : RubricStatus.approved;
  }
}

/// Single independent criterion inside a teacher-approved Essay rubric.
class RubricCriterion {
  final String criterionId;
  final String title;
  final String description;
  final double maxMarks;
  final int order;

  const RubricCriterion({
    required this.criterionId,
    required this.title,
    this.description = '',
    required this.maxMarks,
    required this.order,
  });

  RubricCriterion copyWith({
    String? criterionId,
    String? title,
    String? description,
    double? maxMarks,
    int? order,
  }) {
    return RubricCriterion(
      criterionId: criterionId ?? this.criterionId,
      title: title ?? this.title,
      description: description ?? this.description,
      maxMarks: maxMarks ?? this.maxMarks,
      order: order ?? this.order,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'criterionId': criterionId,
      'title': title,
      'description': description,
      'maxMarks': maxMarks,
      'order': order,
    };
  }

  factory RubricCriterion.fromMap(
    Map<String, dynamic> map, {
    int fallbackOrder = 0,
  }) {
    final String rawId = (map['criterionId'] as String? ?? '').trim();
    return RubricCriterion(
      criterionId: rawId.isNotEmpty
          ? rawId
          : 'criterion_${(fallbackOrder + 1).toString().padLeft(3, '0')}',
      title: (map['title'] as String? ?? '').trim(),
      description: (map['description'] as String? ?? '').trim(),
      maxMarks: (map['maxMarks'] as num?)?.toDouble() ?? 1.0,
      order: (map['order'] as num?)?.toInt() ?? fallbackOrder,
    );
  }
}

/// Versioned, teacher-approved Rubric stored in `essay_rubrics/{rubricId}`.
class EssayRubric {
  final String rubricId;
  final String quizId;
  final String questionId;
  final String classId;
  final String teacherId;
  final int version;
  final double maximumMarks;
  final String? modelAnswer;
  final List<RubricCriterion> criteria;
  final RubricSource source;
  final RubricStatus status;
  final String approvedBy;
  final DateTime? approvedAt;
  final DateTime? createdAt;

  const EssayRubric({
    required this.rubricId,
    required this.quizId,
    required this.questionId,
    required this.classId,
    required this.teacherId,
    required this.version,
    required this.maximumMarks,
    this.modelAnswer,
    required this.criteria,
    this.source = RubricSource.manual,
    this.status = RubricStatus.approved,
    required this.approvedBy,
    this.approvedAt,
    this.createdAt,
  });

  static String buildVersionedId({
    required String quizId,
    required String questionId,
    required int version,
  }) {
    return '${quizId}_${questionId}_v$version';
  }

  double get criteriaMarksSum => criteria.fold<double>(
    0.0,
    (double sum, RubricCriterion c) => sum + c.maxMarks,
  );

  EssayRubric copyWith({
    String? rubricId,
    String? quizId,
    String? questionId,
    String? classId,
    String? teacherId,
    int? version,
    double? maximumMarks,
    String? modelAnswer,
    List<RubricCriterion>? criteria,
    RubricSource? source,
    RubricStatus? status,
    String? approvedBy,
    DateTime? approvedAt,
    DateTime? createdAt,
  }) {
    return EssayRubric(
      rubricId: rubricId ?? this.rubricId,
      quizId: quizId ?? this.quizId,
      questionId: questionId ?? this.questionId,
      classId: classId ?? this.classId,
      teacherId: teacherId ?? this.teacherId,
      version: version ?? this.version,
      maximumMarks: maximumMarks ?? this.maximumMarks,
      modelAnswer: modelAnswer ?? this.modelAnswer,
      criteria: criteria ?? this.criteria,
      source: source ?? this.source,
      status: status ?? this.status,
      approvedBy: approvedBy ?? this.approvedBy,
      approvedAt: approvedAt ?? this.approvedAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'rubricId': rubricId,
      'quizId': quizId,
      'questionId': questionId,
      'classId': classId,
      'teacherId': teacherId,
      'version': version,
      'maximumMarks': maximumMarks,
      if (modelAnswer != null && modelAnswer!.trim().isNotEmpty)
        'modelAnswer': modelAnswer!.trim(),
      'criteria': criteria
          .map((RubricCriterion c) => c.toMap())
          .toList(growable: false),
      'source': source.storageValue,
      'status': status.storageValue,
      'approvedBy': approvedBy,
      if (approvedAt != null) 'approvedAt': approvedAt!.toIso8601String(),
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
    };
  }

  factory EssayRubric.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final List<dynamic> rawCriteria =
        map['criteria'] as List<dynamic>? ?? const <dynamic>[];
    final List<RubricCriterion> parsedCriteria = List<RubricCriterion>.generate(
      rawCriteria.length,
      (int i) => RubricCriterion.fromMap(
        (rawCriteria[i] as Map<dynamic, dynamic>).cast<String, dynamic>(),
        fallbackOrder: i,
      ),
    );
    parsedCriteria.sort((RubricCriterion a, RubricCriterion b) => a.order.compareTo(b.order));

    return EssayRubric(
      rubricId: documentId ?? map['rubricId'] as String? ?? '',
      quizId: map['quizId'] as String? ?? '',
      questionId: map['questionId'] as String? ?? '',
      classId: map['classId'] as String? ?? '',
      teacherId: map['teacherId'] as String? ?? '',
      version: (map['version'] as num?)?.toInt() ?? 1,
      maximumMarks: (map['maximumMarks'] as num?)?.toDouble() ?? 1.0,
      modelAnswer: map['modelAnswer'] as String?,
      criteria: parsedCriteria,
      source: RubricSource.fromStorage(map['source'] as String?),
      status: RubricStatus.fromStorage(map['status'] as String?),
      approvedBy: map['approvedBy'] as String? ?? '',
      approvedAt: parseFirestoreDateTime(map['approvedAt']),
      createdAt: parseFirestoreDateTime(map['createdAt']),
    );
  }
}
