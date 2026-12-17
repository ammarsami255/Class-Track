import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../models/quiz.dart';
import '../viewmodels/quiz_editor_viewmodel.dart';

/// Modal bottom sheet configuring quiz-level settings (title, description,
/// target question count, time limit, passing score, and randomization).
class QuizSettingsSheet extends StatefulWidget {
  final QuizEditorViewModel viewModel;

  const QuizSettingsSheet({super.key, required this.viewModel});

  static Future<void> show(
    BuildContext context,
    QuizEditorViewModel viewModel,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.lg)),
        side: BorderSide(color: AppColors.outline),
      ),
      builder: (_) => QuizSettingsSheet(viewModel: viewModel),
    );
  }

  @override
  State<QuizSettingsSheet> createState() => _QuizSettingsSheetState();
}

class _QuizSettingsSheetState extends State<QuizSettingsSheet> {
  static const List<int> _presetDurations = <int>[60, 120, 300, 600];
  static const List<double> _presetPassingPercents = <double>[50, 60, 70, 80];

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _timeSecondsController;
  late final TextEditingController _passingPercentController;

  late int _questionCount;
  late int _timeLimitSeconds;
  late double _passingPercent;
  late bool _randomizeQuestions;
  late bool _randomizeOptions;

  @override
  void initState() {
    super.initState();
    final QuizEditorViewModel vm = widget.viewModel;
    _titleController = TextEditingController(text: vm.quizTitle);
    _descriptionController = TextEditingController(text: vm.quizDescription);
    _timeLimitSeconds = vm.timeLimitSeconds;
    _timeSecondsController = TextEditingController(
      text: vm.timeLimitSeconds.toString(),
    );
    _passingPercent = vm.passingScorePercent;
    _passingPercentController = TextEditingController(
      text: vm.passingScorePercent.round().toString(),
    );
    _questionCount = vm.questionCount;
    _randomizeQuestions = vm.randomizeQuestions;
    _randomizeOptions = vm.randomizeOptions;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _timeSecondsController.dispose();
    _passingPercentController.dispose();
    super.dispose();
  }

