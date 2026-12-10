import 'package:flutter/material.dart';

class ShortcutBadge extends StatelessWidget {
  final String label;
  final Color color;
  final double fontSize;

  const ShortcutBadge({
    Key? key,
    required this.label,
    required this.color,
    this.fontSize = 11,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.28)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class ShortcutButtonLabel extends StatelessWidget {
  final String text;
  final String shortcut;
  final Color badgeColor;
  final TextStyle? textStyle;

  const ShortcutButtonLabel({
    Key? key,
    required this.text,
    required this.shortcut,
    required this.badgeColor,
    this.textStyle,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textStyle,
          ),
        ),
        const SizedBox(width: 8),
        ShortcutBadge(label: shortcut, color: badgeColor),
      ],
    );
  }
}
