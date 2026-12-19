import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../../ai_question_generation/models/question_generation_models.dart';
import '../../authentication/models/auth_user.dart';
import '../../authentication/viewmodels/authentication_viewmodel.dart';
import '../models/essay_rubric.dart';
import '../models/quiz.dart';
import '../models/quiz_draft.dart';
import '../models/quiz_question.dart';
import '../viewmodels/location_quiz_viewmodel.dart';
import '../viewmodels/quiz_editor_viewmodel.dart';
import 'quiz_settings_sheet.dart';

/// Feature 06 — Fully Dynamic Quiz Editor supporting variable questions,
/// all 6 question types, per-question settings, and quiz-level settings.
class QuizEditorScreen extends StatefulWidget {
  final QuizEditorArgs args;

  const QuizEditorScreen({super.key, required this.args});

  @override
  State<QuizEditorScreen> createState() => _QuizEditorScreenState();
}

class _QuizEditorScreenState extends State<QuizEditorScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<QuizEditorViewModel>().initialize(widget.args);
    });
  }

  Future<void> _handleSave(QuizEditorViewModel viewModel) async {
    FocusScope.of(context).unfocus();
    final QuizEditorResult? result = await viewModel.saveQuiz();
    if (!mounted || result == null) return;
    Navigator.of(context).pop(result);
  }

  Future<void> _openStudentPreview(QuizEditorViewModel viewModel) async {
    FocusScope.of(context).unfocus();
    final QuizDraft draft = viewModel.buildCurrentDraft();
    for (int i = 0; i < draft.questions.length; i++) {
      final String? issue = draft.questions[i].validate(i + 1);
      if (issue != null) {
        viewModel.selectQuestion(i);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(issue)));
        return;
      }
    }

    final List<QuizQuestion> previewQuestions = List<QuizQuestion>.generate(
      draft.questions.length,
      (int i) => draft.questions[i].toQuizQuestion(i),
    );
    final Quiz previewQuiz = Quiz(
      quizId: draft.quizId.isNotEmpty ? draft.quizId : 'preview_quiz',
      sessionId: 'preview_session',
      classId: widget.args.classSummary.id,
      teacherId: widget.args.classSummary.teacherId,
      title: draft.title,
      description: draft.description,
      questionCount: previewQuestions.length,
      totalMarks: draft.totalMarks,
      timeLimitSeconds: draft.timeLimitSeconds,
      passingScorePercent: draft.passingScorePercent,
      randomizeQuestions: draft.randomizeQuestions,
      randomizeOptions: draft.randomizeOptions,
    );

    final AuthUser previewUser =
        context.read<AuthenticationViewModel>().currentUser ??
        AuthUser(
          uid: widget.args.classSummary.teacherId,
          fullName: widget.args.classSummary.teacherName,
          role: UserRole.teacher,
          academicId: widget.args.classSummary.teacherAcademicId,
          email: '',
        );

    await Navigator.of(context).pushNamed(
      AppRoutes.locationQuiz,
      arguments: LocationQuizArgs(
        classSummary: widget.args.classSummary,
        quiz: previewQuiz,
        preloadedQuestions: previewQuestions,
        student: previewUser,
        isPreviewMode: true,
      ),
    );
  }

  Future<void> _openAiQuestionGenerator(QuizEditorViewModel viewModel) async {
    FocusScope.of(context).unfocus();
    final int capacity = viewModel.aiRemainingCapacity;
    if (capacity <= 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Maximum of ${QuizEditorViewModel.maxQuestions} questions reached. Remove a question first.',
            ),
          ),
        );
      return;
    }

    final List<String> existingPrompts = viewModel.questions
        .map((QuizDraftQuestion q) => q.prompt.trim())
        .where((String p) => p.isNotEmpty)
        .toList(growable: false);

    final List<QuizDraftQuestion>? approved = await Navigator.of(context)
        .pushNamed<List<QuizDraftQuestion>?>(
          AppRoutes.aiQuestionGenerator,
          arguments: AiQuestionGeneratorArgs(
            classId: widget.args.classSummary.id,
            courseCode: widget.args.classSummary.courseCode,
            className: widget.args.classSummary.courseName,
            existingPrompts: existingPrompts,
            maxAddableQuestions: capacity,
          ),
        );

    if (!mounted || approved == null || approved.isEmpty) return;
    viewModel.appendGeneratedDraftQuestions(approved);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Added ${approved.length} approved question(s) to draft. Tap Save Quiz to publish.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final QuizEditorViewModel viewModel = context.watch<QuizEditorViewModel>();
    final int activeIndex = viewModel.activeQuestionIndex;
    final QuizDraftQuestion activeQuestion = viewModel.activeQuestion;

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: _StickyQuizSaveFooter(
        isSaving: viewModel.isSaving,
        onSavePressed: () => _handleSave(viewModel),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            _QuizEditorHeader(
              courseCode: widget.args.classSummary.courseCode,
              quizTitle: viewModel.quizTitle,
              summaryLine:
                  '${viewModel.questionCount} Qs · ${formatQuizMarks(viewModel.totalMarks)} pts · ${viewModel.formattedDuration} · Pass ${viewModel.passingScorePercent.round()}%',
              completionLabel: viewModel.completionLabel,
              isAllComplete: viewModel.isAllComplete,
              onBackPressed: () => Navigator.of(context).pop(),
              onOpenSettings: () => QuizSettingsSheet.show(context, viewModel),
              onPreviewPressed: () => _openStudentPreview(viewModel),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pageX,
                  vertical: AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // Isolated AI Draft Question Generator Entry
                    AppSecondaryButton(
                      key: const ValueKey<String>(
                        'quiz_editor_generate_ai_btn',
                      ),
                      label: 'Generate with AI',
                      icon: Icons.auto_awesome_outlined,
                      backgroundColor: AppColors.secondary,
                      minHeight: 42,
                      onPressed: viewModel.isSaving
                          ? null
                          : () => _openAiQuestionGenerator(viewModel),
                    ),
                    const SizedBox(height: AppSpacing.sm + 4),

                    // Dynamic Question Stepper + Add Button
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: viewModel.questionCount + 1,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: AppSpacing.sm),
                        itemBuilder: (BuildContext context, int idx) {
                          if (idx == viewModel.questionCount) {
                            return _AddQuestionPillButton(
                              enabled:
                                  viewModel.questionCount <
                                  QuizEditorViewModel.maxQuestions,
                              onTap: () {
                                FocusScope.of(context).unfocus();
                                viewModel.addQuestion();
                              },
                            );
                          }
                          final bool isSelected = idx == activeIndex;
                          final bool isComplete =
                              viewModel.questions[idx].isCompleteFor(idx + 1);
                          return _QuestionStepperButton(
                            label: 'Q${idx + 1}',
                            selected: isSelected,
                            isComplete: isComplete,
                            onTap: () {
                              FocusScope.of(context).unfocus();
                              viewModel.selectQuestion(idx);
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Per-Question Management Bar (Reorder, Duplicate, Delete)
                    _QuestionManagementBar(
                      currentIndex: activeIndex,
                      totalCount: viewModel.questionCount,
                      canMoveLeft: activeIndex > 0,
                      canMoveRight: activeIndex < viewModel.questionCount - 1,
                      canDuplicate:
                          viewModel.questionCount <
                          QuizEditorViewModel.maxQuestions,
                      canDelete:
                          viewModel.questionCount >
                          QuizEditorViewModel.minQuestions,
                      onMoveLeft: () =>
                          viewModel.reorderQuestion(activeIndex, activeIndex - 1),
                      onMoveRight: () =>
                          viewModel.reorderQuestion(activeIndex, activeIndex + 1),
                      onDuplicate: () => viewModel.duplicateQuestion(activeIndex),
                      onDelete: () => viewModel.removeQuestion(activeIndex),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    if (viewModel.errorMessage != null) ...<Widget>[
                      AppErrorBanner(message: viewModel.errorMessage!),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    // Question Type Picker
                    const Text('Question Type', style: AppTypography.labelMd),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: QuizQuestionType.values.map((
                        QuizQuestionType type,
                      ) {
                        final bool selected = activeQuestion.type == type;
                        return ChoiceChip(
                          label: Text(type.displayLabel),
                          selected: selected,
                          showCheckmark: false,
                          selectedColor: AppColors.secondary,
                          backgroundColor: AppColors.secondaryButton,
                          labelStyle: AppTypography.labelMd.copyWith(
                            color: selected
                                ? AppColors.onSecondary
                                : AppColors.onSurface,
                          ),
                          side: BorderSide.none,
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.mdRadius,
                          ),
                          onSelected: (_) {
                            FocusScope.of(context).unfocus();
                            viewModel.setQuestionType(activeIndex, type);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Per-Question Marks
                    _MarksConfiguratorRow(
                      points: activeQuestion.points,
                      onPointsChanged: (double pts) =>
                          viewModel.setQuestionPoints(activeIndex, pts),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Optional Question Title
                    const Text(
                      'Question Title (Optional)',
                      style: AppTypography.labelMd,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _SyncedTextField(
                      fieldKey: ValueKey<String>(
                        '${activeQuestion.questionId}_title',
                      ),
                      value: activeQuestion.title,
                      hintText: 'Short heading (optional)',
                      style: AppTypography.bodyMd,
                      onChanged: (String v) =>
                          viewModel.updateQuestionTitle(activeIndex, v),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Question Prompt / Fill-in-Blank Sentence
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            activeQuestion.type ==
                                    QuizQuestionType.fillInTheBlank
                                ? 'Question ${activeIndex + 1} Sentence (use ___ for blanks)'
                                : 'Question ${activeIndex + 1} Prompt',
                            style: AppTypography.labelMd,
                          ),
                        ),
                        if (activeQuestion.type ==
                            QuizQuestionType.fillInTheBlank) ...<Widget>[
                          const SizedBox(width: AppSpacing.sm),
                          ElevatedButton.icon(
                            onPressed: () => viewModel.insertBlankPlaceholder(
                              activeIndex,
                            ),
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Insert Blank (___)'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.secondaryButton,
                              foregroundColor: AppColors.onSurface,
                              elevation: 0,
                              shadowColor: Colors.transparent,
                              surfaceTintColor: Colors.transparent,
                              side: BorderSide.none,
                              minimumSize: const Size(0, 32),
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: 4,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: AppRadii.mdRadius,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _SyncedTextField(
                      fieldKey: ValueKey<String>(
                        '${activeQuestion.questionId}_prompt',
                      ),
                      value: activeQuestion.prompt,
                      hintText:
                          activeQuestion.type == QuizQuestionType.fillInTheBlank
                          ? 'Example: Flutter uses ___ to update ChangeNotifier listeners.'
                          : 'Enter question prompt',
                      minLines: 3,
                      maxLines: 5,
                      style: AppTypography.bodyLg,
                      onChanged: (String v) =>
                          viewModel.updatePrompt(activeIndex, v),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Dynamic Type-Specific Editor Body
                    AnimatedSwitcher(
                      duration: AppDurations.surfaceEnter,
                      switchInCurve: AppCurves.surfaceEnter,
                      switchOutCurve: AppCurves.surfaceExit,
                      child: KeyedSubtree(
                        key: ValueKey<String>(
                          '${activeQuestion.questionId}_${activeQuestion.type.name}',
                        ),
                        child: _buildTypeSpecificSection(
                          viewModel,
                          activeIndex,
                          activeQuestion,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Optional Attachment & Feedback Explanation
                    _OptionalAttachmentAndFeedbackCard(
                      questionId: activeQuestion.questionId,
                      attachmentUrl: activeQuestion.attachmentUrl,
                      explanation: activeQuestion.explanation,
                      onAttachmentChanged: (String v) =>
                          viewModel.updateAttachmentUrl(activeIndex, v),
                      onExplanationChanged: (String v) =>
                          viewModel.updateExplanation(activeIndex, v),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeSpecificSection(
    QuizEditorViewModel viewModel,
    int qIndex,
    QuizDraftQuestion question,
  ) {
    switch (question.type) {
      case QuizQuestionType.mcq:
        return _McqOptionsEditor(
          question: question,
          onToggleMultiCorrect: (bool allow) =>
              viewModel.setAllowMultipleAnswers(qIndex, allow),
          onToggleOptionCorrect: (int optIdx) =>
              viewModel.toggleCorrectOption(qIndex, optIdx),
          onOptionChanged: (int optIdx, String val) =>
              viewModel.updateOption(qIndex, optIdx, val),
          onAddOption: () => viewModel.addMcqOption(qIndex),
          onRemoveOption: (int optIdx) =>
              viewModel.removeMcqOption(qIndex, optIdx),
        );

      case QuizQuestionType.trueFalse:
        return _TrueFalseEditor(
          selectedIndex: question.correctOptionIndices.contains(1) ? 1 : 0,
          onSelect: (int idx) => viewModel.toggleCorrectOption(qIndex, idx),
        );

      case QuizQuestionType.shortAnswer:
        return _ShortAnswerEditor(
          question: question,
          onAnswerChanged: (int idx, String val) =>
              viewModel.updateAcceptedAnswer(qIndex, idx, val),
          onAddAnswer: () => viewModel.addAcceptedAnswer(qIndex),
          onRemoveAnswer: (int idx) =>
              viewModel.removeAcceptedAnswer(qIndex, idx),
          onCaseSensitiveChanged: (bool val) =>
              viewModel.setCaseSensitive(qIndex, val),
        );

      case QuizQuestionType.essay:
        return _EssayConfigEditor(
          question: question,
          isSuggestingRubric: viewModel.isSuggestingRubric,
          onSampleAnswerChanged: (String val) =>
              viewModel.updateSampleAnswer(qIndex, val),
          onAddCriterion: () => viewModel.addRubricCriterion(qIndex),
          onSuggestWithAi: () => viewModel.suggestRubricWithAi(qIndex),
          onUpdateCriterion: (
            int cIdx, {
            String? title,
            String? description,
            double? maxMarks,
          }) => viewModel.updateRubricCriterion(
            qIndex,
            cIdx,
            title: title,
            description: description,
            maxMarks: maxMarks,
          ),
          onRemoveCriterion: (int cIdx) =>
              viewModel.removeRubricCriterion(qIndex, cIdx),
          onApproveRubric: () => viewModel.approveRubric(qIndex),
        );

      case QuizQuestionType.fillInTheBlank:
        return _FillInBlankEditor(
          question: question,
          onAnswerChanged: (int idx, String val) =>
              viewModel.updateAcceptedAnswer(qIndex, idx, val),
          onCaseSensitiveChanged: (bool val) =>
              viewModel.setCaseSensitive(qIndex, val),
        );

      case QuizQuestionType.matching:
        return _MatchingPairsEditor(
          question: question,
          onPairChanged: (int idx, {String? left, String? right}) =>
              viewModel.updateMatchingPair(
                qIndex,
                idx,
                leftItem: left,
                rightItem: right,
              ),
          onAddPair: () => viewModel.addMatchingPair(qIndex),
          onRemovePair: (int idx) => viewModel.removeMatchingPair(qIndex, idx),
        );
    }
  }
}

class _QuizEditorHeader extends StatelessWidget {
  final String courseCode;
  final String quizTitle;
  final String summaryLine;
  final String completionLabel;
  final bool isAllComplete;
  final VoidCallback onBackPressed;
  final VoidCallback onOpenSettings;
  final VoidCallback onPreviewPressed;

  const _QuizEditorHeader({
    required this.courseCode,
    required this.quizTitle,
    required this.summaryLine,
    required this.completionLabel,
    required this.isAllComplete,
    required this.onBackPressed,
    required this.onOpenSettings,
    required this.onPreviewPressed,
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
        color: AppColors.background,
        border: Border(
          bottom: BorderSide(color: AppColors.outlineVariant),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Flexible(
                child: InkWell(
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
                        Flexible(
                          child: Text(
                            'Session Setup',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelLg.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              _HeaderChipButton(
                icon: Icons.visibility_outlined,
                label: 'Preview',
                onTap: onPreviewPressed,
              ),
              const SizedBox(width: AppSpacing.xs),
              _HeaderChipButton(
                icon: Icons.tune,
                label: 'Settings',
                onTap: onOpenSettings,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              const Expanded(
                child: Text('Quiz Editor', style: AppTypography.headlineLg),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                completionLabel,
                style: AppTypography.bodySm.tabular.copyWith(
                  color: isAllComplete
                      ? AppColors.onSuccessContainer
                      : AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '$quizTitle · $summaryLine',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySm.tabular,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(courseCode, style: AppTypography.bodySm),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderChipButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _HeaderChipButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.mdRadius,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: AppColors.secondaryButton,
          borderRadius: AppRadii.mdRadius,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 15, color: AppColors.onSurface),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTypography.labelMd.copyWith(
                color: AppColors.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuestionStepperButton extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isComplete;
  final VoidCallback onTap;

  const _QuestionStepperButton({
    required this.label,
    required this.selected,
    required this.isComplete,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: isComplete ? '$label Complete' : '$label Incomplete',
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.mdRadius,
        child: AnimatedContainer(
          duration: AppDurations.stateChange,
          curve: AppCurves.stateChange,
          constraints: const BoxConstraints(minWidth: 58, minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? AppColors.secondary
                : AppColors.secondaryButton,
            borderRadius: AppRadii.mdRadius,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                label,
                style: AppTypography.labelLg.tabular.copyWith(
                  color: selected
                      ? AppColors.onSecondary
                      : AppColors.onSurface,
                ),
              ),
              if (isComplete) ...<Widget>[
                const SizedBox(width: AppSpacing.xs),
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AddQuestionPillButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;

  const _AddQuestionPillButton({
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: AppRadii.mdRadius,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.secondary,
          borderRadius: AppRadii.mdRadius,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.add,
              size: 18,
              color: AppColors.onSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              'Add',
              style: AppTypography.labelLg.copyWith(
                color: AppColors.onSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuestionManagementBar extends StatelessWidget {
  final int currentIndex;
  final int totalCount;
  final bool canMoveLeft;
  final bool canMoveRight;
  final bool canDuplicate;
  final bool canDelete;
  final VoidCallback onMoveLeft;
  final VoidCallback onMoveRight;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  const _QuestionManagementBar({
    required this.currentIndex,
    required this.totalCount,
    required this.canMoveLeft,
    required this.canMoveRight,
    required this.canDuplicate,
    required this.canDelete,
    required this.onMoveLeft,
    required this.onMoveRight,
    required this.onDuplicate,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.mdRadius,
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        children: <Widget>[
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              'Question ${currentIndex + 1} of $totalCount',
              style: AppTypography.bodySm.tabular,
            ),
          ),
          IconButton(
            onPressed: canMoveLeft ? onMoveLeft : null,
            icon: const Icon(Icons.chevron_left, size: 20),
            tooltip: 'Move question left',
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            onPressed: canMoveRight ? onMoveRight : null,
            icon: const Icon(Icons.chevron_right, size: 20),
            tooltip: 'Move question right',
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            onPressed: canDuplicate ? onDuplicate : null,
            icon: const Icon(Icons.copy_outlined, size: 18),
            tooltip: 'Duplicate question',
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            onPressed: canDelete ? onDelete : null,
            icon: const Icon(Icons.delete_outline, size: 19),
            color: AppColors.onErrorContainer,
            tooltip: 'Remove question',
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _MarksConfiguratorRow extends StatelessWidget {
  final double points;
  final ValueChanged<double> onPointsChanged;

  const _MarksConfiguratorRow({
    required this.points,
    required this.onPointsChanged,
  });

  @override
  Widget build(BuildContext context) {
    const List<double> quickMarks = <double>[1, 2, 5];
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        children: <Widget>[
          const Text('Question Marks', style: AppTypography.labelMd),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              ...quickMarks.map((double m) {
                final bool selected = (points - m).abs() < 0.01;
                return InkWell(
                  onTap: () => onPointsChanged(m),
                  borderRadius: AppRadii.mdRadius,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.primary
                          : AppColors.secondaryButton,
                      borderRadius: AppRadii.mdRadius,
                    ),
                    child: Text(
                      '${m.round()}',
                      style: AppTypography.labelMd.tabular.copyWith(
                        color: selected
                            ? AppColors.onPrimary
                            : AppColors.onSurface,
                      ),
                    ),
                  ),
                );
              }),
              IconButton(
                onPressed: points > 0.5
                    ? () => onPointsChanged(
                        (points - 0.5).clamp(0.5, 100.0),
                      )
                    : null,
                icon: const Icon(Icons.remove, size: 18),
                visualDensity: VisualDensity.compact,
                tooltip: 'Decrease marks',
              ),
              Text(
                '${formatQuizMarks(points)} pt',
                style: AppTypography.labelLg.tabular.copyWith(
                  color: AppColors.primary,
                ),
              ),
              IconButton(
                onPressed: points < 100
                    ? () => onPointsChanged(points + 0.5)
                    : null,
                icon: const Icon(Icons.add, size: 18),
                visualDensity: VisualDensity.compact,
                tooltip: 'Increase marks',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _McqOptionsEditor extends StatelessWidget {
  final QuizDraftQuestion question;
  final ValueChanged<bool> onToggleMultiCorrect;
  final ValueChanged<int> onToggleOptionCorrect;
  final void Function(int optionIndex, String value) onOptionChanged;
  final VoidCallback onAddOption;
  final ValueChanged<int> onRemoveOption;

  const _McqOptionsEditor({
    required this.question,
    required this.onToggleMultiCorrect,
    required this.onToggleOptionCorrect,
    required this.onOptionChanged,
    required this.onAddOption,
    required this.onRemoveOption,
  });

  String _letterFor(int index) {
    if (index < 26) {
      return String.fromCharCode('A'.codeUnitAt(0) + index);
    }
    return '${index + 1}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(
              child: Text('Answer Options', style: AppTypography.labelMd),
            ),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                question.allowMultipleAnswers
                    ? 'Multiple correct allowed'
                    : 'Single correct',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySm,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Switch.adaptive(
              value: question.allowMultipleAnswers,
              activeThumbColor: AppColors.primary,
              onChanged: onToggleMultiCorrect,
            ),
          ],
        ),
        Text(
          question.allowMultipleAnswers
              ? 'Tap option letters to toggle all correct choices'
              : 'Tap letter to mark correct answer',
          style: AppTypography.bodySm,
        ),
        const SizedBox(height: AppSpacing.sm),

        ...List<Widget>.generate(question.options.length, (int optIndex) {
          final String letter = _letterFor(optIndex);
          final bool isCorrect =
              question.correctOptionIndices.contains(optIndex);
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Row(
              children: <Widget>[
                _OptionLetterButton(
                  letter: letter,
                  isCorrect: isCorrect,
                  onTap: () => onToggleOptionCorrect(optIndex),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _SyncedTextField(
                    fieldKey: ValueKey<String>(
                      '${question.questionId}_opt_$optIndex',
                    ),
                    value: question.options[optIndex],
                    hintText: 'Option $letter',
                    style: AppTypography.bodyMd,
                    onChanged: (String val) => onOptionChanged(optIndex, val),
                  ),
                ),
                if (question.options.length > QuizEditorViewModel.minMcqOptions)
                  IconButton(
                    onPressed: () => onRemoveOption(optIndex),
                    icon: const Icon(Icons.close, size: 18),
                    color: AppColors.onSurfaceVariant,
                    tooltip: 'Remove option $letter',
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          );
        }),

        if (question.options.length < QuizEditorViewModel.maxMcqOptions)
          Align(
            alignment: Alignment.centerLeft,
            child: ElevatedButton.icon(
              onPressed: onAddOption,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Option'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondaryButton,
                foregroundColor: AppColors.onSurface,
                elevation: 0,
                shadowColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                side: BorderSide.none,
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                shape: RoundedRectangleBorder(borderRadius: AppRadii.mdRadius),
              ),
            ),
          ),
      ],
    );
  }
}

class _TrueFalseEditor extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const _TrueFalseEditor({
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    const List<String> choices = <String>['True', 'False'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text('Select Correct Answer', style: AppTypography.labelMd),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: List<Widget>.generate(choices.length, (int i) {
            final bool selected = selectedIndex == i;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i == 0 ? AppSpacing.sm : 0),
                child: InkWell(
                  onTap: () => onSelect(i),
                  borderRadius: AppRadii.mdRadius,
                  child: AnimatedContainer(
                    duration: AppDurations.stateChange,
                    curve: AppCurves.stateChange,
                    constraints: const BoxConstraints(minHeight: 52),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.successButton
                          : AppColors.secondaryButton,
                      borderRadius: AppRadii.mdRadius,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          selected
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          size: 18,
                          color: selected
                              ? AppColors.onSecondary
                              : AppColors.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          choices[i],
                          style: AppTypography.titleMd.copyWith(
                            color: selected
                                ? AppColors.onSecondary
                                : AppColors.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _ShortAnswerEditor extends StatelessWidget {
  final QuizDraftQuestion question;
  final void Function(int index, String value) onAnswerChanged;
  final VoidCallback onAddAnswer;
  final ValueChanged<int> onRemoveAnswer;
  final ValueChanged<bool> onCaseSensitiveChanged;

  const _ShortAnswerEditor({
    required this.question,
    required this.onAnswerChanged,
    required this.onAddAnswer,
    required this.onRemoveAnswer,
    required this.onCaseSensitiveChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(
              child: Text('Accepted Short Answers', style: AppTypography.labelMd),
            ),
            Flexible(
              child: Text(
                'Case-sensitive',
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySm,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Switch.adaptive(
              value: question.caseSensitive,
              activeThumbColor: AppColors.primary,
              onChanged: onCaseSensitiveChanged,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        ...List<Widget>.generate(question.acceptedAnswers.length, (int i) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _SyncedTextField(
                    fieldKey: ValueKey<String>(
                      '${question.questionId}_short_$i',
                    ),
                    value: question.acceptedAnswers[i],
                    hintText: 'Accepted answer ${i + 1}',
                    style: AppTypography.bodyMd,
                    onChanged: (String v) => onAnswerChanged(i, v),
                  ),
                ),
                if (question.acceptedAnswers.length > 1)
                  IconButton(
                    onPressed: () => onRemoveAnswer(i),
                    icon: const Icon(Icons.close, size: 18),
                    color: AppColors.onSurfaceVariant,
                    tooltip: 'Remove accepted answer',
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          );
        }),
        ElevatedButton.icon(
          onPressed: onAddAnswer,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Add Alternate Answer'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.secondaryButton,
            foregroundColor: AppColors.onSurface,
            elevation: 0,
            shadowColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            side: BorderSide.none,
            minimumSize: const Size(0, 38),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            shape: RoundedRectangleBorder(borderRadius: AppRadii.mdRadius),
          ),
        ),
      ],
    );
  }
}

class _EssayConfigEditor extends StatelessWidget {
  final QuizDraftQuestion question;
  final bool isSuggestingRubric;
  final ValueChanged<String> onSampleAnswerChanged;
  final VoidCallback onAddCriterion;
  final VoidCallback onSuggestWithAi;
  final void Function(
    int criterionIndex, {
    String? title,
    String? description,
    double? maxMarks,
  })
  onUpdateCriterion;
  final ValueChanged<int> onRemoveCriterion;
  final VoidCallback onApproveRubric;

  const _EssayConfigEditor({
    required this.question,
    required this.isSuggestingRubric,
    required this.onSampleAnswerChanged,
    required this.onAddCriterion,
    required this.onSuggestWithAi,
    required this.onUpdateCriterion,
    required this.onRemoveCriterion,
    required this.onApproveRubric,
  });

  @override
  Widget build(BuildContext context) {
    final List<RubricCriterion> criteria = question.rubricCriteria;
    final bool hasCriteria = criteria.isNotEmpty;
    final bool sumMatches =
        (question.rubricCriteriaSum - question.points).abs() <= 0.01;
    final bool canApprove =
        hasCriteria &&
        sumMatches &&
        criteria.every(
          (RubricCriterion c) => c.title.trim().isNotEmpty && c.maxMarks > 0,
        );

    final String statusLabel = !hasCriteria
        ? 'MANUAL REVIEW'
        : (question.rubricApproved
              ? 'APPROVED · v${question.rubricVersion}'
              : 'DRAFT · v${question.rubricVersion}');
    final AppStatusTone statusTone = !hasCriteria
        ? AppStatusTone.neutral
        : (question.rubricApproved
              ? AppStatusTone.success
              : AppStatusTone.primary);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.secondaryButton,
            borderRadius: AppRadii.mdRadius,
          ),
          child: Row(
            children: <Widget>[
              const Icon(
                Icons.notes,
                size: 20,
                color: AppColors.onSurface,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Essay responses support AI Rubric grading (YES / PARTIAL / NO) with mandatory teacher review before grades publish.',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const Text(
          'Model Answer / Grading Notes (Optional)',
          style: AppTypography.labelMd,
        ),
        const SizedBox(height: AppSpacing.xs),
        _SyncedTextField(
          fieldKey: ValueKey<String>('${question.questionId}_essay_rubric'),
          value: question.sampleAnswer,
          hintText: 'Key points expected in student answer',
          minLines: 2,
          maxLines: 4,
          style: AppTypography.bodyMd,
          onChanged: onSampleAnswerChanged,
        ),
        const SizedBox(height: AppSpacing.lg),

        // AI Essay Grading Rubric Builder Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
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
                  const Expanded(
                    child: Text('Grading Rubric', style: AppTypography.titleMd),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  AppStatusBadge(label: statusLabel, tone: statusTone),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                hasCriteria
                    ? 'Total criterion marks must equal ${formatQuizMarks(question.points)} pts. Tap Approve Rubric to lock criteria for AI grading.'
                    : 'Add independent criteria (or ask AI to suggest criteria) to enable criterion-based AI Essay grading.',
                style: AppTypography.bodySm,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  ElevatedButton.icon(
                    onPressed: isSuggestingRubric ? null : onSuggestWithAi,
                    icon: isSuggestingRubric
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                AppColors.onPrimary,
                              ),
                            ),
                          )
                        : const Icon(Icons.auto_awesome, size: 16),
                    label: Text(
                      isSuggestingRubric
                          ? 'Suggesting...'
                          : 'Suggest Criteria with AI',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                      disabledBackgroundColor: AppColors.primaryDisabled,
                      disabledForegroundColor: AppColors.onPrimary,
                      elevation: 0,
                      shadowColor: Colors.transparent,
                      surfaceTintColor: Colors.transparent,
                      side: BorderSide.none,
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.mdRadius,
                      ),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: onAddCriterion,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Add Criterion'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondaryButton,
                      foregroundColor: AppColors.onSurface,
                      elevation: 0,
                      shadowColor: Colors.transparent,
                      surfaceTintColor: Colors.transparent,
                      side: BorderSide.none,
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.mdRadius,
                      ),
                    ),
                  ),
                ],
              ),
              if (hasCriteria) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                ...List<Widget>.generate(criteria.length, (int idx) {
                  final RubricCriterion criterion = criteria[idx];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Container(
                      width: double.infinity,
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
                                  'Criterion ${idx + 1}',
                                  style: AppTypography.labelMd,
                                ),
                              ),
                              IconButton(
                                onPressed: () => onRemoveCriterion(idx),
                                icon: const Icon(Icons.delete_outline, size: 18),
                                color: AppColors.error,
                                tooltip: 'Remove criterion',
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          _SyncedTextField(
                            fieldKey: ValueKey<String>(
                              '${question.questionId}_${criterion.criterionId}_title',
                            ),
                            value: criterion.title,
                            hintText: 'Criterion title (e.g. SQL Explanation)',
                            style: AppTypography.bodyMd,
                            onChanged: (String v) =>
                                onUpdateCriterion(idx, title: v),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          _SyncedTextField(
                            fieldKey: ValueKey<String>(
                              '${question.questionId}_${criterion.criterionId}_desc',
                            ),
                            value: criterion.description,
                            hintText: 'Grading expectation (optional)',
                            minLines: 1,
                            maxLines: 2,
                            style: AppTypography.bodySm,
                            onChanged: (String v) =>
                                onUpdateCriterion(idx, description: v),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: <Widget>[
                              const Expanded(
                                child: Text(
                                  'Max Marks',
                                  style: AppTypography.bodySm,
                                ),
                              ),
                              _CompactMarksStepButton(
                                icon: Icons.remove,
                                onTap: criterion.maxMarks > 0.5
                                    ? () => onUpdateCriterion(
                                        idx,
                                        maxMarks:
                                            ((criterion.maxMarks - 0.5) * 100)
                                                .round() /
                                            100,
                                      )
                                    : null,
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                ),
                                child: Text(
                                  '${formatQuizMarks(criterion.maxMarks)} pts',
                                  style: AppTypography.labelLg.tabular,
                                ),
                              ),
                              _CompactMarksStepButton(
                                icon: Icons.add,
                                onTap: () => onUpdateCriterion(
                                  idx,
                                  maxMarks:
                                      ((criterion.maxMarks + 0.5) * 100)
                                          .round() /
                                      100,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Criteria Total: ${formatQuizMarks(question.rubricCriteriaSum)} / ${formatQuizMarks(question.points)} pts',
                        style: AppTypography.labelMd.tabular.copyWith(
                          color: sumMatches
                              ? AppColors.onSuccessContainer
                              : AppColors.error,
                        ),
                      ),
                    ),
                  ],
                ),
                if (!question.rubricApproved) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: canApprove ? onApproveRubric : null,
                      icon: const Icon(Icons.verified_outlined, size: 18),
                      label: Text(
                        'Approve Rubric (v${question.rubricVersion})',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.successButton,
                        foregroundColor: AppColors.onSecondary,
                        disabledBackgroundColor: AppColors.secondaryButton,
                        disabledForegroundColor: AppColors.onSurfaceVariant,
                        elevation: 0,
                        shadowColor: Colors.transparent,
                        surfaceTintColor: Colors.transparent,
                        side: BorderSide.none,
                        minimumSize: const Size(0, 42),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.mdRadius,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CompactMarksStepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _CompactMarksStepButton({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.smRadius,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: AppColors.secondaryButton,
          borderRadius: AppRadii.smRadius,
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          size: 16,
          color: onTap != null
              ? AppColors.onSurface
              : AppColors.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _FillInBlankEditor extends StatelessWidget {
  final QuizDraftQuestion question;
  final void Function(int index, String value) onAnswerChanged;
  final ValueChanged<bool> onCaseSensitiveChanged;

  const _FillInBlankEditor({
    required this.question,
    required this.onAnswerChanged,
    required this.onCaseSensitiveChanged,
  });

  @override
  Widget build(BuildContext context) {
    final int blanks = RegExp(r'_{2,}').allMatches(question.prompt).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Blank Answers ($blanks blank${blanks == 1 ? '' : 's'} detected)',
                style: AppTypography.labelMd,
              ),
            ),
            Flexible(
              child: Text(
                'Case-sensitive',
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySm,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Switch.adaptive(
              value: question.caseSensitive,
              activeThumbColor: AppColors.primary,
              onChanged: onCaseSensitiveChanged,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        if (blanks == 0)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              'Tap "Insert Blank (___)" above or type ___ in your sentence where students should fill in a word.',
              style: AppTypography.bodySm,
            ),
          )
        else
          ...List<Widget>.generate(blanks, (int i) {
            final String value = i < question.acceptedAnswers.length
                ? question.acceptedAnswers[i]
                : '';
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _SyncedTextField(
                fieldKey: ValueKey<String>('${question.questionId}_blank_$i'),
                value: value,
                hintText: 'Blank #${i + 1} correct word/phrase',
                style: AppTypography.bodyMd,
                onChanged: (String v) => onAnswerChanged(i, v),
              ),
            );
          }),
      ],
    );
  }
}

class _MatchingPairsEditor extends StatelessWidget {
  final QuizDraftQuestion question;
  final void Function(int index, {String? left, String? right}) onPairChanged;
  final VoidCallback onAddPair;
  final ValueChanged<int> onRemovePair;

  const _MatchingPairsEditor({
    required this.question,
    required this.onPairChanged,
    required this.onAddPair,
    required this.onRemovePair,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text('Matching Pairs', style: AppTypography.labelMd),
        const SizedBox(height: AppSpacing.sm),
        ...List<Widget>.generate(question.matchingPairs.length, (int i) {
          final QuizMatchingPair pair = question.matchingPairs[i];
          return Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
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
                        'Pair ${i + 1}',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (question.matchingPairs.length >
                        QuizEditorViewModel.minMatchingPairs)
                      IconButton(
                        onPressed: () => onRemovePair(i),
                        icon: const Icon(Icons.close, size: 18),
                        color: AppColors.onSurfaceVariant,
                        tooltip: 'Remove pair ${i + 1}',
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                _SyncedTextField(
                  fieldKey: ValueKey<String>(
                    '${question.questionId}_pair_left_$i',
                  ),
                  value: pair.leftItem,
                  hintText: 'Left item (prompt)',
                  style: AppTypography.bodyMd,
                  onChanged: (String v) => onPairChanged(i, left: v),
                ),
                const SizedBox(height: AppSpacing.xs),
                _SyncedTextField(
                  fieldKey: ValueKey<String>(
                    '${question.questionId}_pair_right_$i',
                  ),
                  value: pair.rightItem,
                  hintText: 'Right item (matching answer)',
                  style: AppTypography.bodyMd,
                  onChanged: (String v) => onPairChanged(i, right: v),
                ),
              ],
            ),
          );
        }),
        ElevatedButton.icon(
          onPressed: onAddPair,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Add Pair'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.secondaryButton,
            foregroundColor: AppColors.onSurface,
            elevation: 0,
            shadowColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            side: BorderSide.none,
            minimumSize: const Size(0, 38),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            shape: RoundedRectangleBorder(borderRadius: AppRadii.mdRadius),
          ),
        ),
      ],
    );
  }
}

class _OptionalAttachmentAndFeedbackCard extends StatelessWidget {
  final String questionId;
  final String attachmentUrl;
  final String explanation;
  final ValueChanged<String> onAttachmentChanged;
  final ValueChanged<String> onExplanationChanged;

  const _OptionalAttachmentAndFeedbackCard({
    required this.questionId,
    required this.attachmentUrl,
    required this.explanation,
    required this.onAttachmentChanged,
    required this.onExplanationChanged,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasContent =
        attachmentUrl.trim().isNotEmpty || explanation.trim().isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.mdRadius,
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: hasContent,
          tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          childrenPadding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          leading: const Icon(
            Icons.tune,
            size: 18,
            color: AppColors.onSurfaceVariant,
          ),
          title: const Text(
            'Image & Explanation (Optional)',
            style: AppTypography.labelLg,
          ),
          children: <Widget>[
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Image / Attachment URL', style: AppTypography.labelMd),
            ),
            const SizedBox(height: AppSpacing.xs),
            _SyncedTextField(
              fieldKey: ValueKey<String>('${questionId}_attachment'),
              value: attachmentUrl,
              hintText: 'https://... image link (optional)',
              style: AppTypography.bodyMd,
              onChanged: onAttachmentChanged,
            ),
            const SizedBox(height: AppSpacing.md),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Explanation / Student Feedback',
                style: AppTypography.labelMd,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            _SyncedTextField(
              fieldKey: ValueKey<String>('${questionId}_explanation'),
              value: explanation,
              hintText: 'Shown on Quiz Result review (optional)',
              minLines: 2,
              maxLines: 3,
              style: AppTypography.bodyMd,
              onChanged: onExplanationChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionLetterButton extends StatelessWidget {
  final String letter;
  final bool isCorrect;
  final VoidCallback onTap;

  const _OptionLetterButton({
    required this.letter,
    required this.isCorrect,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isCorrect,
      label: isCorrect ? '$letter (Correct answer)' : 'Mark $letter as correct',
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.mdRadius,
        child: AnimatedContainer(
          duration: AppDurations.stateChange,
          curve: AppCurves.stateChange,
          width: 44,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isCorrect
                ? AppColors.successButton
                : AppColors.secondaryButton,
            borderRadius: AppRadii.mdRadius,
          ),
          child: Text(
            letter,
            style: AppTypography.labelLg.copyWith(
              color: isCorrect
                  ? AppColors.onSecondary
                  : AppColors.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _StickyQuizSaveFooter extends StatelessWidget {
  final bool isSaving;
  final VoidCallback onSavePressed;

  const _StickyQuizSaveFooter({
    required this.isSaving,
    required this.onSavePressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceElevated,
        border: Border(
          top: BorderSide(color: AppColors.outline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: AppPrimaryButton(
            label: 'Save Quiz',
            isLoading: isSaving,
            onPressed: onSavePressed,
          ),
        ),
      ),
    );
  }
}

/// Stateful text field synchronizing cleanly with dynamic model mutations
/// without losing cursor position during normal typing.
class _SyncedTextField extends StatefulWidget {
  final Key fieldKey;
  final String value;
  final String hintText;
  final TextStyle style;
  final int minLines;
  final int maxLines;
  final ValueChanged<String> onChanged;

  const _SyncedTextField({
    required this.fieldKey,
    required this.value,
    required this.hintText,
    required this.style,
    this.minLines = 1,
    this.maxLines = 1,
    required this.onChanged,
  }) : super(key: fieldKey);

  @override
  State<_SyncedTextField> createState() => _SyncedTextFieldState();
}

class _SyncedTextFieldState extends State<_SyncedTextField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant _SyncedTextField oldWidget) {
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
      style: widget.style,
      cursorColor: AppColors.primary,
      decoration: InputDecoration(
        filled: true,
        fillColor: AppColors.surfaceElevated,
        hintText: widget.hintText,
        constraints: widget.minLines == 1
            ? const BoxConstraints(minHeight: 48)
            : null,
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadii.mdRadius,
          borderSide: const BorderSide(color: AppColors.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadii.mdRadius,
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),
    );
  }
}
