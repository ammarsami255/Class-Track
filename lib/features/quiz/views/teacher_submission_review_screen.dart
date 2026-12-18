import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../models/ai_essay_evaluation.dart';
import '../models/quiz.dart';
import '../models/quiz_question.dart';
import '../models/quiz_submission.dart';
import '../viewmodels/submission_review_viewmodel.dart';

/// Instructor review screen displaying all submitted answers for a student and
/// letting the teacher mark answers (especially essay questions) Right or False.
class TeacherSubmissionReviewScreen extends StatefulWidget {
  final SubmissionReviewArgs args;

  const TeacherSubmissionReviewScreen({super.key, required this.args});

  @override
  State<TeacherSubmissionReviewScreen> createState() =>
      _TeacherSubmissionReviewScreenState();
}

class _TeacherSubmissionReviewScreenState
    extends State<TeacherSubmissionReviewScreen> {
  SubmissionReviewViewModel? _viewModel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final SubmissionReviewViewModel vm =
          context.read<SubmissionReviewViewModel>();
      _viewModel = vm;
      vm.initialize(widget.args);
    });
  }

  @override
  void dispose() {
    _viewModel?.clear(notify: false);
    super.dispose();
  }

  String _formatTime(DateTime dt) {
    final DateTime local = dt.toLocal();
    final String hh = local.hour.toString().padLeft(2, '0');
    final String mm = local.minute.toString().padLeft(2, '0');
    final String ss = local.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final SubmissionReviewViewModel viewModel =
        context.watch<SubmissionReviewViewModel>();
    final QuizSubmission submission =
        viewModel.submission ?? widget.args.submission;
    final Quiz? quiz = viewModel.quiz ?? widget.args.quiz;

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: _StickyReviewFooter(
        onBackPressed: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            _ReviewHeader(
              studentName: submission.studentName,
              studentAcademicId: submission.studentAcademicId,
              courseCode: widget.args.classSummary.courseCode,
              quizTitle: quiz?.title ?? 'Quiz Answers & Review',
              onBackPressed: () => Navigator.of(context).pop(),
            ),
            Expanded(child: _buildBody(viewModel, submission)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    SubmissionReviewViewModel viewModel,
    QuizSubmission submission,
  ) {
    if (viewModel.isLoading && viewModel.questions.isEmpty) {
      return const AppLoadingView(message: 'Loading submitted answers...');
    }

    final bool pendingReview = submission.hasPendingManualReview;
    final String statusLabel = pendingReview
        ? 'PENDING REVIEW'
        : (submission.passed ? 'PASSED' : 'BELOW PASS');

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageX,
        AppSpacing.md,
        AppSpacing.pageX,
        AppSpacing.lg,
      ),
      children: <Widget>[
        if (viewModel.errorMessage != null) ...<Widget>[
          AppErrorBanner(message: viewModel.errorMessage!),
          const SizedBox(height: AppSpacing.md),
        ],

        // Score Summary Card
        Container(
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
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: pendingReview
                          ? AppStatusBadge(
                              label: statusLabel,
                              tone: AppStatusTone.primary,
                            )
                          : AppStatusBadge(
                              label: statusLabel,
                              tone: submission.passed
                                  ? AppStatusTone.success
                                  : AppStatusTone.error,
                            ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    '${submission.percentage.round()}%',
                    style: AppTypography.titleMd.tabular.copyWith(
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
                style: AppTypography.headlineLg.tabular.copyWith(
                  fontSize: 30,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                pendingReview
                    ? 'Essay response pending review · Tap Right or False below'
                    : '${submission.score} of ${submission.totalQuestions} correct · Submitted ${_formatTime(submission.submittedAt)}',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        const Text('Submitted Answers', style: AppTypography.titleLg),
        if (viewModel.errorMessage != null) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.errorContainer,
              borderRadius: AppRadii.mdRadius,
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Text(
              viewModel.errorMessage!,
              style: AppTypography.bodySm.copyWith(
                color: AppColors.onErrorContainer,
              ),
            ),
          ),
        ] else if (viewModel.actionMessage != null) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.infoContainer,
              borderRadius: AppRadii.mdRadius,
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Text(
              viewModel.actionMessage!,
              style: AppTypography.bodySm.copyWith(
                color: AppColors.onInfoContainer,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),

        if (viewModel.questions.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadii.lgRadius,
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: const Text(
              'No question answers were found for this submission.',
              style: AppTypography.bodySm,
            ),
          )
        else
          ...List<Widget>.generate(viewModel.questions.length, (int index) {
            final QuizQuestion question = viewModel.questions[index];
            final QuizQuestionAnswer? answer = submission.answerForQuestion(
              question.questionId,
              fallbackIndex: index,
            );
            final bool anyBusy =
                viewModel.gradingQuestionId != null ||
                viewModel.actionQuestionId != null;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _SubmissionQuestionReviewCard(
                index: index,
                question: question,
                answer: answer,
                isSaving: viewModel.gradingQuestionId == question.questionId,
                isBusy: anyBusy,
                aiJob: viewModel.aiJobFor(question.questionId),
                aiEvaluation: viewModel.aiEvaluationFor(question.questionId),
                isActionBusy: viewModel.actionQuestionId == question.questionId,
                effectiveResultForCriterion: (AiCriterionEvaluation c) =>
                    viewModel.effectiveCriterionResult(question.questionId, c),
                previewFinalMarks: viewModel.previewFinalMarksFor(
                  question.questionId,
                ),
                initialTeacherNote: viewModel.teacherFeedbackNoteFor(
                  question.questionId,
                ),
                onTeacherNoteChanged: (String note) =>
                    viewModel.setTeacherFeedbackNote(
                      questionId: question.questionId,
                      note: note,
                    ),
                onCriterionOverride:
                    (String criterionId, AiCriterionResult result) =>
                        viewModel.setCriterionOverride(
                          questionId: question.questionId,
                          criterionId: criterionId,
                          result: result,
                        ),
                onApproveAi: () => viewModel.approveAiEvaluation(
                  questionId: question.questionId,
                ),
                onRejectAi: () => viewModel.rejectAiEvaluation(
                  questionId: question.questionId,
                ),
                onRequestReevaluation: () => viewModel.requestAiReevaluation(
                  questionId: question.questionId,
                ),
                onMarkRight: () => viewModel.gradeQuestion(
                  questionId: question.questionId,
                  isCorrect: true,
                ),
                onMarkFalse: () => viewModel.gradeQuestion(
                  questionId: question.questionId,
                  isCorrect: false,
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _ReviewHeader extends StatelessWidget {
  final String studentName;
  final String studentAcademicId;
  final String courseCode;
  final String quizTitle;
  final VoidCallback onBackPressed;

  const _ReviewHeader({
    required this.studentName,
    required this.studentAcademicId,
    required this.courseCode,
    required this.quizTitle,
    required this.onBackPressed,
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
              InkWell(
                onTap: onBackPressed,
                borderRadius: AppRadii.smRadius,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.xs,
                    horizontal: AppSpacing.xs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.arrow_back,
                        size: 20,
                        color: AppColors.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        courseCode,
                        style: AppTypography.titleMd.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  quizTitle,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '$studentName · $studentAcademicId',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.titleLg.tabular,
          ),
        ],
      ),
    );
  }
}

class _SubmissionQuestionReviewCard extends StatelessWidget {
  final int index;
  final QuizQuestion question;
  final QuizQuestionAnswer? answer;
  final bool isSaving;
  final bool isBusy;
  final AiGradingJob? aiJob;
  final AiEssayEvaluation? aiEvaluation;
  final bool isActionBusy;
  final AiCriterionResult Function(AiCriterionEvaluation)
      effectiveResultForCriterion;
  final double previewFinalMarks;
  final String initialTeacherNote;
  final ValueChanged<String> onTeacherNoteChanged;
  final void Function(String criterionId, AiCriterionResult result)
      onCriterionOverride;
  final VoidCallback onApproveAi;
  final VoidCallback onRejectAi;
  final VoidCallback onRequestReevaluation;
  final VoidCallback onMarkRight;
  final VoidCallback onMarkFalse;

  const _SubmissionQuestionReviewCard({
    required this.index,
    required this.question,
    required this.answer,
    required this.isSaving,
    required this.isBusy,
    required this.aiJob,
    required this.aiEvaluation,
    required this.isActionBusy,
    required this.effectiveResultForCriterion,
    required this.previewFinalMarks,
    required this.initialTeacherNote,
    required this.onTeacherNoteChanged,
    required this.onCriterionOverride,
    required this.onApproveAi,
    required this.onRejectAi,
    required this.onRequestReevaluation,
    required this.onMarkRight,
    required this.onMarkFalse,
  });

  @override
  Widget build(BuildContext context) {
    final bool pendingReview = answer != null
        ? answer!.requiresManualReview
        : question.type == QuizQuestionType.essay;
    final bool isCorrect = !pendingReview && answer?.isCorrect == true;
    final bool isPartiallyCorrect =
        !pendingReview && answer?.isPartiallyCorrect == true;
    final bool isMarkedFalse =
        !pendingReview && answer?.isCorrect == false;
    final double maxMarks =
        (answer != null && answer!.maxMarks > 0) ? answer!.maxMarks : question.points;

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
        answer?.describeStudentAnswer(question) ?? 'No answer provided';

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
                    ? 'Pending / ${formatQuizMarks(maxMarks)} pts'
                    : '${formatQuizMarks(answer?.earnedMarks ?? 0)} / ${formatQuizMarks(maxMarks)} pts',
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
                  'Student Answer',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(studentAnswerText, style: AppTypography.bodyMd),
                if (question.type == QuizQuestionType.essay &&
                    question.sampleAnswer?.trim().isNotEmpty == true) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Reference Guide: ${question.sampleAnswer!.trim()}',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSecondaryContainer,
                    ),
                  ),
                ] else if (question.type != QuizQuestionType.essay) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Correct Answer: ${question.describeCorrectAnswer()}',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSuccessContainer,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          if (question.type == QuizQuestionType.essay &&
              (aiEvaluation != null || aiJob != null)) ...<Widget>[
            _AiEssaySection(
              question: question,
              aiJob: aiJob,
              aiEvaluation: aiEvaluation,
              isBusy: isBusy,
              isActionBusy: isActionBusy,
              effectiveResultForCriterion: effectiveResultForCriterion,
              previewFinalMarks: previewFinalMarks,
              initialTeacherNote: initialTeacherNote,
              onTeacherNoteChanged: onTeacherNoteChanged,
              onCriterionOverride: onCriterionOverride,
              onApproveAi: onApproveAi,
              onRejectAi: onRejectAi,
              onRequestReevaluation: onRequestReevaluation,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Manual Override (Right / False)',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
          ],

          // Right / False grading controls
          Row(
            children: <Widget>[
              Expanded(
                child: _GradeChoiceButton(
                  label: 'Right (+${formatQuizMarks(maxMarks)})',
                  icon: Icons.check_rounded,
                  isSelected: !pendingReview && isCorrect,
                  selectedFill: AppColors.successButton,
                  isLoading: isSaving,
                  onPressed: isBusy ? null : onMarkRight,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _GradeChoiceButton(
                  label: 'False (0)',
                  icon: Icons.close_rounded,
                  isSelected: isMarkedFalse,
                  selectedFill: AppColors.destructiveButton,
                  isLoading: false,
                  onPressed: isBusy ? null : onMarkFalse,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AiEssaySection extends StatelessWidget {
  final QuizQuestion question;
  final AiGradingJob? aiJob;
  final AiEssayEvaluation? aiEvaluation;
  final bool isBusy;
  final bool isActionBusy;
  final AiCriterionResult Function(AiCriterionEvaluation)
      effectiveResultForCriterion;
  final double previewFinalMarks;
  final String initialTeacherNote;
  final ValueChanged<String> onTeacherNoteChanged;
  final void Function(String criterionId, AiCriterionResult result)
      onCriterionOverride;
  final VoidCallback onApproveAi;
  final VoidCallback onRejectAi;
  final VoidCallback onRequestReevaluation;

  const _AiEssaySection({
    required this.question,
    required this.aiJob,
    required this.aiEvaluation,
    required this.isBusy,
    required this.isActionBusy,
    required this.effectiveResultForCriterion,
    required this.previewFinalMarks,
    required this.initialTeacherNote,
    required this.onTeacherNoteChanged,
    required this.onCriterionOverride,
    required this.onApproveAi,
    required this.onRejectAi,
    required this.onRequestReevaluation,
  });

  AppStatusTone _toneForStatus(AiGradingJobStatus status) {
    return switch (status) {
      AiGradingJobStatus.approved => AppStatusTone.success,
      AiGradingJobStatus.awaitingTeacherApproval => AppStatusTone.info,
      AiGradingJobStatus.pending ||
      AiGradingJobStatus.processing ||
      AiGradingJobStatus.requiresReview => AppStatusTone.primary,
      AiGradingJobStatus.rejected ||
      AiGradingJobStatus.failed => AppStatusTone.error,
    };
  }

  @override
  Widget build(BuildContext context) {
    final AiEssayEvaluation? eval = aiEvaluation;
    final AiGradingJob? job = aiJob;
    final bool hasRubric =
        (question.rubricId != null && question.rubricId!.isNotEmpty) ||
        question.rubric != null;

    if (eval == null && job != null) {
      final bool isFailed =
          job.status == AiGradingJobStatus.failed ||
          job.status == AiGradingJobStatus.requiresReview;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: AppRadii.mdRadius,
          border: Border.all(color: AppColors.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                const Text('AI Grading Worker', style: AppTypography.labelLg),
                AppStatusBadge(
                  label: job.status.teacherBadgeLabel,
                  tone: _toneForStatus(job.status),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              isFailed
                  ? (job.errorMessage?.trim().isNotEmpty == true
                        ? job.errorMessage!
                        : 'AI evaluation failed. Grade manually or re-evaluate.')
                  : 'Queued for local AI grading worker (run npm start in backend/ai-grading).',
              style: AppTypography.bodySm.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            if (isFailed && hasRubric) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              AppSecondaryButton(
                label: isActionBusy ? 'Queueing...' : 'Re-evaluate with AI',
                onPressed: isBusy ? null : onRequestReevaluation,
              ),
            ],
          ],
        ),
      );
    }

    if (eval == null) {
      return const SizedBox.shrink();
    }

    if (eval.teacherApprovalStatus == AiGradingJobStatus.rejected) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.errorContainer,
          borderRadius: AppRadii.mdRadius,
          border: Border.all(color: AppColors.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const AppStatusBadge(
              label: 'AI PROPOSAL REJECTED',
              tone: AppStatusTone.error,
            ),
            const SizedBox(height: 6),
            Text(
              eval.teacherFeedbackNote?.trim().isNotEmpty == true
                  ? eval.teacherFeedbackNote!
                  : 'You rejected this AI proposal. Grade manually or request re-evaluation.',
              style: AppTypography.bodySm.copyWith(
                color: AppColors.onErrorContainer,
              ),
            ),
            if (hasRubric) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              AppSecondaryButton(
                label: isActionBusy ? 'Queueing...' : 'Re-evaluate with AI',
                onPressed: isBusy ? null : onRequestReevaluation,
              ),
            ],
          ],
        ),
      );
    }

    final bool isApproved =
        eval.teacherApprovalStatus == AiGradingJobStatus.approved;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: AppRadii.mdRadius,
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'AI Rubric Evaluation (v${eval.rubricVersion})',
                      style: AppTypography.titleMd,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Proposed ${formatQuizMarks(eval.proposedTotalMarks)} / ${formatQuizMarks(eval.maximumMarks)} · Final ${formatQuizMarks(previewFinalMarks)} / ${formatQuizMarks(eval.maximumMarks)} pts',
                      style: AppTypography.labelMd.tabular.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              AppStatusBadge(
                label: isApproved ? 'APPROVED' : 'AWAITING APPROVAL',
                tone: isApproved ? AppStatusTone.success : AppStatusTone.info,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          ...eval.evaluations.map((AiCriterionEvaluation criterion) {
            final AiCriterionResult effective = effectiveResultForCriterion(
              criterion,
            );
            final double awarded = effective.marksFor(criterion.maxMarks);
            final bool overridden = effective != criterion.result;

            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: AppSpacing.xs),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.surface,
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
                      Text(
                        '${formatQuizMarks(awarded)} / ${formatQuizMarks(criterion.maxMarks)} pts',
                        style: AppTypography.labelMd.tabular.copyWith(
                          color: overridden
                              ? AppColors.primary
                              : AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: AiCriterionResult.values.map((
                      AiCriterionResult option,
                    ) {
                      final bool selected = effective == option;
                      final Color fill = switch (option) {
                        AiCriterionResult.yes =>
                          selected
                              ? AppColors.successButton
                              : AppColors.secondaryButtonDisabled,
                        AiCriterionResult.partial =>
                          selected
                              ? AppColors.primary
                              : AppColors.secondaryButtonDisabled,
                        AiCriterionResult.no =>
                          selected
                              ? AppColors.destructiveButton
                              : AppColors.secondaryButtonDisabled,
                      };
                      final Color fg = (selected &&
                              option == AiCriterionResult.partial)
                          ? AppColors.onPrimary
                          : (selected
                                ? AppColors.onSecondary
                                : AppColors.onSurfaceVariant);

                      return ElevatedButton(
                        onPressed: isBusy
                            ? null
                            : () => onCriterionOverride(
                                  criterion.criterionId,
                                  option,
                                ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: fill,
                          foregroundColor: fg,
                          disabledBackgroundColor: fill,
                          disabledForegroundColor: fg,
                          elevation: 0,
                          shadowColor: Colors.transparent,
                          surfaceTintColor: Colors.transparent,
                          side: BorderSide.none,
                          minimumSize: const Size(64, 34),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.smRadius,
                          ),
                        ),
                        child: Text(
                          option.displayLabel,
                          style: AppTypography.labelSm.copyWith(
                            color: fg,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      );
                    }).toList(growable: false),
                  ),
                  if (criterion.explanation.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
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

          if (eval.generalFeedback.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'AI Summary: ${eval.generalFeedback.trim()}',
              style: AppTypography.bodySm.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),

          TextFormField(
            key: ValueKey<String>('teacher_note_${question.questionId}'),
            initialValue: initialTeacherNote,
            enabled: !isBusy,
            maxLines: 2,
            style: AppTypography.bodySm,
            decoration: InputDecoration(
              labelText: 'Teacher feedback note (optional)',
              hintText: 'Add instructor comment visible to student after approval',
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: AppRadii.mdRadius,
                borderSide: const BorderSide(color: AppColors.outline),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: AppRadii.mdRadius,
                borderSide: const BorderSide(color: AppColors.outline),
              ),
            ),
            onChanged: onTeacherNoteChanged,
          ),
          const SizedBox(height: AppSpacing.sm),

          AppPrimaryButton(
            label: isApproved
                ? 'Update Approved Grade (${formatQuizMarks(previewFinalMarks)} / ${formatQuizMarks(eval.maximumMarks)} pts)'
                : 'Approve Final Grade (${formatQuizMarks(previewFinalMarks)} / ${formatQuizMarks(eval.maximumMarks)} pts)',
            isLoading: isActionBusy,
            onPressed: isBusy ? null : onApproveAi,
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: <Widget>[
              Expanded(
                child: ElevatedButton(
                  onPressed: isBusy ? null : onRejectAi,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.destructiveButton,
                    foregroundColor: AppColors.onSecondary,
                    disabledBackgroundColor: AppColors.destructiveButtonDisabled,
                    disabledForegroundColor: AppColors.onSurfaceVariant,
                    elevation: 0,
                    shadowColor: Colors.transparent,
                    surfaceTintColor: Colors.transparent,
                    side: BorderSide.none,
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.mdRadius,
                    ),
                  ),
                  child: const Text(
                    'Reject Proposal',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (hasRubric) ...<Widget>[
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: AppSecondaryButton(
                    label: isActionBusy ? 'Queueing...' : 'Re-evaluate',
                    onPressed: isBusy ? null : onRequestReevaluation,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _GradeChoiceButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final Color selectedFill;
  final bool isLoading;
  final VoidCallback? onPressed;

  const _GradeChoiceButton({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.selectedFill,
    required this.isLoading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final Color backgroundColor =
        isSelected ? selectedFill : AppColors.secondaryButton;
    final Color textColor =
        isSelected ? AppColors.onSecondary : AppColors.onSurface;

    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: backgroundColor,
        foregroundColor: textColor,
        disabledBackgroundColor: backgroundColor,
        disabledForegroundColor: textColor,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        side: BorderSide.none,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        shape: RoundedRectangleBorder(borderRadius: AppRadii.mdRadius),
      ),
      child: isLoading
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(textColor),
              ),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, size: 18, color: textColor),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelLg.tabular.copyWith(
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _StickyReviewFooter extends StatelessWidget {
  final VoidCallback onBackPressed;

  const _StickyReviewFooter({required this.onBackPressed});

  @override
  Widget build(BuildContext context) {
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
            label: 'Back to Quiz Results',
            onPressed: onBackPressed,
          ),
        ),
      ),
    );
  }
}
