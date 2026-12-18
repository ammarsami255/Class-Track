import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../models/ai_essay_evaluation.dart';
import '../models/quiz.dart';
import '../models/quiz_question.dart';
import '../models/quiz_submission.dart';
import '../viewmodels/location_quiz_viewmodel.dart';
import '../viewmodels/quiz_result_viewmodel.dart';

/// Feature 12 — Adaptive Quiz Result & Per-Question Feedback Screen
/// displaying dynamic marks, pass/fail or manual-review state, distance/time
/// verification metadata, and question-by-question answers/explanations.
class QuizResultScreen extends StatefulWidget {
  final QuizResultArgs args;

  const QuizResultScreen({super.key, required this.args});

  @override
  State<QuizResultScreen> createState() => _QuizResultScreenState();
}

class _QuizResultScreenState extends State<QuizResultScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _tryReadViewModel()?.initialize(widget.args);
    });
  }

  @override
  void didUpdateWidget(covariant QuizResultScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.args.submission.submissionId !=
            widget.args.submission.submissionId ||
        oldWidget.args.isPreviewMode != widget.args.isPreviewMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _tryReadViewModel()?.initialize(widget.args);
      });
    }
  }

  QuizResultViewModel? _tryReadViewModel() {
    try {
      return context.read<QuizResultViewModel>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  QuizResultViewModel? _tryWatchViewModel(BuildContext context) {
    try {
      return context.watch<QuizResultViewModel>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  String _formatSubmittedTime(DateTime dateTime) {
    final DateTime local = dateTime.toLocal();
    final String hh = local.hour.toString().padLeft(2, '0');
    final String mm = local.minute.toString().padLeft(2, '0');
    final String ss = local.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final QuizResultViewModel? resultVm = _tryWatchViewModel(context);
    final QuizSubmission? vmSub = resultVm?.liveSubmission;
    final QuizSubmission submission =
        (vmSub != null &&
            vmSub.submissionId == widget.args.submission.submissionId)
        ? vmSub
        : widget.args.submission;
    final Quiz quiz = widget.args.quiz;
    final bool pendingReview = submission.hasPendingManualReview;
    final AiGradingJobStatus? summaryAiStatus = resultVm?.summaryAiStatus;

    final String statusLabel;
    if (widget.args.isPreviewMode) {
      statusLabel = submission.passed ? 'PREVIEW · PASSED' : 'PREVIEW · BELOW PASS';
    } else if (pendingReview) {
      statusLabel = 'PRESENT · PENDING REVIEW';
    } else if (submission.passed) {
      statusLabel = 'PRESENT · VERIFIED';
    } else {
      statusLabel = 'RECORDED · BELOW PASS';
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: _StickyResultFooter(
        isPreviewMode: widget.args.isPreviewMode,
        customReturnLabel: widget.args.returnButtonLabel,
        onReturnPressed: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            _ResultHeader(
              studentName: submission.studentName,
              studentAcademicId: submission.studentAcademicId,
              courseCode: widget.args.classSummary.courseCode,
              courseName: widget.args.classSummary.courseName,
              quizTitle: quiz.title,
              isPreviewMode: widget.args.isPreviewMode,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.pageX,
                  AppSpacing.md,
                  AppSpacing.pageX,
                  AppSpacing.lg,
                ),
                children: <Widget>[
                  // Summary Score Card
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: AppRadii.lgRadius,
                      border: Border.all(color: AppColors.outlineVariant),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Wrap(
                                      spacing: AppSpacing.xs,
                                      runSpacing: AppSpacing.xs,
                                      children: <Widget>[
                                        if (pendingReview)
                                          AppStatusBadge(
                                            label: statusLabel,
                                            tone: AppStatusTone.primary,
                                          )
                                        else
                                          AppStatusBadge(
                                            label: statusLabel,
                                            tone: submission.passed
                                                ? AppStatusTone.success
                                                : AppStatusTone.error,
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Text(
                                    '${submission.percentage.round()}%',
                                    style: AppTypography.titleMd.tabular
                                        .copyWith(
                                          color: pendingReview
                                              ? AppColors.primary
                                              : (submission.passed
                                                    ? AppColors.onSuccessContainer
                                                    : AppColors.error),
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                '${formatQuizMarks(submission.earnedMarks)} / ${formatQuizMarks(submission.totalMarks)} pts',
                                style: AppTypography.headlineLg.tabular
                                    .copyWith(fontSize: 34, height: 1.1),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                pendingReview
                                    ? 'Auto-graded: ${formatQuizMarks(submission.earnedMarks)} / ${formatQuizMarks(submission.autoGradedMaxMarks)} pts · Essay response pending instructor grading'
                                    : '${submission.score} of ${submission.totalQuestions} questions correct · Pass threshold ${submission.passingScorePercent.round()}%',
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                              if (pendingReview && !widget.args.isPreviewMode) ...<Widget>[
                                const SizedBox(height: AppSpacing.sm),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(AppSpacing.sm),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryContainer,
                                    borderRadius: AppRadii.mdRadius,
                                    border: Border.all(
                                      color: AppColors.outlineVariant,
                                    ),
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      const Icon(
                                        Icons.hourglass_top_rounded,
                                        size: 16,
                                        color: AppColors.primary,
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Expanded(
                                        child: Text(
                                          summaryAiStatus?.studentStatusLabel ??
                                              'Pending teacher approval · Final essay grade appears once approved.',
                                          style: AppTypography.bodySm.copyWith(
                                            color: AppColors.onPrimaryContainer,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: AppColors.outlineVariant,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    const Text(
                                      'Location',
                                      style: AppTypography.bodySm,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      widget.args.isPreviewMode
                                          ? 'Preview Mode'
                                          : (widget.args.distanceMeters != null
                                                ? '${widget.args.distanceMeters!.round()}m away'
                                                : 'Verified'),
                                      style: AppTypography.labelLg.tabular,
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 32,
                                color: AppColors.outlineVariant,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    const Text(
                                      'Submitted',
                                      style: AppTypography.bodySm,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _formatSubmittedTime(
                                        submission.submittedAt,
                                      ),
                                      style: AppTypography.labelLg.tabular,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  const Text(
                    'Question Breakdown',
                    style: AppTypography.titleLg,
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  if (widget.args.questions.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: AppRadii.lgRadius,
                        border: Border.all(color: AppColors.outlineVariant),
                      ),
                      child: Text(
                        'Detailed question breakdown is unavailable for this submission.',
                        style: AppTypography.bodySm,
                      ),
                    )
                  else
                    ...List<Widget>.generate(widget.args.questions.length, (
                      int index,
                    ) {
                      final QuizQuestion question =
                          widget.args.questions[index];
                      final QuizQuestionAnswer? answer = submission
                          .answerForQuestion(
                            question.questionId,
                            fallbackIndex: index,
                          );
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: _QuestionReviewCard(
                          index: index,
                          question: question,
                          answer: answer,
                          isPreviewMode: widget.args.isPreviewMode,
                          aiJobStatus:
                              resultVm?.aiJobFor(question.questionId)?.status,
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultHeader extends StatelessWidget {
  final String studentName;
  final String studentAcademicId;
  final String courseCode;
  final String courseName;
  final String quizTitle;
  final bool isPreviewMode;

  const _ResultHeader({
    required this.studentName,
    required this.studentAcademicId,
    required this.courseCode,
    required this.courseName,
    required this.quizTitle,
    required this.isPreviewMode,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageX,
        AppSpacing.md,
        AppSpacing.pageX,
        AppSpacing.md,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surfaceElevated,
        border: Border(bottom: BorderSide(color: AppColors.outline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text('Quiz Result', style: AppTypography.headlineLg),
              ),
              if (isPreviewMode)
                const AppStatusBadge(
                  label: 'PREVIEW',
                  tone: AppStatusTone.primary,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$studentName · $studentAcademicId',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodyMd.tabular,
          ),
          const SizedBox(height: 2),
          Text(
            '$courseCode · $quizTitle · $courseName',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySm,
          ),
        ],
      ),
    );
  }
}

class _QuestionReviewCard extends StatelessWidget {
  final int index;
  final QuizQuestion question;
  final QuizQuestionAnswer? answer;
  final bool isPreviewMode;
  final AiGradingJobStatus? aiJobStatus;

  const _QuestionReviewCard({
    required this.index,
    required this.question,
    required this.answer,
    this.isPreviewMode = false,
    this.aiJobStatus,
  });

  @override
  Widget build(BuildContext context) {
    final bool pendingReview = answer != null
        ? answer!.requiresManualReview
        : question.type == QuizQuestionType.essay;
    final bool isCorrect = !pendingReview && answer?.isCorrect == true;
    final bool isPartiallyCorrect =
        !pendingReview && answer?.isPartiallyCorrect == true;

    final IconData statusIcon = pendingReview
        ? Icons.hourglass_top_rounded
        : (isCorrect
              ? Icons.check_circle_rounded
              : (isPartiallyCorrect
                    ? Icons.adjust_rounded
                    : Icons.cancel_rounded));
    final Color statusColor = pendingReview
        ? AppColors.primary
        : (isCorrect
              ? AppColors.onSuccessContainer
              : (isPartiallyCorrect ? AppColors.info : AppColors.error));

    final String studentAnswerText =
        answer?.describeStudentAnswer(question) ?? 'No answer recorded';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lgRadius,
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(statusIcon, size: 18, color: statusColor),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Q${index + 1} · ${question.type.displayLabel}',
                  style: AppTypography.labelLg,
                ),
              ),
              Text(
                pendingReview
                    ? 'Pending / ${formatQuizMarks(question.points)} pts'
                    : '${formatQuizMarks(answer?.earnedMarks ?? 0)} / ${formatQuizMarks(question.points)} pts',
                style: AppTypography.labelMd.tabular.copyWith(
                  color: statusColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),

          if (question.title.trim().isNotEmpty) ...<Widget>[
            Text(question.title.trim(), style: AppTypography.titleMd),
            const SizedBox(height: 2),
          ],
          Text(question.prompt, style: AppTypography.bodyMd),
          const SizedBox(height: AppSpacing.sm),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: AppRadii.mdRadius,
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Your Answer',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(studentAnswerText, style: AppTypography.bodyMd),
                if (pendingReview &&
                    isPreviewMode &&
                    question.sampleAnswer?.trim().isNotEmpty == true) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Reference Guide: ${question.sampleAnswer!.trim()}',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSecondaryContainer,
                    ),
                  ),
                ] else if (pendingReview && !isPreviewMode) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    aiJobStatus?.studentStatusLabel ??
                        'Pending teacher approval',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                ] else if (!pendingReview &&
                    !isCorrect &&
                    question.type != QuizQuestionType.essay) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Correct Answer: ${question.describeCorrectAnswer()}',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSuccessContainer,
                    ),
                  ),
                ] else if (!pendingReview &&
                    question.type == QuizQuestionType.essay &&
                    question.sampleAnswer?.trim().isNotEmpty == true) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Model Answer: ${question.sampleAnswer!.trim()}',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSuccessContainer,
                    ),
                  ),
                ],
              ],
            ),
          ),

          if (!pendingReview &&
              answer?.teacherFeedback?.trim().isNotEmpty == true) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.infoContainer,
                borderRadius: AppRadii.mdRadius,
                border: Border.all(color: AppColors.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Instructor-Approved Feedback',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.onInfoContainer,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    answer!.teacherFeedback!.trim(),
                    style: AppTypography.bodySm,
                  ),
                ],
              ),
            ),
          ],

          if (!pendingReview &&
              answer != null &&
              answer!.approvedCriteriaFeedback.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Approved Rubric Breakdown',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            ...answer!.approvedCriteriaFeedback.map((
              AiCriterionEvaluation criterion,
            ) {
              final AiCriterionResult eff = criterion.effectiveResult;
              final AppStatusTone tone = switch (eff) {
                AiCriterionResult.yes => AppStatusTone.success,
                AiCriterionResult.partial => AppStatusTone.primary,
                AiCriterionResult.no => AppStatusTone.error,
              };
              return Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: AppRadii.mdRadius,
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            criterion.title,
                            style: AppTypography.labelLg,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        AppStatusBadge(label: eff.displayLabel, tone: tone),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          '${formatQuizMarks(criterion.finalAwardMarks)}/${formatQuizMarks(criterion.maxMarks)}',
                          style: AppTypography.labelMd.tabular.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    if (criterion.explanation.trim().isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        criterion.explanation.trim(),
                        style: AppTypography.bodySm,
                      ),
                    ],
                    if (criterion.evidence.trim().isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        'Evidence: "${criterion.evidence.trim()}"',
                        style: AppTypography.bodySm.copyWith(
                          color: AppColors.onInfoContainer,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                    if (criterion.missingConcepts.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        'Missing: ${criterion.missingConcepts.join(', ')}',
                        style: AppTypography.bodySm.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],

          if (question.explanation?.trim().isNotEmpty == true) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.lightbulb_outline,
                    size: 15,
                    color: AppColors.onSecondaryContainer,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    question.explanation!.trim(),
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StickyResultFooter extends StatelessWidget {
  final bool isPreviewMode;
  final String? customReturnLabel;
  final VoidCallback onReturnPressed;

  const _StickyResultFooter({
    required this.isPreviewMode,
    this.customReturnLabel,
    required this.onReturnPressed,
  });

  @override
  Widget build(BuildContext context) {
    final String label =
        customReturnLabel ??
        (isPreviewMode ? 'Back to Quiz Editor' : 'Return to Classes');
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageX,
            AppSpacing.md,
            AppSpacing.pageX,
            AppSpacing.md,
          ),
          child: AppPrimaryButton(
            label: label,
            onPressed: onReturnPressed,
          ),
        ),
      ),
    );
  }
}
