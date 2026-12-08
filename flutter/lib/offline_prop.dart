// "Use without a prop": pick which prop to work on, so the image editor and
// pattern speeds match it. Nothing is sent to a prop. The choice is kept in
// its own settings (offline_prop_type, offline_number_leds), separate from
// the details a connected prop sends, and connecting to a prop replaces it.

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/ui_kit.dart';
import 'package:PixelProps/prop_finder.dart';
import 'package:PixelProps/constants.dart' as Constants;

const String _kType = 'offline_prop_type';
const String _kLeds = 'offline_number_leds';

/// LED counts the poi always have. Other props are set by the user.
const Map<String, int> _fixedLeds = {'3': 36, '7': 72, '1': 128};

/// Shows the "Which prop?" pop-up. Returns true when a prop was picked
/// (and sets it up for this session), false if the pop-up was closed.
Future<bool> chooseOfflineProp(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  final type = prefs.getString(_kType) ?? Constants.prop_type;
  final leds = prefs.getString(_kLeds) ??
      prefs.getString('number_leds') ??
      Constants.DEFAULT_NUMBER_LEDS;
  if (!context.mounted) return false;
  final picked = await showDialog<(String, int?)>(
    context: context,
    builder: (_) => _OfflinePropDialog(type: type, leds: leds),
  );
  if (picked == null) return false;

  final letter = picked.$1;
  Constants.prop_type = letter;
  Constants.offlineLeds = picked.$2;
  // Same default speeds as when a prop sends its type.
  if (letter == Constants.HOOPCHAR) Constants.defaultspeed = Constants.HOOP_SPEED;
  if (letter == Constants.POI36CHAR) Constants.defaultspeed = Constants.POI36_SPEED;
  if (letter == Constants.POI72CHAR) Constants.defaultspeed = Constants.POI72_SPEED;
  if (letter == Constants.POI128CHAR) Constants.defaultspeed = Constants.POI128_SPEED;
  if (letter == Constants.SWORDCHAR) Constants.defaultspeed = Constants.SWORD_SPEED;

  await prefs.setString(_kType, letter);
  if (picked.$2 != null) await prefs.setString(_kLeds, '${picked.$2}');
  return true;
}

class _OfflinePropDialog extends StatefulWidget {
  const _OfflinePropDialog({required this.type, required this.leds});
  final String type;
  final String leds;

  @override
  State<_OfflinePropDialog> createState() => _OfflinePropDialogState();
}

class _OfflinePropDialogState extends State<_OfflinePropDialog> {
  late String _type = PropKind.byLetter.containsKey(widget.type)
      ? widget.type
      : Constants.DEFAULT_PROP_TYPE;
  late final TextEditingController _leds = TextEditingController(
      text: _fixedLeds[_type]?.toString() ?? widget.leds);
  String? _error;

  bool get _isDragon => _type == 'd';

  @override
  void dispose() {
    _leds.dispose();
    super.dispose();
  }

  void _pick(String letter) {
    setState(() {
      _type = letter;
      final fixed = _fixedLeds[letter];
      if (fixed != null) _leds.text = '$fixed';
      _error = null;
    });
  }

  void _ok() {
    if (_isDragon) {
      Navigator.of(context).pop((_type, null));
      return;
    }
    final n = int.tryParse(_leds.text.trim());
    if (n == null || n < 10 || n > 600) {
      setState(() => _error = 'Enter a number between 10 and 600');
      return;
    }
    Navigator.of(context).pop((_type, n));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Which prop?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Pick the prop to make and edit patterns for.',
                style: TextStyle(color: AppColors.mutedText, fontSize: 13)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in PropKind.byLetter.values)
                  choiceChip(
                    label: k.label,
                    selected: _type == k.letter,
                    onTap: () => _pick(k.letter),
                  ),
              ],
            ),
            if (!_isDragon) ...[
              const SizedBox(height: 16),
              const FieldLabel('NUMBER OF LEDS'),
              TextField(
                controller: _leds,
                keyboardType: TextInputType.number,
                decoration: fieldDecoration(
                        hint: '10 to 600', icon: Icons.light_mode_outlined)
                    .copyWith(errorText: _error),
                onSubmitted: (_) => _ok(),
              ),
            ] else
              const HintText('Pixel Dragon images are a fixed square, so no LED count is needed.'),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel')),
        TextButton(onPressed: _ok, child: const Text('Open')),
      ],
    );
  }
}
