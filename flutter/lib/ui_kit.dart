// Shared building blocks for the settings screens, so they all share one
// look: section cards with an orange icon and title, roomy input fields,
// full-width buttons and info rows.

import 'package:flutter/material.dart';
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/app_theme.dart';

/// A settings screen: top bar plus a scrolling column of cards.
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.title,
    required this.children,
    this.appBar,
  });

  final String title;
  final List<Widget> children;
  final PreferredSizeWidget? appBar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar ?? AppBar(title: LogoTitle(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
          children: children,
        ),
      ),
    );
  }
}

/// A card with an optional icon + title + one-line explanation at the top.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    this.title,
    this.icon,
    this.subtitle,
    required this.children,
  });

  final String? title;
  final IconData? icon;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: AppColors.orange, size: 22),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(title!,
                        style: heading(size: 17, colour: AppColors.text)),
                  ),
                ],
              ),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(subtitle!,
                    style: const TextStyle(
                        color: AppColors.subtitleText,
                        fontSize: 13.5,
                        height: 1.35)),
              ),
            if (title != null || subtitle != null) const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Small grey label above an input.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, left: 2),
      child: Text(text,
          style: const TextStyle(
              color: AppColors.mutedText,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.3)),
    );
  }
}

/// Rounded, filled input style used by every text field on these screens.
InputDecoration fieldDecoration(
    {String? hint, IconData? icon, Widget? suffix}) {
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: c, width: w));
  return InputDecoration(
    hintText: hint,
    prefixIcon:
        icon == null ? null : Icon(icon, color: AppColors.mutedText, size: 20),
    suffixIcon: suffix,
    filled: true,
    fillColor: AppColors.background,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: border(AppColors.border),
    enabledBorder: border(AppColors.border),
    focusedBorder: border(AppColors.cyan, 2),
    errorBorder: border(Colors.redAccent),
    focusedErrorBorder: border(Colors.redAccent, 2),
  );
}

/// Full-width orange button for the main action on a screen.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton(
      {super.key, required this.label, required this.onPressed, this.icon});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon ?? Icons.check_rounded),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 15),
          textStyle: heading(size: 16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }
}

/// Full-width outlined button for secondary actions.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton(
      {super.key,
      required this.label,
      required this.onPressed,
      this.icon,
      this.danger = false});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final colour = danger ? const Color(0xFFFF6B6B) : AppColors.orange;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon ?? Icons.chevron_right_rounded),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: colour,
          side: BorderSide(color: colour),
          padding: const EdgeInsets.symmetric(vertical: 14),
          textStyle: heading(size: 15),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }
}

/// Label on the left, value on the right.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Text(label,
              style: const TextStyle(color: AppColors.mutedText, fontSize: 14)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(value,
                textAlign: TextAlign.right,
                style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}

/// Orange-edged tip box.
class NoteBox extends StatelessWidget {
  const NoteBox(this.text, {super.key, this.icon = Icons.info_outline_rounded});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.orangeLight,
        border: Border.all(color: AppColors.orange.withValues(alpha: 0.7)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.orange, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    color: AppColors.text, fontSize: 14, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

/// A tappable chip for picking one option from a few.
Widget choiceChip(
    {required String label,
    required bool selected,
    required VoidCallback onTap}) {
  return ChoiceChip(
    label: Text(label),
    selected: selected,
    showCheckmark: false,
    onSelected: (_) => onTap(),
    selectedColor: AppColors.cyanDim,
    backgroundColor: AppColors.surfaceRaised,
    side: BorderSide(color: selected ? AppColors.cyan : AppColors.border),
    labelStyle: TextStyle(
        color: selected ? AppColors.cyan : AppColors.text,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
  );
}

/// Small centred grey hint text.
class HintText extends StatelessWidget {
  const HintText(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.mutedText, fontSize: 13)),
    );
  }
}
