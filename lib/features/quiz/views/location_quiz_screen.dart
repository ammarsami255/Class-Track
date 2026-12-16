import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../../error_edge_cases/models/system_error_case.dart';
import '../../error_edge_cases/views/error_edge_case_view.dart';
import '../models/quiz.dart';
import '../models/quiz_question.dart';
import '../models/quiz_submission.dart';
import '../viewmodels/location_quiz_viewmodel.dart';

/// Feature 11 — Adaptive Student Quiz Screen supporting all 6 dynamic
/// question types (MCQ single/multi, True/False, Short Answer, Essay,
/// Fill in the Blanks, and Matching), plus teacher live preview mode.
class LocationQuizScreen extends StatefulWidget {
  final LocationQuizArgs args;

  const LocationQuizScreen({super.key, required this.args});

  @override
  State<LocationQuizScreen> createState() => _LocationQuizScreenState();
}

class _LocationQuizScreenState extends State<LocationQuizScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<LocationQuizViewModel>().initialize(widget.args);
    });
  }

  Future<void> _handleSubmit(LocationQuizViewModel viewModel) async {
    FocusScope.of(context).unfocus();
    final QuizResultArgs? result = await viewModel.submitQuiz();
    if (!mounted || result == null) return;
    await Navigator.of(
      context,
    ).pushReplacementNamed(AppRoutes.quizResult, arguments: result);
  }

  @override
  Widget build(BuildContext context) {
    final LocationQuizViewModel viewModel =
        context.watch<LocationQuizViewModel>();
    final Quiz? quiz = viewModel.quiz;
    final bool showingExpiredScreen =
        !widget.args.isPreviewMode &&
        !viewModel.isLoading &&
        viewModel.isExpired &&
        !viewModel.isAlreadySubmitted;
    final bool showingOfflineLoadScreen =
        !viewModel.isLoading && quiz == null && viewModel.isNetworkError;

    if (showingExpiredScreen) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          bottom: false,
          child: ErrorEdgeCaseView(
            errorCase: SystemErrorCase.sessionExpired,
            courseCode: widget.args.classSummary.courseCode,
            headerRightLabel:
                '${widget.args.student.fullName} · ${widget.args.student.academicId}',
            onPrimaryPressed: () => Navigator.of(context).pop(),
            onReturnToClassesPressed: () => Navigator.of(context).pop(),
          ),
        ),
      );
    }

    if (showingOfflineLoadScreen) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          bottom: false,
          child: ErrorEdgeCaseView(
            errorCase: SystemErrorCase.noInternet,
            courseCode: widget.args.classSummary.courseCode,
            headerRightLabel:
                '${widget.args.student.fullName} · ${widget.args.student.academicId}',
            onPrimaryPressed: () => viewModel.initialize(widget.args),
            onReturnToClassesPressed: () => Navigator.of(context).pop(),
          ),
        ),
      );
    }

    final bool showSubmitFooter =
        quiz != null && !viewModel.isLoading && !viewModel.isAlreadySubmitted;

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: !showSubmitFooter
          ? null
          : _StickySubmitQuizFooter(
              isPreviewMode: widget.args.isPreviewMode,
              canSubmit:
                  viewModel.isAllAnswered &&
                  !viewModel.isExpired &&
                  !viewModel.isSubmitting,
              isSubmitting: viewModel.isSubmitting,
              onSubmitPressed: () => _handleSubmit(viewModel),
            ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            _LocationQuizHeader(
              courseCode: widget.args.classSummary.courseCode,
              quizTitle: quiz?.title ?? 'Quiz Session',
              studentIdentity:
                  '${widget.args.student.fullName} · ${widget.args.student.academicId}',
              formattedTime: viewModel.formattedRemainingTime,
              isExpired: viewModel.isExpired,
              isPreviewMode: widget.args.isPreviewMode,
              locationStatusLabel: viewModel.locationStatusLabel,
              isWithinRadius: viewModel.isWithinAllowedRadius,
              progressLabel: viewModel.progressLabel,
              isAllAnswered: viewModel.isAllAnswered,
              canPop: Navigator.of(context).canPop(),
              onBackPressed: () => Navigator.of(context).pop(),
              onRefreshLocation: widget.args.isPreviewMode
                  ? null
                  : viewModel.refreshLocation,
            ),
            Expanded(child: _buildBody(viewModel, quiz)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(LocationQuizViewModel viewModel, Quiz? quiz) {
    if (viewModel.isLoading) {
      return const AppLoadingView(message: 'Loading quiz questions...');
    }

    if (quiz == null) {
      return AppEmptyStateView(
        icon: Icons.quiz_outlined,
        title: 'Quiz unavailable',
        message: viewModel.errorMessage ?? 'Unable to load quiz questions.',
      );
    }

    if (viewModel.isAlreadySubmitted && viewModel.existingSubmission != null) {
      return _AlreadySubmittedQuizView(
        submission: viewModel.existingSubmission!,
        onViewResult: () {
          final QuizResultArgs? existingArgs =
              viewModel.buildExistingResultArgs();
          if (existingArgs == null) return;
          Navigator.of(context).pushReplacementNamed(
            AppRoutes.quizResult,
            arguments: existingArgs,
          );
        },
        onReturnToClasses: () => Navigator.of(context).pop(),
      );
    }

    final List<QuizQuestion> questions = viewModel.displayedQuestions;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageX,
        AppSpacing.md,
        AppSpacing.pageX,
        AppSpacing.lg,
      ),
      children: <Widget>[
        if (widget.args.isPreviewMode) ...<Widget>[
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.primaryContainer.withValues(alpha: 0.28),
              borderRadius: AppRadii.mdRadius,
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.55),
              ),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.visibility_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Preview Mode · Test your dynamic quiz layout and scoring locally without saving to Firebase.',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        if (viewModel.locationErrorType != null &&
            viewModel.locationErrorMessage != null &&
            viewModel.errorMessage != viewModel.locationErrorMessage) ...<Widget>[
          AppErrorBanner(
            message: viewModel.locationErrorMessage!,
            actionLabel: viewModel.recoveryActionLabel,
            onAction: viewModel.openRecoverySettings,
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        if (viewModel.errorMessage != null) ...<Widget>[
          AppErrorBanner(
            message: viewModel.errorMessage!,
            actionLabel: viewModel.recoveryActionLabel,
            onAction: viewModel.locationErrorType != null
                ? viewModel.openRecoverySettings
                : (viewModel.isNetworkError
                      ? () => _handleSubmit(viewModel)
                      : null),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        if (viewModel.isExpired) ...<Widget>[
          const AppErrorBanner(
            message: 'Session time expired. Quiz submissions are closed.',
          ),
          const SizedBox(height: AppSpacing.md),
        ],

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
              if (quiz.description.trim().isNotEmpty) ...<Widget>[
                Text(
                  quiz.description.trim(),
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  _MetaPill(label: '${questions.length} Questions'),
                  _MetaPill(label: '${formatQuizMarks(quiz.totalMarks)} Total Marks'),
                  _MetaPill(label: 'Pass ${quiz.passingScorePercent.round()}%'),
                  if (quiz.randomizeQuestions)
                    const _MetaPill(label: 'Randomized Order'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        ...List<Widget>.generate(questions.length, (int index) {
          final QuizQuestion question = questions[index];
          final QuizQuestionAnswer answer = viewModel.answerFor(question);
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: _DynamicQuestionCard(
              index: index,
              question: question,
              answer: answer,
              mcqOptions: viewModel.optionsFor(question),
              matchingChoices: viewModel.matchingChoicesFor(question),
              onSelectOption: (int origIdx) =>
                  viewModel.selectOption(question, origIdx),
              onTextChanged: (String val) =>
                  viewModel.updateTextAnswer(question, val),
              onBlankChanged: (int blankIdx, String val) =>
                  viewModel.updateBlankAnswer(question, blankIdx, val),
              onMatchingSelected: (String leftItem, String? rightItem) =>
                  viewModel.updateMatchingSelection(
                    question,
                    leftItem,
                    rightItem,
                  ),
            ),
          );
        }),
      ],
    );
  }
}

class _LocationQuizHeader extends StatelessWidget {
  final String courseCode;
  final String quizTitle;
  final String studentIdentity;
  final String formattedTime;
  final bool isExpired;
  final bool isPreviewMode;
  final String locationStatusLabel;
  final bool isWithinRadius;
  final String progressLabel;
  final bool isAllAnswered;
  final bool canPop;
  final VoidCallback onBackPressed;
  final VoidCallback? onRefreshLocation;

  const _LocationQuizHeader({
    required this.courseCode,
    required this.quizTitle,
    required this.studentIdentity,
    required this.formattedTime,
    required this.isExpired,
    required this.isPreviewMode,
    required this.locationStatusLabel,
    required this.isWithinRadius,
    required this.progressLabel,
    required this.isAllAnswered,
    required this.canPop,
    required this.onBackPressed,
    required this.onRefreshLocation,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageX,
        AppSpacing.sm,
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
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              if (canPop) ...<Widget>[
                InkWell(
                  onTap: onBackPressed,
                  borderRadius: AppRadii.smRadius,
                  child: const Padding(
                    padding: EdgeInsets.all(AppSpacing.xs),
                    child: Icon(
                      Icons.arrow_back,
                      size: 20,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '$courseCode · $quizTitle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.titleLg,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      studentIdentity,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySm.tabular,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    formattedTime,
                    style: AppTypography.headlineLg.tabular.copyWith(
                      color: isExpired ? AppColors.error : AppColors.primary,
                    ),
                  ),
                  Text(
                    isPreviewMode ? 'PREVIEW' : 'REMAINING',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Divider(height: AppSpacing.md, color: AppColors.outlineVariant),
          Row(
            children: <Widget>[
              Expanded(
                child: InkWell(
                  onTap: onRefreshLocation,
                  borderRadius: AppRadii.smRadius,
                  child: Row(
                    children: <Widget>[
                      Icon(
                        isPreviewMode
                            ? Icons.visibility_outlined
                            : Icons.location_on_outlined,
                        size: 15,
                        color: isWithinRadius
                            ? AppColors.onSuccessContainer
                            : AppColors.error,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          locationStatusLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySm.tabular.copyWith(
                            color: isWithinRadius
                                ? AppColors.onSuccessContainer
                                : AppColors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                progressLabel,
                style: AppTypography.bodySm.tabular.copyWith(
                  color: isAllAnswered
                      ? AppColors.onSuccessContainer
                      : AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DynamicQuestionCard extends StatelessWidget {
  final int index;
  final QuizQuestion question;
  final QuizQuestionAnswer answer;
  final List<DisplayedMcqOption> mcqOptions;
  final List<String> matchingChoices;
  final ValueChanged<int> onSelectOption;
  final ValueChanged<String> onTextChanged;
  final void Function(int blankIndex, String value) onBlankChanged;
  final void Function(String leftItem, String? rightItem) onMatchingSelected;

  const _DynamicQuestionCard({
    required this.index,
    required this.question,
    required this.answer,
    required this.mcqOptions,
    required this.matchingChoices,
    required this.onSelectOption,
    required this.onTextChanged,
    required this.onBlankChanged,
    required this.onMatchingSelected,
  });

  @override
  Widget build(BuildContext context) {
    final bool isAnswered = answer.isAnsweredFor(question);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lgRadius,
        border: Border.all(
          color: isAnswered ? AppColors.success : AppColors.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: AppRadii.smRadius,
                  border: Border.all(
                    color: isAnswered
                        ? AppColors.success
                        : AppColors.outlineVariant,
                  ),
                ),
                child: Text(
                  'Q${index + 1}',
                  style: AppTypography.labelMd.tabular.copyWith(
                    color: isAnswered
                        ? AppColors.onSuccessContainer
                        : AppColors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: _MetaPill(label: question.type.displayLabel),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                '${formatQuizMarks(question.points)} pts',
                style: AppTypography.labelMd.tabular.copyWith(
                  color: AppColors.primary,
                ),
              ),
              if (isAnswered) ...<Widget>[
                const SizedBox(width: AppSpacing.xs),
                const Icon(
                  Icons.check_circle,
                  size: 18,
                  color: AppColors.onSuccessContainer,
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          if (question.title.trim().isNotEmpty) ...<Widget>[
            Text(question.title.trim(), style: AppTypography.titleMd),
            const SizedBox(height: 4),
          ],

          Text(question.prompt, style: AppTypography.bodyLg),

          if (question.attachmentUrl?.trim().isNotEmpty == true) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            _QuestionAttachmentPreview(url: question.attachmentUrl!.trim()),
          ],

          const SizedBox(height: AppSpacing.md),
          _buildAnswerInput(),
        ],
      ),
    );
  }

  Widget _buildAnswerInput() {
    switch (question.type) {
      case QuizQuestionType.mcq:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (question.allowMultipleAnswers) ...<Widget>[
              Text(
                'Select all correct options',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSecondaryContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            ...List<Widget>.generate(mcqOptions.length, (int displayIdx) {
              final DisplayedMcqOption option = mcqOptions[displayIdx];
              final bool selected = answer.selectedOptionIndices.contains(
                option.originalIndex,
              );
              final String letter = displayIdx < 26
                  ? String.fromCharCode('A'.codeUnitAt(0) + displayIdx)
                  : '${displayIdx + 1}';
              return Padding(
                padding: EdgeInsets.only(
                  bottom: displayIdx < mcqOptions.length - 1 ? AppSpacing.sm : 0,
                ),
                child: _ChoiceOptionTile(
                  prefix: letter,
                  label: option.label,
                  selected: selected,
                  multiSelect: question.allowMultipleAnswers,
                  onTap: () => onSelectOption(option.originalIndex),
                ),
              );
            }),
          ],
        );

      case QuizQuestionType.trueFalse:
        return Row(
          children: List<Widget>.generate(mcqOptions.length, (int i) {
            final DisplayedMcqOption option = mcqOptions[i];
            final bool selected = answer.selectedOptionIndices.contains(
              option.originalIndex,
            );
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: i == 0 ? AppSpacing.sm : 0,
                ),
                child: _ChoiceOptionTile(
                  prefix: i == 0 ? 'T' : 'F',
                  label: option.label,
                  selected: selected,
                  multiSelect: false,
                  onTap: () => onSelectOption(option.originalIndex),
                ),
              ),
            );
          }),
        );

      case QuizQuestionType.shortAnswer:
        return _SyncedStudentTextField(
          fieldKey: ValueKey<String>('${question.questionId}_short_answer'),
          value: answer.textAnswer ?? '',
          hintText: 'Enter your short answer',
          minLines: 1,
          maxLines: 2,
          onChanged: onTextChanged,
        );

      case QuizQuestionType.essay:
        return _SyncedStudentTextField(
          fieldKey: ValueKey<String>('${question.questionId}_essay_answer'),
          value: answer.textAnswer ?? '',
          hintText: 'Write your detailed essay response...',
          minLines: 4,
          maxLines: 7,
          onChanged: onTextChanged,
        );

      case QuizQuestionType.fillInTheBlank:
        final int blanksCount = question.blankCount > 0
            ? question.blankCount
            : (question.acceptedAnswers.isNotEmpty
                  ? question.acceptedAnswers.length
                  : 1);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List<Widget>.generate(blanksCount, (int bIdx) {
            final String currentVal = bIdx < answer.blankAnswers.length
                ? answer.blankAnswers[bIdx]
                : '';
            return Padding(
              padding: EdgeInsets.only(
                bottom: bIdx < blanksCount - 1 ? AppSpacing.sm : 0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Blank #${bIdx + 1}', style: AppTypography.labelMd),
                  const SizedBox(height: 4),
                  _SyncedStudentTextField(
                    fieldKey: ValueKey<String>(
                      '${question.questionId}_blank_$bIdx',
                    ),
                    value: currentVal,
                    hintText: 'Enter missing word or phrase',
                    minLines: 1,
                    maxLines: 1,
                    onChanged: (String v) => onBlankChanged(bIdx, v),
                  ),
                ],
              ),
            );
          }),
        );

      case QuizQuestionType.matching:
        final List<String> uniqueChoices = matchingChoices.toSet().toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List<Widget>.generate(question.matchingPairs.length, (
            int pairIdx,
          ) {
            final QuizMatchingPair pair = question.matchingPairs[pairIdx];
            final String? selectedRight = answer.matchingSelections[pair.leftItem];
            final String? safeInitial = uniqueChoices.contains(selectedRight)
                ? selectedRight
                : null;
            return Padding(
              padding: EdgeInsets.only(
                bottom: pairIdx < question.matchingPairs.length - 1
                    ? AppSpacing.sm
                    : 0,
              ),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: AppRadii.mdRadius,
                  border: Border.all(
                    color: safeInitial != null
                        ? AppColors.primary
                        : AppColors.outlineVariant,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${pairIdx + 1}. ${pair.leftItem}',
                      style: AppTypography.labelLg,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    DropdownButtonFormField<String>(
                      key: ValueKey<String>(
                        '${question.questionId}_match_${pairIdx}_$safeInitial',
                      ),
                      initialValue: safeInitial,
                      isExpanded: true,
                      dropdownColor: AppColors.surfaceElevated,
                      hint: Text(
                        'Select matching item',
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      decoration: const InputDecoration(
                        filled: true,
                        fillColor: AppColors.surface,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                      ),
                      items: uniqueChoices
                          .map(
                            (String choice) => DropdownMenuItem<String>(
                              value: choice,
                              child: Text(
                                choice,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodyMd,
                              ),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: (String? val) =>
                          onMatchingSelected(pair.leftItem, val),
                    ),
                  ],
                ),
              ),
            );
          }),
        );
    }
  }
}

class _ChoiceOptionTile extends StatelessWidget {
  final String prefix;
  final String label;
  final bool selected;
  final bool multiSelect;
  final VoidCallback onTap;

  const _ChoiceOptionTile({
    required this.prefix,
    required this.label,
    required this.selected,
    required this.multiSelect,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      checked: selected,
      label: '$prefix: $label',
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.mdRadius,
        child: AnimatedContainer(
          duration: AppDurations.stateChange,
          curve: AppCurves.stateChange,
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primaryContainer.withValues(alpha: 0.25)
                : AppColors.surfaceElevated,
            borderRadius: AppRadii.mdRadius,
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.outline,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : AppColors.surface,
                  borderRadius: multiSelect
                      ? AppRadii.smRadius
                      : BorderRadius.circular(14),
                  border: Border.all(
                    color: selected ? AppColors.primary : AppColors.outline,
                  ),
                ),
                alignment: Alignment.center,
                child: multiSelect && selected
                    ? const Icon(
                        Icons.check,
                        size: 16,
                        color: AppColors.onPrimary,
                      )
                    : Text(
                        prefix,
                        style: AppTypography.labelMd.tabular.copyWith(
                          color: selected
                              ? AppColors.onPrimary
                              : AppColors.onSurfaceVariant,
                        ),
                      ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuestionAttachmentPreview extends StatelessWidget {
  final String url;

  const _QuestionAttachmentPreview({required this.url});

  @override
  Widget build(BuildContext context) {
    return Container(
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
          ClipRRect(
            borderRadius: AppRadii.smRadius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 180),
              child: Image.network(
                url,
                width: double.infinity,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Row(
                  children: <Widget>[
                    const Icon(
                      Icons.attachment_outlined,
                      size: 18,
                      color: AppColors.onSecondaryContainer,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        url,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySm.copyWith(
                          color: AppColors.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  final String label;

  const _MetaPill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: AppRadii.smRadius,
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Text(
        label,
        style: AppTypography.bodySm.tabular.copyWith(
          color: AppColors.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _StickySubmitQuizFooter extends StatelessWidget {
  final bool isPreviewMode;
  final bool canSubmit;
  final bool isSubmitting;
  final VoidCallback onSubmitPressed;

  const _StickySubmitQuizFooter({
    required this.isPreviewMode,
    required this.canSubmit,
    required this.isSubmitting,
    required this.onSubmitPressed,
  });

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
            label: isPreviewMode ? 'Submit Preview' : 'Submit Quiz & Attendance',
            isLoading: isSubmitting,
            onPressed: canSubmit ? onSubmitPressed : null,
          ),
        ),
      ),
    );
  }
}

class _AlreadySubmittedQuizView extends StatelessWidget {
  final QuizSubmission submission;
  final VoidCallback onViewResult;
  final VoidCallback onReturnToClasses;

  const _AlreadySubmittedQuizView({
    required this.submission,
    required this.onViewResult,
    required this.onReturnToClasses,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.pageX),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.lgRadius,
            border: Border.all(color: AppColors.outline),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const AppStatusBadge(
                label: 'ALREADY RECORDED',
                tone: AppStatusTone.primary,
              ),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                'Quiz Attendance Already Recorded',
                style: AppTypography.titleLg,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'You already submitted this quiz with a score of '
                '${formatQuizMarks(submission.earnedMarks)} / '
                '${formatQuizMarks(submission.totalMarks)} pts '
                '(${submission.percentage.round()}%).',
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppPrimaryButton(
                label: 'View Quiz Result',
                onPressed: onViewResult,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppSecondaryButton(
                label: 'Return to Classes',
                onPressed: onReturnToClasses,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SyncedStudentTextField extends StatefulWidget {
  final Key fieldKey;
  final String value;
  final String hintText;
  final int minLines;
  final int maxLines;
  final ValueChanged<String> onChanged;

  const _SyncedStudentTextField({
    required this.fieldKey,
    required this.value,
    required this.hintText,
    required this.minLines,
    required this.maxLines,
    required this.onChanged,
  }) : super(key: fieldKey);

  @override
  State<_SyncedStudentTextField> createState() =>
      _SyncedStudentTextFieldState();
}

class _SyncedStudentTextFieldState extends State<_SyncedStudentTextField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant _SyncedStudentTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: _controller,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      onChanged: widget.onChanged,
      style: AppTypography.bodyMd,
      cursorColor: AppColors.primary,
      decoration: const InputDecoration(
        filled: true,
        fillColor: AppColors.surfaceElevated,
      ).copyWith(hintText: widget.hintText),
    );
  }
}
