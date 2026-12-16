import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Grouped list container matching University Account, Device Permissions, and Enrolled Students cards.
class AppGroupedCard extends StatelessWidget {
  final List<Widget> children;

  const AppGroupedCard({
    super.key,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.lgRadius,
        border: Border.all(color: AppColors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: _buildDividedChildren(),
      ),
    );
  }

  List<Widget> _buildDividedChildren() {
    if (children.isEmpty) return const <Widget>[];
    final List<Widget> items = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i < children.length - 1) {
        items.add(
          const Divider(
            height: 1,
            thickness: 1,
            color: AppColors.outlineVariant,
          ),
        );
      }
    }
    return items;
  }
}
