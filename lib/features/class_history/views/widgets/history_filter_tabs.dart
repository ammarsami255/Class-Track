import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../models/class_history_models.dart';

/// Segmented 3-tab filter bar matching `14_teacher_class_history` and `15_student_class_history`.
class HistoryFilterTabs extends StatelessWidget {
  final ClassHistoryFilter selectedFilter;
  final int allCount;
  final int quizCount;
  final int punchCount;
  final ValueChanged<ClassHistoryFilter> onFilterChanged;

  const HistoryFilterTabs({
    super.key,
    required this.selectedFilter,
    required this.allCount,
    required this.quizCount,
    required this.punchCount,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.mdRadius,
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _FilterTabButton(
              label: 'All ($allCount)',
              selected: selectedFilter == ClassHistoryFilter.all,
              onTap: () => onFilterChanged(ClassHistoryFilter.all),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _FilterTabButton(
              label: 'Quizzes ($quizCount)',
              selected: selectedFilter == ClassHistoryFilter.quiz,
              onTap: () => onFilterChanged(ClassHistoryFilter.quiz),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _FilterTabButton(
              label: 'Punch-In ($punchCount)',
              selected: selectedFilter == ClassHistoryFilter.punchIn,
              onTap: () => onFilterChanged(ClassHistoryFilter.punchIn),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterTabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.smRadius,
      child: AnimatedContainer(
        duration: AppDurations.stateChange,
        curve: AppCurves.stateChange,
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.surfaceElevated : Colors.transparent,
          borderRadius: AppRadii.smRadius,
          border: Border.all(
            color: selected ? AppColors.outline : Colors.transparent,
          ),
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: AppTypography.labelMd.copyWith(
              color: selected ? AppColors.primary : AppColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
