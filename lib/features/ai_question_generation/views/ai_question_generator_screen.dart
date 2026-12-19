import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/state_feedback_views.dart';
import '../../quiz/models/quiz_draft.dart';
import '../../quiz/models/quiz_question.dart';
import '../models/question_generation_models.dart';
import '../viewmodels/question_generation_viewmodel.dart';

/// Isolated screen for configuring AI question generation, reviewing drafts,
/// editing or regenerating items, and explicitly approving them before import.
class AiQuestionGeneratorScreen extends StatefulWidget {
  final AiQuestionGeneratorArgs args;

  const AiQuestionGeneratorScreen({super.key, required this.args});

  @override
  State<AiQuestionGeneratorScreen> createState() =>
      _AiQuestionGeneratorScreenState();
}

class _AiQuestionGeneratorScreenState extends State<AiQuestionGeneratorScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<QuestionGenerationViewModel>().initialize(widget.args);
    });
  }

  void _handleApprove(QuestionGenerationViewModel viewModel) {
    FocusScope.of(context).unfocus();
    final List<QuizDraftQuestion>? approved = viewModel.approveDrafts();
    if (approved == null || !mounted) return;
    Navigator.of(context).pop(approved);
  }

  @override
  Widget build(BuildContext context) {
    final QuestionGenerationViewModel viewModel = context
        .watch<QuestionGenerationViewModel>();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _GeneratorHeader(
              courseCode: widget.args.courseCode,
              isReviewStage: viewModel.stage == QuestionGenerationStage.review,
              isBusy: viewModel.isBusy,
              onBack: () => Navigator.of(context).pop(null),
              onEditTopic: viewModel.backToConfigure,
            ),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.pageX,
                  AppSpacing.md,
                  AppSpacing.pageX,
                  AppSpacing.lg,
                ),
                child: viewModel.stage == QuestionGenerationStage.configure
                    ? _ConfigurePhaseBody(viewModel: viewModel)
                    : _ReviewPhaseBody(viewModel: viewModel),
              ),
            ),
            if (viewModel.stage == QuestionGenerationStage.configure)
              _ConfigureFooter(
                isBusy: viewModel.isGenerating,
                onGenerate: () {
                  FocusScope.of(context).unfocus();
                  viewModel.generateQuestions();
                },
              )
            else
              _ReviewFooter(
                draftCount: viewModel.drafts.length,
                totalPoints: viewModel.drafts.fold<double>(
                  0.0,
                  (double sum, GeneratedQuestionDraft d) => sum + d.points,
                ),
                isBusy: viewModel.isBusy,
                onCancel: () => Navigator.of(context).pop(null),
                onApprove: () => _handleApprove(viewModel),
              ),
          ],
        ),
      ),
    );
  }
}

class _GeneratorHeader extends StatelessWidget {
  final String courseCode;
  final bool isReviewStage;
  final bool isBusy;
  final VoidCallback onBack;
  final VoidCallback onEditTopic;

  const _GeneratorHeader({
    required this.courseCode,
    required this.isReviewStage,
    required this.isBusy,
    required this.onBack,
    required this.onEditTopic,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageX,
        vertical: AppSpacing.sm + 2,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.outlineVariant)),
      ),
      child: Row(
        children: <Widget>[
          IconButton(
            onPressed: isBusy ? null : onBack,
            tooltip: 'Back to Quiz Editor',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: const Icon(Icons.arrow_back, color: AppColors.onSurface),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text('Generate with AI', style: AppTypography.titleMd),
                Text(
                  isReviewStage
                      ? '$courseCode · Review Drafts'
                      : '$courseCode · Lecture Setup',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelMd,
                ),
              ],
            ),
          ),
          if (isReviewStage) ...<Widget>[
            const SizedBox(width: AppSpacing.xs),
            ElevatedButton(
              onPressed: isBusy ? null : onEditTopic,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondaryButton,
                foregroundColor: AppColors.onSurface,
                disabledBackgroundColor: AppColors.secondaryButtonDisabled,
                elevation: 0,
                shadowColor: Colors.transparent,
                side: BorderSide.none,
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm + 4,
                  vertical: AppSpacing.xs,
                ),
                shape: RoundedRectangleBorder(borderRadius: AppRadii.smRadius),
              ),
              child: const Text('Edit Topic', style: AppTypography.labelLg),
            ),
          ],
        ],
      ),
    );
  }
}

class _ConfigurePhaseBody extends StatelessWidget {
  final QuestionGenerationViewModel viewModel;

