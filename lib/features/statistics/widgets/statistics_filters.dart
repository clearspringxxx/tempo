import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tempo/app/theme/app_tokens.dart';
import 'package:tempo/core/i18n/l10n.dart';
import 'package:tempo/features/habits/data/habit.dart';
import 'package:tempo/core/widgets/glass.dart';
import 'package:tempo/core/extensions/color_extensions.dart';

class HabitFilter extends StatelessWidget {
  const HabitFilter({
    super.key,
    required this.habits,
    required this.selected,
    required this.onSelected,
  });

  final List<Habit> habits;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _FilterChip(
            label: context.l10n.all,
            color: context.colors.primary,
            active: selected == null,
            onTap: () => onSelected(null),
          ),
          for (final habit in habits)
            _FilterChip(
              label: habit.name,
              color: habit.color.shownIn(context),
              active: selected == habit.id,
              onTap: () => onSelected(habit.id),
            ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.color,
    required this.active,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: active,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? color : context.colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: active
                    ? (color.computeLuminance() > 0.55
                        ? Colors.black
                        : Colors.white)
                    : context.tokens.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PeriodSelector extends StatelessWidget {
  const PeriodSelector({
    super.key,
    required this.options,
    required this.index,
    required this.onChanged,
  });

  final List<String> options;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              alignment: Alignment(-1 + index.toDouble(), 0),
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutBack,
              child: FractionallySizedBox(
                widthFactor: 1 / options.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < options.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 220),
                          style: DefaultTextStyle.of(context).style.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: i == index
                                ? scheme.onPrimary
                                : context.tokens.muted,
                          ),
                          child: Text(
                            options[i],
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class PeriodNavigator extends StatelessWidget {
  const PeriodNavigator({
    super.key,
    required this.label,
    required this.canGoForward,
    required this.onChanged,
  });

  final String label;
  final bool canGoForward;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _ArrowButton(
          icon: LucideIcons.chevronLeft,
          onTap: () {
            onChanged(-1);
          },
        ),
        Flexible(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: context.colors.onSurface,
                ),
              ),
            ),
          ),
        ),
        _ArrowButton(
          icon: LucideIcons.chevronRight,
          onTap: canGoForward
              ? () {
                  onChanged(1);
                }
              : null,
        ),
      ],
    );
  }
}

class YearNavigator extends StatelessWidget {
  const YearNavigator({
    super.key,
    required this.year,
    required this.canGoForward,
    required this.onChanged,
  });

  final int year;
  final bool canGoForward;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _ArrowButton(
          icon: LucideIcons.chevronLeft,
          onTap: () {
            onChanged(-1);
          },
        ),
        SizedBox(
          width: 96,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$year',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: context.colors.onSurface,
              ),
            ),
          ),
        ),
        _ArrowButton(
          icon: LucideIcons.chevronRight,
          onTap: canGoForward
              ? () {
                  onChanged(1);
                }
              : null,
        ),
      ],
    );
  }
}

class _ArrowButton extends StatelessWidget {
  const _ArrowButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tap = onTap;
    return AnimatedOpacity(
      opacity: tap == null ? 0.35 : 1,
      duration: const Duration(milliseconds: 200),
      child: IgnorePointer(
        ignoring: tap == null,
        child: GlassIconButton(icon: icon, size: 38, onTap: tap ?? () {}),
      ),
    );
  }
}