  void _applyAndClose() {
    final int? parsedSeconds = int.tryParse(_timeSecondsController.text.trim());
    final int resolvedSeconds = (parsedSeconds != null && parsedSeconds >= 30)
        ? parsedSeconds
        : _timeLimitSeconds;

    final double? parsedPassing = double.tryParse(
      _passingPercentController.text.trim(),
    );
    final double resolvedPassing = parsedPassing != null
        ? parsedPassing.clamp(0.0, 100.0)
        : _passingPercent;

    widget.viewModel.updateQuizSettings(
      title: _titleController.text.trim().isNotEmpty
          ? _titleController.text.trim()
          : widget.viewModel.quizTitle,
      description: _descriptionController.text.trim(),
      targetQuestionCount: _questionCount,
      timeLimitSeconds: resolvedSeconds,
      passingScorePercent: resolvedPassing,
      randomizeQuestions: _randomizeQuestions,
      randomizeOptions: _randomizeOptions,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final double totalMarks = widget.viewModel.totalMarks;
    final double equivalentMarks = totalMarks * (_passingPercent / 100.0);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md + bottomInset,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text('Quiz Settings', style: AppTypography.headlineMd),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    color: AppColors.onSurfaceVariant,
                    tooltip: 'Close settings',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              const Text('Quiz Title', style: AppTypography.labelMd),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                controller: _titleController,
                style: AppTypography.bodyMd,
                decoration: const InputDecoration(
                  fillColor: AppColors.surface,
                  hintText: 'e.g., Midterm Architecture Check',
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              const Text('Description (Optional)', style: AppTypography.labelMd),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                controller: _descriptionController,
                minLines: 2,
                maxLines: 3,
                style: AppTypography.bodyMd,
                decoration: const InputDecoration(
                  fillColor: AppColors.surface,
                  hintText: 'Instructions or topics covered',
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Question Count & Auto Total Marks
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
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
                        const Expanded(
                          child: Text(
                            'Total Questions',
                            style: AppTypography.titleMd,
                          ),
                        ),
                        IconButton(
                          onPressed:
                              _questionCount > QuizEditorViewModel.minQuestions
                              ? () => setState(() => _questionCount--)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline),
                          color: AppColors.onSurface,
                          tooltip: 'Decrease questions',
                        ),
                        Text(
                          '$_questionCount',
                          style: AppTypography.titleLg.tabular.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                        IconButton(
                          onPressed:
                              _questionCount < QuizEditorViewModel.maxQuestions
                              ? () => setState(() => _questionCount++)
                              : null,
                          icon: const Icon(Icons.add_circle_outline),
                          color: AppColors.onSurface,
                          tooltip: 'Increase questions',
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Total Marks (auto-summed): ${formatQuizMarks(totalMarks)} pts',
                      style: AppTypography.bodySm.tabular.copyWith(
                        color: AppColors.onSuccessContainer,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Time Limit
              const Text('Time Limit (seconds)', style: AppTypography.labelMd),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: _presetDurations.map((int sec) {
                  final bool selected = _timeLimitSeconds == sec;
                  final String label = sec >= 60 && sec % 60 == 0
                      ? '${sec ~/ 60}m (${sec}s)'
                      : '${sec}s';
                  return ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: AppColors.secondary,
                    backgroundColor: AppColors.secondaryButton,
                    labelStyle: AppTypography.labelMd.tabular.copyWith(
                      color: selected
                          ? AppColors.onSecondary
                          : AppColors.onSurface,
                    ),
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.mdRadius,
                    ),
                    onSelected: (_) {
                      setState(() {
                        _timeLimitSeconds = sec;
                        _timeSecondsController.text = sec.toString();
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                controller: _timeSecondsController,
                keyboardType: TextInputType.number,
                style: AppTypography.bodyMd.tabular,
                onChanged: (String v) {
                  final int? parsed = int.tryParse(v.trim());
                  if (parsed != null && parsed >= 30) {
                    setState(() => _timeLimitSeconds = parsed);
                  }
                },
                decoration: const InputDecoration(
                  fillColor: AppColors.surface,
                  hintText: 'Minimum 30 seconds',
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Passing Score
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  const Expanded(
                    child: Text('Passing Score (%)', style: AppTypography.labelMd),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      '≈ ${formatQuizMarks(equivalentMarks)} / ${formatQuizMarks(totalMarks)} pts',
                      textAlign: TextAlign.end,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySm.tabular,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: _presetPassingPercents.map((double pct) {
                  final bool selected = _passingPercent.round() == pct.round();
                  return ChoiceChip(
                    label: Text('${pct.round()}%'),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: AppColors.secondary,
                    backgroundColor: AppColors.secondaryButton,
                    labelStyle: AppTypography.labelMd.tabular.copyWith(
                      color: selected
                          ? AppColors.onSecondary
                          : AppColors.onSurface,
                    ),
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.mdRadius,
                    ),
                    onSelected: (_) {
                      setState(() {
                        _passingPercent = pct;
                        _passingPercentController.text = pct.round().toString();
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                controller: _passingPercentController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: AppTypography.bodyMd.tabular,
                onChanged: (String v) {
                  final double? parsed = double.tryParse(v.trim());
                  if (parsed != null) {
                    setState(() => _passingPercent = parsed.clamp(0.0, 100.0));
                  }
                },
                decoration: const InputDecoration(
                  fillColor: AppColors.surface,
                  hintText: '0 to 100',
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Randomization Switches
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppRadii.mdRadius,
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: Column(
                  children: <Widget>[
                    SwitchListTile.adaptive(
                      value: _randomizeQuestions,
                      activeThumbColor: AppColors.primary,
                      title: const Text(
                        'Randomize Question Order',
                        style: AppTypography.bodyMd,
                      ),
                      onChanged: (bool value) =>
                          setState(() => _randomizeQuestions = value),
                    ),
                    const Divider(height: 1),
                    SwitchListTile.adaptive(
                      value: _randomizeOptions,
                      activeThumbColor: AppColors.primary,
                      title: const Text(
                        'Randomize Answer Options',
                        style: AppTypography.bodyMd,
                      ),
                      onChanged: (bool value) =>
                          setState(() => _randomizeOptions = value),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              AppPrimaryButton(
                label: 'Apply Settings',
                onPressed: _applyAndClose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
