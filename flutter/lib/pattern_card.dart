// 2.7 The card for one pattern, the same on every Patterns page and in Search:
// picture, name with the action buttons under it, and the "On prop" switch.

import 'package:flutter/material.dart';
import 'package:PixelProps/app_theme.dart';

/// One action button's look. The tap is handled by whatever is around it.
class PatternActionIcon extends StatelessWidget {
  const PatternActionIcon(this.icon, this.label, {super.key, this.danger = false});

  final IconData icon;
  final String label; // shown when the button is held, and read out by a screen reader
  final bool danger; // red: deletes something

  @override
  Widget build(BuildContext context) {
    final Color colour = danger ? const Color(0xFFFF6B6B) : AppColors.orange;
    return Tooltip(
      message: label,
      child: Container(
        width: 40,
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.surfaceRaised,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(icon, size: 20, color: colour, semanticLabel: label),
      ),
    );
  }
}

class PatternCard extends StatelessWidget {
  const PatternCard({
    super.key,
    required this.picture,
    required this.name,
    this.subtitle,
    this.onProp,
    this.actions = const [],
  });

  final Widget picture;
  final Widget name;
  final Widget? subtitle;
  final Widget? onProp; // the switch, if this pattern can be put on the prop
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(10, 3, 10, 3),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
        child: Row(children: [
          Container(
            width: 64,
            height: 64,
            clipBehavior: Clip.antiAlias,
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(10),
            ),
            child: picture,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                DefaultTextStyle.merge(
                  style: heading(size: 14.5, colour: AppColors.text),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  child: SizedBox(width: double.infinity, child: name),
                ),
                if (subtitle != null) subtitle!,
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: actions),
                ],
              ],
            ),
          ),
          if (onProp != null)
            Column(mainAxisSize: MainAxisSize.min, children: [
              onProp!,
              const Text('On prop',
                  style: TextStyle(color: AppColors.mutedText, fontSize: 11)),
            ]),
        ]),
      ),
    );
  }
}