  const _ConfigurePhaseBody({required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final int maxBound = viewModel.maxAllowedCount > 0
        ? viewModel.maxAllowedCount
        : QuestionGenerationConstraints.maxQuestions;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.secondaryContainer,
            borderRadius: AppRadii.mdRadius,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(
                Icons.auto_awesome_outlined,
                color: AppColors.onSecondaryContainer,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'AI creates editable draft questions from your lecture topic. Nothing is saved to the quiz until you review and approve them.',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        if (viewModel.errorMessage != null) ...<Widget>[
          AppErrorBanner(message: viewModel.errorMessage!),
          const SizedBox(height: AppSpacing.md),
        ],

        Text(
          'Lecture Title *',
          style: AppTypography.labelMd.copyWith(color: AppColors.onSurface),
        ),
        const SizedBox(height: AppSpacing.xs),
        _SyncedField(
          key: const ValueKey<String>('lecture_title_input'),
          value: viewModel.lectureTitle,
          enabled: !viewModel.isBusy,
          hintText: 'e.g. ACID Properties & Transaction Isolation',
          maxLength: QuestionGenerationConstraints.maxTitleChars,
          onChanged: viewModel.setLectureTitle,
        ),
        const SizedBox(height: AppSpacing.md),

        Text(
          'Lecture Context / Learning Objectives (Optional)',
          style: AppTypography.labelMd.copyWith(color: AppColors.onSurface),
        ),
        const SizedBox(height: AppSpacing.xs),
        _SyncedField(
          key: const ValueKey<String>('lecture_context_input'),
          value: viewModel.lectureContext,
          enabled: !viewModel.isBusy,
          hintText:
              'Optional: describe key concepts, definitions, or learning outcomes to cover...',
          minLines: 3,
          maxLines: 6,
          maxLength: QuestionGenerationConstraints.maxContextChars,
          onChanged: viewModel.setLectureContext,
        ),
        const SizedBox(height: AppSpacing.md),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.mdRadius,
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Number of Questions',
                style: AppTypography.titleMd,
              ),
              const SizedBox(height: 2),
              Text(
                'Allowed range: ${QuestionGenerationConstraints.minQuestions}–$maxBound questions per batch',
                style: AppTypography.bodySm,
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: <Widget>[
                  _StepperButton(
                    key: const ValueKey<String>('decrement_count_btn'),
                    icon: Icons.remove,
                    tooltip: 'Decrease question count',
                    onPressed: viewModel.isBusy
                        ? null
                        : viewModel.decrementQuestionCount,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  SizedBox(
                    width: 96,
                    child: _SyncedField(
                      key: const ValueKey<String>('question_count_input'),
                      value: viewModel.questionCountInput,
                      enabled: !viewModel.isBusy,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      hintText: '1–$maxBound',
                      style: AppTypography.titleMd.tabular,
                      onChanged: viewModel.setQuestionCountInput,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _StepperButton(
                    key: const ValueKey<String>('increment_count_btn'),
                    icon: Icons.add,
                    tooltip: 'Increase question count',
                    onPressed: viewModel.isBusy
                        ? null
                        : viewModel.incrementQuestionCount,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        Text(
          'Allowed Question Formats',
          style: AppTypography.labelMd.copyWith(color: AppColors.onSurface),
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs + 2,
          runSpacing: AppSpacing.xs + 2,
          children: QuestionGenerationConstraints.supportedTypes.map((
            QuizQuestionType type,
          ) {
            final bool selected = viewModel.selectedTypes.contains(type);
            return InkWell(
              onTap: viewModel.isBusy
                  ? null
                  : () => viewModel.toggleQuestionType(type),
              borderRadius: AppRadii.smRadius,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm + 4,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.secondary
                      : AppColors.surfaceElevated,
                  borderRadius: AppRadii.smRadius,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      selected
                          ? Icons.check_box
                          : Icons.check_box_outline_blank,
                      size: 16,
                      color: selected
                          ? AppColors.onSecondary
                          : AppColors.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      type.displayLabel,
                      style: AppTypography.labelLg.copyWith(
                        fontSize: 13,
                        color: selected
                            ? AppColors.onSecondary
                            : AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(growable: false),
        ),

        if (viewModel.isGenerating) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadii.mdRadius,
              border: Border.all(color: AppColors.outline),
            ),
            child: Row(
              children: <Widget>[
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'Generating ${viewModel.questionCount} validated draft question(s) for "${viewModel.lectureTitle.trim()}"...',
                    style: AppTypography.bodyMd,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ReviewPhaseBody extends StatelessWidget {
  final QuestionGenerationViewModel viewModel;

  const _ReviewPhaseBody({required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final List<GeneratedQuestionDraft> drafts = viewModel.drafts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.mdRadius,
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${drafts.length} Draft Question(s) for Review',
                style: AppTypography.titleMd,
              ),
              const SizedBox(height: 2),
              Text(
                'Topic: ${viewModel.lectureTitle.trim()}',
                style: AppTypography.bodySm,
              ),
              const SizedBox(height: 4),
              Text(
                'Edit wording, change answers, remove unwanted items, or regenerate before clicking Approve.',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSecondaryContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  AppSecondaryButton(
                    label: viewModel.isGenerating
                        ? 'Regenerating...'
                        : 'Regenerate All',
                    icon: Icons.autorenew,
                    expand: false,
                    minHeight: 40,
                    onPressed: viewModel.isBusy
                        ? null
                        : () {
                            FocusScope.of(context).unfocus();
                            viewModel.regenerateAll();
                          },
                  ),
                  AppSecondaryButton(
                    label: 'Adjust Topic',
                    icon: Icons.tune,
                    expand: false,
                    minHeight: 40,
                    onPressed: viewModel.isBusy
                        ? null
                        : viewModel.backToConfigure,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        if (viewModel.errorMessage != null) ...<Widget>[
          AppErrorBanner(message: viewModel.errorMessage!),
          const SizedBox(height: AppSpacing.md),
        ],

        if (drafts.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadii.mdRadius,
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Column(
              children: <Widget>[
                const Icon(
                  Icons.layers_clear_outlined,
                  size: 32,
                  color: AppColors.onSurfaceVariant,
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  'No draft questions left',
                  style: AppTypography.titleMd,
                ),
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  'Tap Regenerate All to create a new set, or adjust your lecture topic.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySm,
                ),
                const SizedBox(height: AppSpacing.md),
                AppPrimaryButton(
                  label: 'Regenerate All',
                  icon: Icons.autorenew,
                  expand: false,
                  isLoading: viewModel.isGenerating,
                  onPressed: viewModel.isBusy
                      ? null
                      : viewModel.regenerateAll,
                ),
              ],
            ),
          )
        else
          ...List<Widget>.generate(drafts.length, (int i) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: _DraftQuestionCard(
                key: ValueKey<String>(drafts[i].draftId),
                index: i,
                draft: drafts[i],
                viewModel: viewModel,
              ),
            );
          }),
      ],
    );
  }
}

class _DraftQuestionCard extends StatelessWidget {
  final int index;
  final GeneratedQuestionDraft draft;
  final QuestionGenerationViewModel viewModel;

  const _DraftQuestionCard({
    super.key,
    required this.index,
    required this.draft,
    required this.viewModel,
  });

  @override
  Widget build(BuildContext context) {
    final bool isRegeneratingThis = viewModel.regeneratingIndex == index;
    final bool locked = viewModel.isBusy;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.mdRadius,
        border: Border.all(
          color: isRegeneratingThis ? AppColors.primary : AppColors.outline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.xs + 2,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm + 2,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: AppRadii.smRadius,
                      ),
                      child: Text(
                        'Draft Q${index + 1}',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryContainer,
                        borderRadius: AppRadii.smRadius,
                      ),
                      child: Text(
                        draft.type.displayLabel,
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              IconButton(
                key: ValueKey<String>('regen_draft_$index'),
                tooltip: 'Regenerate question ${index + 1}',
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                padding: EdgeInsets.zero,
                onPressed: locked
                    ? null
                    : () {
                        FocusScope.of(context).unfocus();
                        viewModel.regenerateSingleQuestion(index);
                      },
                icon: isRegeneratingThis
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AppColors.primary,
                          ),
                        ),
                      )
                    : const Icon(Icons.refresh, color: AppColors.primary),
              ),
              IconButton(
                key: ValueKey<String>('remove_draft_$index'),
                tooltip: 'Remove draft ${index + 1}',
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                padding: EdgeInsets.zero,
                onPressed: locked
                    ? null
                    : () {
                        FocusScope.of(context).unfocus();
                        viewModel.removeDraftQuestion(index);
                      },
                icon: const Icon(
                  Icons.delete_outline,
                  color: AppColors.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Type selector
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: QuestionGenerationConstraints.supportedTypes.map((
              QuizQuestionType t,
            ) {
              final bool active = draft.type == t;
              return InkWell(
                onTap: locked ? null : () => viewModel.updateDraftType(index, t),
                borderRadius: AppRadii.smRadius,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm + 2,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.secondary
                        : AppColors.surfaceElevated,
                    borderRadius: AppRadii.smRadius,
                  ),
                  child: Text(
                    t.displayLabel,
                    style: AppTypography.labelSm.copyWith(
                      color: active
                          ? AppColors.onSecondary
                          : AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Marks selector
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              const Text('Marks:', style: AppTypography.labelMd),
              ...<double>[1.0, 2.0, 5.0].map((double preset) {
                final bool active = (draft.points - preset).abs() < 0.01;
                return InkWell(
                  onTap: locked
                      ? null
                      : () => viewModel.updateDraftPoints(index, preset),
                  borderRadius: AppRadii.smRadius,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: active
                          ? AppColors.primary
                          : AppColors.surfaceElevated,
                      borderRadius: AppRadii.smRadius,
                    ),
                    child: Text(
                      '${preset.toInt()} pt',
                      style: AppTypography.labelSm.copyWith(
                        color: active
                            ? AppColors.onPrimary
                            : AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                );
              }),
              _MiniAdjustIcon(
                icon: Icons.remove,
                onPressed: locked
                    ? null
                    : () => viewModel.updateDraftPoints(
                        index,
                        draft.points - 0.5,
                      ),
              ),
              Text(
                draft.points == draft.points.roundToDouble()
                    ? '${draft.points.toInt()} pt'
                    : '${draft.points.toStringAsFixed(1)} pt',
                style: AppTypography.labelLg.tabular.copyWith(
                  color: AppColors.primary,
                ),
              ),
              _MiniAdjustIcon(
                icon: Icons.add,
                onPressed: locked
                    ? null
                    : () => viewModel.updateDraftPoints(
                        index,
                        draft.points + 0.5,
                      ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          const Text('Question Title (Optional)', style: AppTypography.labelMd),
          const SizedBox(height: 4),
          _SyncedField(
            key: ValueKey<String>('draft_title_${draft.draftId}'),
            value: draft.title,
            enabled: !locked,
            hintText: 'Short heading (optional)',
            onChanged: (String v) => viewModel.updateDraftTitle(index, v),
          ),
          const SizedBox(height: AppSpacing.sm),

          const Text('Question Prompt *', style: AppTypography.labelMd),
          const SizedBox(height: 4),
          _SyncedField(
            key: ValueKey<String>('draft_prompt_${draft.draftId}'),
            value: draft.prompt,
            enabled: !locked,
            hintText: 'Enter question prompt...',
            minLines: 2,
            maxLines: 5,
            onChanged: (String v) => viewModel.updateDraftPrompt(index, v),
          ),
          const SizedBox(height: AppSpacing.sm),

          _DraftTypeAnswerEditor(
            index: index,
            draft: draft,
            locked: locked,
            viewModel: viewModel,
          ),

          const SizedBox(height: AppSpacing.sm),
          const Text('Feedback / Explanation (Optional)', style: AppTypography.labelMd),
          const SizedBox(height: 4),
          _SyncedField(
            key: ValueKey<String>('draft_expl_${draft.draftId}'),
            value: draft.explanation,
            enabled: !locked,
            hintText: 'Optional explanation shown after quiz submission...',
            minLines: 1,
            maxLines: 3,
            onChanged: (String v) =>
                viewModel.updateDraftExplanation(index, v),
          ),
        ],
      ),
    );
  }
}

class _DraftTypeAnswerEditor extends StatelessWidget {
  final int index;
  final GeneratedQuestionDraft draft;
  final bool locked;
  final QuestionGenerationViewModel viewModel;

  const _DraftTypeAnswerEditor({
    required this.index,
    required this.draft,
    required this.locked,
    required this.viewModel,
  });

  @override
  Widget build(BuildContext context) {
    switch (draft.type) {
      case QuizQuestionType.mcq:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Options (tap circle to mark correct answer)',
              style: AppTypography.labelMd,
            ),
            const SizedBox(height: 6),
            ...List<Widget>.generate(draft.options.length, (int optIdx) {
              final bool isCorrect = draft.correctOptionIndex == optIdx;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: <Widget>[
                    InkWell(
                      onTap: locked
                          ? null
                          : () => viewModel.setCorrectOptionIndex(index, optIdx),
                      borderRadius: AppRadii.smRadius,
                      child: Container(
                        width: 40,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isCorrect
                              ? AppColors.successContainer
                              : AppColors.surfaceElevated,
                          borderRadius: AppRadii.smRadius,
                        ),
                        child: Icon(
                          isCorrect
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          size: 20,
                          color: isCorrect
                              ? AppColors.onSuccessContainer
                              : AppColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs + 2),
                    Expanded(
                      child: _SyncedField(
                        key: ValueKey<String>(
                          'draft_${draft.draftId}_opt_$optIdx',
                        ),
                        value: draft.options[optIdx],
                        enabled: !locked,
                        hintText: 'Option ${optIdx + 1}',
                        onChanged: (String v) =>
                            viewModel.updateMcqOption(index, optIdx, v),
                      ),
                    ),
                    if (draft.options.length > 2) ...<Widget>[
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Remove option',
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 40,
                        ),
                        onPressed: locked
                            ? null
                            : () => viewModel.removeMcqOption(index, optIdx),
                        icon: const Icon(
                          Icons.close,
                          size: 18,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
            if (draft.options.length < 10)
              AppSecondaryButton(
                label: 'Add Option',
                icon: Icons.add,
                expand: false,
                minHeight: 38,
                onPressed: locked ? null : () => viewModel.addMcqOption(index),
              ),
          ],
        );

      case QuizQuestionType.trueFalse:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Correct Answer', style: AppTypography.labelMd),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                Expanded(
                  child: _ChoiceButton(
                    label: 'True',
                    selected: draft.correctOptionIndex == 0,
                    onTap: locked
                        ? null
                        : () => viewModel.setCorrectOptionIndex(index, 0),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _ChoiceButton(
                    label: 'False',
                    selected: draft.correctOptionIndex == 1,
                    onTap: locked
                        ? null
                        : () => viewModel.setCorrectOptionIndex(index, 1),
                  ),
                ),
              ],
            ),
          ],
        );

      case QuizQuestionType.shortAnswer:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Accepted Short Answers (case-insensitive)',
              style: AppTypography.labelMd,
            ),
            const SizedBox(height: 6),
            ...List<Widget>.generate(draft.acceptedAnswers.length, (int ansIdx) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: _SyncedField(
                        key: ValueKey<String>(
                          'draft_${draft.draftId}_ans_$ansIdx',
                        ),
                        value: draft.acceptedAnswers[ansIdx],
                        enabled: !locked,
                        hintText: 'Accepted answer ${ansIdx + 1}',
                        onChanged: (String v) => viewModel
                            .updateShortAnswerAccepted(index, ansIdx, v),
                      ),
                    ),
                    if (draft.acceptedAnswers.length > 1) ...<Widget>[
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Remove accepted answer',
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 40,
                        ),
                        onPressed: locked
                            ? null
                            : () => viewModel.removeShortAnswerAccepted(
                                index,
                                ansIdx,
                              ),
                        icon: const Icon(
                          Icons.close,
                          size: 18,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
            if (draft.acceptedAnswers.length < 6)
              AppSecondaryButton(
                label: 'Add Accepted Answer',
                icon: Icons.add,
                expand: false,
                minHeight: 38,
                onPressed: locked
                    ? null
                    : () => viewModel.addShortAnswerAccepted(index),
              ),
          ],
        );

      case QuizQuestionType.essay:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Reference / Model Answer (Optional)',
              style: AppTypography.labelMd,
            ),
            const SizedBox(height: 6),
            _SyncedField(
              key: ValueKey<String>('draft_sample_${draft.draftId}'),
              value: draft.sampleAnswer,
              enabled: !locked,
              hintText:
                  'Optional expected answer guidance (graded manually or with rubric later)...',
              minLines: 2,
              maxLines: 4,
              onChanged: (String v) =>
                  viewModel.updateDraftSampleAnswer(index, v),
            ),
          ],
        );

      case QuizQuestionType.fillInTheBlank:
      case QuizQuestionType.matching:
        return const SizedBox.shrink();
    }
  }
}

class _ChoiceButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _ChoiceButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(
        selected ? Icons.check_circle : Icons.radio_button_unchecked,
        size: 18,
        color: selected
            ? AppColors.onSuccessContainer
            : AppColors.onSurfaceVariant,
      ),
      label: Text(
        label,
        style: AppTypography.labelLg.copyWith(
          color: selected ? AppColors.onSuccessContainer : AppColors.onSurface,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: selected
            ? AppColors.successContainer
            : AppColors.surfaceElevated,
        foregroundColor: AppColors.onSurface,
        elevation: 0,
        shadowColor: Colors.transparent,
        side: BorderSide.none,
        minimumSize: const Size(0, 44),
        shape: RoundedRectangleBorder(borderRadius: AppRadii.smRadius),
      ),
    );
  }
}

class _ConfigureFooter extends StatelessWidget {
  final bool isBusy;
  final VoidCallback onGenerate;

  const _ConfigureFooter({
    required this.isBusy,
    required this.onGenerate,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageX,
        AppSpacing.sm + 4,
        AppSpacing.pageX,
        AppSpacing.md,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.outlineVariant)),
      ),
      child: AppPrimaryButton(
        key: const ValueKey<String>('generate_questions_cta'),
        label: 'Generate Questions',
        icon: Icons.auto_awesome_outlined,
        isLoading: isBusy,
        onPressed: isBusy ? null : onGenerate,
      ),
    );
  }
}

class _ReviewFooter extends StatelessWidget {
  final int draftCount;
  final double totalPoints;
  final bool isBusy;
  final VoidCallback onCancel;
  final VoidCallback onApprove;

  const _ReviewFooter({
    required this.draftCount,
    required this.totalPoints,
    required this.isBusy,
    required this.onCancel,
    required this.onApprove,
  });

  @override
  Widget build(BuildContext context) {
    final String ptsLabel = totalPoints == totalPoints.roundToDouble()
        ? '${totalPoints.toInt()} pts'
        : '${totalPoints.toStringAsFixed(1)} pts';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageX,
        AppSpacing.sm + 4,
        AppSpacing.pageX,
        AppSpacing.md,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.outlineVariant)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '$draftCount question(s) ready · $ptsLabel total (adds as drafts until Quiz Save)',
            style: AppTypography.labelMd,
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                flex: 2,
                child: AppSecondaryButton(
                  key: const ValueKey<String>('cancel_ai_drafts_btn'),
                  label: 'Cancel',
                  onPressed: isBusy ? null : onCancel,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                flex: 3,
                child: AppPrimaryButton(
                  key: const ValueKey<String>('approve_ai_drafts_btn'),
                  label: 'Approve & Add ($draftCount)',
                  icon: Icons.check_circle_outline,
                  onPressed: isBusy || draftCount == 0 ? null : onApprove,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  const _StepperButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      style: IconButton.styleFrom(
        backgroundColor: AppColors.secondaryButton,
        disabledBackgroundColor: AppColors.secondaryButtonDisabled,
        foregroundColor: AppColors.onSurface,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.smRadius),
      ),
      icon: Icon(icon, size: 20),
    );
  }
}

class _MiniAdjustIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;

  const _MiniAdjustIcon({required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.secondaryButton,
        foregroundColor: AppColors.onSurface,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.smRadius),
      ),
      icon: Icon(icon, size: 16),
    );
  }
}

