import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../../../core/widgets/state_feedback_views.dart';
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
    final Color cardBorder = pendingReview
        ? AppColors.primary
        : (submission.passed ? AppColors.success : AppColors.error);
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
            border: Border.all(color: cardBorder, width: 1.5),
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
                          ? _AmberReviewBadge(label: statusLabel)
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
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _SubmissionQuestionReviewCard(
                index: index,
                question: question,
                answer: answer,
                isSaving: viewModel.gradingQuestionId == question.questionId,
                isBusy: viewModel.gradingQuestionId != null,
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
  final VoidCallback onMarkRight;
  final VoidCallback onMarkFalse;

  const _SubmissionQuestionReviewCard({
    required this.index,
    required this.question,
    required this.answer,
    required this.isSaving,
    required this.isBusy,
    required this.onMarkRight,
    required this.onMarkFalse,
  });

  @override
  Widget build(BuildContext context) {
    final bool pendingReview = answer != null
        ? answer!.requiresManualReview
        : question.type == QuizQuestionType.essay;
    final bool isCorrect = answer?.isCorrect == true;
    final bool isMarkedFalse =
        !pendingReview && answer?.isCorrect == false;
    final double maxMarks =
        (answer != null && answer!.maxMarks > 0) ? answer!.maxMarks : question.points;

    final IconData statusIcon = pendingReview
        ? Icons.hourglass_top_rounded
        : (isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded);
    final Color statusColor = pendingReview
        ? AppColors.primary
        : (isCorrect ? AppColors.onSuccessContainer : AppColors.error);

    final String studentAnswerText =
        answer?.describeStudentAnswer(question) ?? 'No answer provided';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lgRadius,
        border: Border.all(
          color: pendingReview
              ? AppColors.primary.withValues(alpha: 0.55)
              : AppColors.outlineVariant,
        ),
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

class _AmberReviewBadge extends StatelessWidget {
  final String label;

  const _AmberReviewBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: AppColors.primaryContainer.withValues(alpha: 0.35),
        borderRadius: AppRadii.smRadius,
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.6)),
      ),
      child: Text(
        label,
        style: AppTypography.labelSm.tabular.copyWith(
          color: AppColors.primary,
          letterSpacing: 0.5,
        ),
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
