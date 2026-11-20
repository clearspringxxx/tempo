import 'package:flutter/material.dart';
import 'package:tempo/app/theme/app_tokens.dart';

TextStyle sheetTitleStyle(BuildContext context, {double size = 20, Color? color}) {
  return TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w800,
    color: color ?? context.colors.onSurface,
  );
}

TextStyle sheetHeadingStyle(BuildContext context, {double size = 15, Color? color}) {
  return TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w700,
    color: color ?? context.colors.onSurface,
  );
}

TextStyle sheetOptionStyle(
  BuildContext context, {
  double size = 16,
  bool selected = false,
  Color? color,
}) {
  return TextStyle(
    fontSize: size,
    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
    color: color ?? context.colors.onSurface,
  );
}

TextStyle sheetLabelStyle(BuildContext context, {double size = 13, Color? color}) {
  return TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.3,
    color: color ?? context.tokens.muted,
  );
}

TextStyle sheetFigureStyle(BuildContext context, {double size = 40, Color? color}) {
  return TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w800,
    color: color,
  );
}

TextStyle sheetActionStyle(BuildContext context, {double size = 15, Color? color}) {
  return TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w800,
    color: color,
  );
}

TextStyle sheetBodyStyle(BuildContext context, {double size = 13.5, Color? color}) {
  return TextStyle(
    fontSize: size,
    height: 1.35,
    color: color ?? context.tokens.muted,
  );
}

class SheetTitle extends StatelessWidget {
  const SheetTitle(this.text, {super.key, this.subtitle, this.trailing});

  final String text;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(text, style: sheetTitleStyle(context)),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: sheetBodyStyle(context)),
        ],
      ],
    );

    if (trailing == null) return title;
    return Row(
      crossAxisAlignment:
          subtitle == null ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Expanded(child: title),
        const SizedBox(width: 12),
        trailing!,
      ],
    );
  }
}