class _SyncedField extends StatefulWidget {
  final String value;
  final bool enabled;
  final String? hintText;
  final int minLines;
  final int maxLines;
  final int? maxLength;
  final TextAlign textAlign;
  final TextInputType? keyboardType;
  final TextStyle? style;
  final ValueChanged<String> onChanged;

  const _SyncedField({
    super.key,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.hintText,
    this.minLines = 1,
    this.maxLines = 1,
    this.maxLength,
    this.textAlign = TextAlign.start,
    this.keyboardType,
    this.style,
  });

  @override
  State<_SyncedField> createState() => _SyncedFieldState();
}

class _SyncedFieldState extends State<_SyncedField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
    _focusNode = FocusNode();
  }

  @override
  void didUpdateWidget(covariant _SyncedField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text && !_focusNode.hasFocus) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      enabled: widget.enabled,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      maxLength: widget.maxLength,
      textAlign: widget.textAlign,
      keyboardType: widget.keyboardType,
      style: widget.style ?? AppTypography.bodyMd,
      onChanged: widget.onChanged,
      decoration: InputDecoration(
        hintText: widget.hintText,
        counterText: '',
        isDense: true,
        filled: true,
        fillColor: AppColors.surfaceElevated,
        hintStyle: AppTypography.bodySm,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm + 4,
          vertical: AppSpacing.sm + 2,
        ),
        border: OutlineInputBorder(
          borderRadius: AppRadii.smRadius,
          borderSide: const BorderSide(color: AppColors.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadii.smRadius,
          borderSide: const BorderSide(color: AppColors.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadii.smRadius,
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),
    );
  }
}
