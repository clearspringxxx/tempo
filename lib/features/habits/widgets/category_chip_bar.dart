import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tempo/app/theme/app_tokens.dart';
import 'package:tempo/core/i18n/l10n.dart';
import 'package:tempo/features/habits/data/category.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/features/habits/widgets/category_editor_sheet.dart';

/// Category names in display order: the ones the user ranked first, then the
/// rest alphabetically.
List<String> habitCategories(List<Habit> habits, List<Category> order) {
  final set = <String>{};
  for (final h in habits) {
    if (h.category.isNotEmpty) set.add(h.category);
  }
  final ranked = [for (final category in order) category.name];
  return [
    ...ranked.where(set.contains),
    ...set.where((name) => !ranked.contains(name)).toList()..sort(),
  ];
}

class CategoryChipBar extends StatelessWidget {
  const CategoryChipBar({
    super.key,
    required this.categories,
    required this.selected,
    required this.onSelected,
    this.filtered = false,
    this.onFilter,
  });

  final List<String> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;
  final bool filtered;
  final VoidCallback? onFilter;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final filter = onFilter;
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                if (categories.isNotEmpty)
                  _Chip(
                    label: context.l10n.all,
                    active: selected == null,
                    onTap: () => onSelected(null),
                    onLongPress: () => showCategoryOrderSheet(context),
                  ),
                for (final category in categories)
                  _Chip(
                    label: context.categoryLabel(category),
                    active: selected == category,
                    onTap: () => onSelected(category),
                    onLongPress: () => showCategoryOrderSheet(context),
                  ),
              ],
            ),
          ),
        ),
        if (filter != null) ...[
          const SizedBox(width: 8),
          Semantics(
            button: true,
            selected: filtered,
            label: context.l10n.today_filter,
            child: GestureDetector(
              onTap: filter,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: filtered ? scheme.primary : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  LucideIcons.listFilter,
                  size: 16,
                  color: filtered ? scheme.onPrimary : context.tokens.muted,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.active,
    required this.onTap,
    this.onLongPress,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: active,
        child: GestureDetector(
          onTap: onTap,
          onLongPress: onLongPress,
          child: AnimatedScale(
            scale: active ? 1 : 0.95,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color:
                    active ? scheme.primary : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 220),
                style: DefaultTextStyle.of(context).style.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: active ? scheme.onPrimary : context.tokens.muted,
                ),
                child: Text(label),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
