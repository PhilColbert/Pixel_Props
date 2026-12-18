// Image Lab: fine-tune how images look on the prop, live while it spins.
// Needs prop firmware 2.7.004 or later. Not for fans ('f').
// 2.7 Dragon ('d'): needs firmware 2.7.028 or later, which sends only the keys the
// 2.7 dragon has in reply to "*ft ?"; the page shows only those. Older dragon
// 2.7 firmware replies "ft err type".
//
// Commands (app -> prop, plain text on the normal command characteristic):
//   *ft ?            the prop replies with every value
//   *ft KEY=VALUE    set one value; shows at once; NOT saved
//   *ft save         save the current values on this prop (used at start-up)
//   *ft undo         back to this prop's saved values
//   *ft reset        back to the firmware defaults for this prop type (not saved)
// Replies (one line each, 20 characters or less, all start "ft "):
//   after *ft ?:     ft col=0 ... ft fit=0, then ft src=saved|type, then ft end
//   after KEY=VALUE: the same line echoed back, e.g. "ft col=700"
//   ft saved / ft undone / ft reset
//   ft err <text>    bad key or value (value not changed)
//   ft err type      prop is dragon/fans (followed by ft end)
// Firmware 2.7.006 adds pwr (power limit, 0 = off or 300-8000 mA): "*ft ?" sends
// "ft pwr=N" after ft fit. After a picture has played once the prop also sends
// "pwr 5504mA->25%" or "pwr 900mA ok" (not an "ft " line), shown under the slider.
// Each prop keeps its own values; this page always shows the connected prop's.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/ui_kit.dart';
import 'package:PixelProps/constants.dart' as Constants;

/// Image Lab isn't offered on these prop types.
bool imageLabWrongType() => Constants.prop_type == 'f'; // 2.7 the dragon is let in (firmware 2.7.028+)

/// 2.7 The dragon shows only the settings its firmware reports.
bool _isDragon() => Constants.prop_type == 'd'; // 2.7

/// Firmware defaults (used until the prop's own values arrive).
const Map<String, int> _defaults = {
  'col': 0, 'on': 100, 'gam': 0, 'r': 255, 'g': 255, 'b': 255,
  'sat': 100, 'blk': 0, 'dbl': 0, 'b5': 0, 'dith': 1, 'eo': 0,
  'flip': 0, 'fit': 0,
  'pwr': 0, // 2.7.006 power limit in mA, 0 = off
};

// ---------------------------------------------------------------- Settings card

/// The Image Lab card on the Settings page. Once per connection it sends
/// "*ft ?" to see whether the prop's firmware has Image Lab; with no "ft "
/// reply within 2 s the card is greyed out. Greyed out too on dragon/fans.
class ImageLabCard extends StatefulWidget {
  const ImageLabCard(this.bleCharacteristic, this.connect, {super.key});
  final BluetoothCharacteristic? bleCharacteristic;
  final bool connect;

  @override
  State<ImageLabCard> createState() => _ImageLabCardState();
}

class _ImageLabCardState extends State<ImageLabCard> {
  static bool _probing = false;
  StreamSubscription<String>? _sub;
  Timer? _timeout;

  @override
  void initState() {
    super.initState();
    _probeIfNeeded();
  }

  void _probeIfNeeded() {
    if (!widget.connect || imageLabWrongType()) return;
    if (Constants.imageLabSupported != null || _probing) return;
    _probing = true;
    _sub = Constants.propMessages.stream.listen((raw) {
      final s = raw.replaceAll('\u0000', '').trim();
      if (!s.startsWith('ft ')) return;
      _finish(s != 'ft err type'); // any other "ft " line: it has Image Lab
    });
    _timeout = Timer(const Duration(seconds: 2), () => _finish(false));
    widget.bleCharacteristic?.write('*ft ?'.codeUnits).catchError((e) {
      print("Image Lab: could not ask the prop: $e");
    });
  }

  void _finish(bool supported) {
    if (!_probing) return;
    _probing = false;
    _timeout?.cancel();
    _sub?.cancel();
    _sub = null;
    Constants.imageLabSupported = supported;
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(ImageLabCard old) {
    super.didUpdateWidget(old);
    _probeIfNeeded(); // e.g. the prop has just connected
  }

  @override
  void dispose() {
    // Stop a check that is still running; it runs again next time
    if (_probing && _sub != null) {
      _timeout?.cancel();
      _sub?.cancel();
      _probing = false;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wrongType = widget.connect && imageLabWrongType();
    final oldFirmware =
        widget.connect && !wrongType && Constants.imageLabSupported == false;
    final enabled = !wrongType && !oldFirmware;
    final subtitle = wrongType
        ? 'Not available on fans' // 2.7
        : oldFirmware
            ? (_isDragon()
                ? 'Needs newer prop software' // 2.7 dragon firmware before 2.7.028
                : 'Needs firmware 2.7.004 or later')
            : 'Fine tune your image';
    return Card(
        child: ListTile(
      enabled: enabled,
      leading: Icon(Icons.science_rounded,
          color: enabled ? AppColors.orange : AppColors.mutedText),
      title: const Text('Image Lab'),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.arrow_forward_ios),
      onTap: () {
        if (!widget.connect) {
          Constants.pleaseconnect(context);
          return;
        }
        Navigator.push(
          context,
          MaterialPageRoute(
              builder: (context) => ImageLabPage(widget.bleCharacteristic)),
        );
      },
    ));
  }
}

// ---------------------------------------------------------------- the page

class ImageLabPage extends StatefulWidget {
  const ImageLabPage(this.bleCharacteristic, {super.key});
  final BluetoothCharacteristic? bleCharacteristic;

  @override
  State<ImageLabPage> createState() => _ImageLabPageState();
}

class _ImageLabPageState extends State<ImageLabPage> {
  final Map<String, int> _v = Map.of(_defaults);
  StreamSubscription<String>? _sub;
  bool _loaded = false; // "ft end" arrived
  bool _noReply = false; // nothing within 3 s of asking
  bool _wrongType = false; // "ft err type"
  String? _src; // "saved" or "type"
  bool _unsaved = false;
  Timer? _replyTimer;

  // Column time used when Auto is turned off
  int _colManual = 700;

  // Power limit (firmware 2.7.006+)
  bool _hasPwr = false; // the prop sent "ft pwr=": it has the power limit
  final Set<String> _got = {}; // 2.7 keys the prop sent: on the dragon only these are shown
  int _pwrManual = 2000; // used when the limit is turned on
  String? _pwrInfo; // from "pwr 5504mA->25%": what the last picture drew

  // Slider sending: at most one message per key every 200 ms while moving,
  // and always the final value when the finger lifts.
  static const Duration _gap = Duration(milliseconds: 200);
  final Map<String, DateTime> _lastSent = {};
  final Map<String, Timer> _pending = {};
  String? _dragging; // the slider being moved: ignore its echoes meanwhile

  @override
  void initState() {
    super.initState();
    _sub = Constants.propMessages.stream.listen(_onMessage);
    _askAll();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _replyTimer?.cancel();
    for (final t in _pending.values) {
      t.cancel();
    }
    super.dispose();
  }

  Future<void> _write(String text) async {
    try {
      await widget.bleCharacteristic?.write(text.codeUnits);
    } catch (e) {
      print('Image Lab: could not send "$text": $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not send to the prop: $e')));
      }
    }
  }

  void _askAll() {
    setState(() {
      _loaded = false;
      _noReply = false;
    });
    _replyTimer?.cancel();
    _replyTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && !_loaded) setState(() => _noReply = true);
    });
    _write('*ft ?');
  }

  void _onMessage(String raw) {
    if (!mounted) return;
    final s = raw.replaceAll('\u0000', '').trim();
    final pw = RegExp(r'^pwr\s+(\d+)\s*mA\s*(?:->\s*(\d+)\s*%|ok)',
            caseSensitive: false)
        .firstMatch(s); // e.g. "pwr 5504mA->25%" or "pwr 900mA ok"
    if (pw != null) {
      final ma = int.parse(pw[1]!);
      final amps = ma >= 1000
          ? 'about ${(ma / 1000).toStringAsFixed(1)} A'
          : 'about $ma mA';
      setState(() => _pwrInfo = pw[2] == null
          ? 'This picture: $amps, shown at full brightness'
          : 'This picture: $amps, shown at ${pw[2]}%');
      return;
    }
    if (!s.startsWith('ft ')) return;
    final body = s.substring(3).trim();
    if (body == 'end') {
      _replyTimer?.cancel();
      setState(() {
        _loaded = true;
        _noReply = false;
      });
      return;
    }
    if (body == 'err type') {
      setState(() => _wrongType = true);
      return;
    }
    if (body.startsWith('err')) {
      // Value not changed on the prop: show its message, then re-read
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Prop: ${body.substring(3).trim()}')));
      _askAll();
      return;
    }
    if (body == 'saved') {
      setState(() {
        _unsaved = false;
        _src = 'saved';
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Saved. This prop will start with these settings.')));
      return;
    }
    if (body == 'undone' || body == 'reset') return; // followed by our *ft ?
    final eq = body.indexOf('=');
    if (eq <= 0) return;
    final key = body.substring(0, eq);
    final value = body.substring(eq + 1);
    if (key == 'src') {
      setState(() => _src = value);
      return;
    }
    final n = int.tryParse(value);
    if (n == null || !_defaults.containsKey(key)) return;
    if (key == 'pwr') _hasPwr = true;
    _got.add(key); // 2.7
    if (key == _dragging) return; // the finger is still on that slider
    setState(() {
      _v[key] = n;
      if (key == 'col' && n > 0) _colManual = n;
      if (key == 'pwr' && n > 0) _pwrManual = n;
    });
  }

  /// Sends one value at once (switches, chips, final slider values).
  void _set(String key, int value) {
    _pending.remove(key)?.cancel();
    _lastSent[key] = DateTime.now();
    setState(() {
      _v[key] = value;
      _unsaved = true;
    });
    _write('*ft $key=$value');
  }

  /// While a slider moves: shows the value, sends at most every 200 ms.
  void _slide(String key, int value) {
    _dragging = key;
    setState(() {
      _v[key] = value;
      _unsaved = true;
    });
    final last = _lastSent[key];
    final now = DateTime.now();
    if (last == null || now.difference(last) >= _gap) {
      _pending.remove(key)?.cancel();
      _lastSent[key] = now;
      _write('*ft $key=$value');
    } else {
      _pending[key]?.cancel();
      _pending[key] = Timer(_gap - now.difference(last), () {
        _pending.remove(key);
        _lastSent[key] = DateTime.now();
        _write('*ft $key=${_v[key]}');
      });
    }
  }

  void _slideEnd(String key, int value) {
    _dragging = null;
    _set(key, value);
  }

  // ------------------------------------------------------------ widgets

  /// 2.7 Poi and other one-strip props: every setting, as before.
  /// Dragon: only the settings whose key arrived in the "*ft ?" reply.
  bool _has(String key) => !_isDragon() || _got.contains(key); // 2.7

  Widget _slider(String key, String label, String help,
      {required int min,
      required int max,
      String Function(int)? show,
      int? step}) { // step: snap to this (power limit); null = any value, as before
    int snap(double d) =>
        step == null ? d.round() : min + ((d - min) / step).round() * step;
    final v = (_v[key] ?? min).clamp(min, max);
    final text = show != null ? show(v) : '$v';
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 14.5, fontWeight: FontWeight.w600))),
          Text(text,
              style: const TextStyle(color: AppColors.cyan, fontSize: 14)),
        ]),
        if (help.isNotEmpty)
          Text(help,
              style:
                  const TextStyle(color: AppColors.mutedText, fontSize: 12.5)),
        Slider(
          value: v.toDouble(),
          min: min.toDouble(),
          max: max.toDouble(),
          divisions: step == null ? null : (max - min) ~/ step,
          onChanged: _loaded ? (d) => _slide(key, snap(d)) : null,
          onChangeEnd: _loaded ? (d) => _slideEnd(key, snap(d)) : null,
        ),
      ]),
    );
  }

  Widget _switch(String key, String label, String help) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: const TextStyle(fontSize: 14.5)),
      subtitle: help.isEmpty
          ? null
          : Text(help,
              style:
                  const TextStyle(color: AppColors.mutedText, fontSize: 12.5)),
      value: (_v[key] ?? 0) != 0,
      onChanged: _loaded ? (on) => _set(key, on ? 1 : 0) : null,
    );
  }

  Widget _columnTime() {
    final auto = (_v['col'] ?? 0) == 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Column time: Auto', style: TextStyle(fontSize: 14.5)),
        subtitle: const Text('Use the speed slider. Turn off to set it here.',
            style: TextStyle(color: AppColors.mutedText, fontSize: 12.5)),
        value: auto,
        onChanged: _loaded
            ? (on) => _set('col', on ? 0 : _colManual.clamp(300, 2000))
            : null,
      ),
      if (!auto)
        _slider('col', 'Column time', 'How long each image column is shown.',
            min: 300, max: 2000, show: (v) => '$v µs'),
    ]);
  }

  // Power limit (firmware 2.7.006+): a switch (off = 0) plus 300-8000 mA
  Widget _powerLimit() {
    if (!_hasPwr) {
      return const Text('Needs firmware 2.7.006 or later.',
          style: TextStyle(color: AppColors.mutedText, fontSize: 12.5));
    }
    final on = (_v['pwr'] ?? 0) != 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Power limit', style: TextStyle(fontSize: 14.5)),
        subtitle: Text( // 2.7 dragon wording
            _isDragon()
                ? 'Dims bright pictures evenly so all three spokes together stay under this. Lower it if full-colour images look muddy or flicker; 0 = off.'
                : "Dims bright pictures evenly so the strip's heaviest column stays under this. Lower it if full-colour images look muddy or flicker; 0 = off.",
            style: const TextStyle(color: AppColors.mutedText, fontSize: 12.5)),
        value: on,
        onChanged: _loaded
            ? (v) => _set('pwr', v ? _pwrManual.clamp(300, 8000) : 0)
            : null,
      ),
      if (on)
        _slider('pwr', 'Limit', '',
            min: 300, max: 8000, step: 100, show: (v) => '$v mA'),
      if (_pwrInfo != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(_pwrInfo!,
              style: const TextStyle(color: AppColors.cyan, fontSize: 13)),
        ),
    ]);
  }

  Widget _gamma() {
    final v = _v['gam'] ?? 0;
    final steps = <int>[0, 18, 22, 26];
    if (!steps.contains(v)) steps.add(v); // a value set some other way
    String name(int g) => g == 0 ? 'Off' : (g / 10).toStringAsFixed(1);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Gamma',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
        const Text('Makes dark and mid colours look more natural on LEDs.',
            style: TextStyle(color: AppColors.mutedText, fontSize: 12.5)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final g in steps)
            choiceChip(
              label: name(g),
              selected: v == g,
              onTap: _loaded ? () => _set('gam', g) : () {},
            ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = _src == 'saved'
        ? "Using this prop's saved baseline"
        : _src == 'type'
            ? 'Using type defaults (not tuned yet)'
            : '';
    return SettingsPage(
      title: 'Image Lab',
      appBar: PagesAppBar(doleading: true, ptitle: 'Image Lab'),
      children: [
        if (status.isNotEmpty || _unsaved)
          Padding(
            padding: const EdgeInsets.only(bottom: 10, left: 4),
            child: Text(
              [if (status.isNotEmpty) status, if (_unsaved) 'unsaved changes']
                  .join(' · '),
              style: TextStyle(
                  color: _unsaved ? AppColors.orange : AppColors.subtitleText,
                  fontSize: 13.5),
            ),
          ),
        const NoteBox(
            'Play a pattern, then adjust while it spins. Changes show straight away, but are only kept after Save as baseline.',
            icon: Icons.play_circle_outline_rounded),
        if (_wrongType)
          NoteBox( // 2.7 older dragon firmware also replies "ft err type"
              _isDragon()
                  ? 'Image Lab on the dragon needs newer prop software.'
                  : 'Image Lab is not available on this prop type.',
              icon: Icons.block_rounded)
        else if (_noReply)
          NoteBox(
              'No reply from the prop. Image Lab needs firmware 2.7.004 or later.',
              icon: Icons.portable_wifi_off_rounded)
        else if (!_loaded)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (_loaded && !_wrongType) ...[
          if (_has('col') || _has('on') || _has('dbl') || _has('fit')) // 2.7 left out when empty (dragon)
          SectionCard(
            title: 'Sharpness',
            icon: Icons.blur_off_rounded,
            children: [
              if (_has('col')) _columnTime(), // 2.7
              if (_has('on')) // 2.7
              _slider('on', 'On-time', 'LEDs lit for this % of each column.',
                  min: 10, max: 100, show: (v) => '$v %'),
              if (_has('dbl')) // 2.7
              _switch('dbl', 'Columns doubled',
                  'Each image column is shown twice.'),
              if (_has('fit')) // 2.7
              _switch('fit', 'Stretch narrow images',
                  'Fill the strip instead of repeating the image.'),
            ],
          ),
          if (_has('gam') || _has('r') || _has('g') || _has('b') || _has('sat') || _has('blk')) // 2.7
          SectionCard(
            title: 'Colour',
            icon: Icons.palette_outlined,
            children: [
              if (_has('gam')) _gamma(), // 2.7
              if (_has('r')) // 2.7
              _slider('r', 'Red', 'Lower one colour to warm or cool the white.',
                  min: 0, max: 255),
              if (_has('g')) _slider('g', 'Green', '', min: 0, max: 255), // 2.7
              if (_has('b')) _slider('b', 'Blue', '', min: 0, max: 255), // 2.7
              if (_has('sat')) // 2.7
              _slider('sat', 'Saturation', '', min: 0, max: 200,
                  show: (v) => '$v %'),
              if (_has('blk')) // 2.7
              _slider('blk', 'Black level',
                  'Colours darker than this are turned off.',
                  min: 0, max: 64),
            ],
          ),
          if (_has('pwr')) // 2.7
          SectionCard(
            title: 'Power',
            icon: Icons.bolt_rounded,
            children: [_powerLimit()],
          ),
          if (_has('dith') || _has('eo') || _has('flip') || (Constants.prop_type == '1' && _has('b5'))) // 2.7
          SectionCard(
            title: 'LEDs',
            icon: Icons.light_mode_outlined,
            children: [
              if (Constants.prop_type == '1' && _has('b5')) // 2.7 _has: always true on poi
                _switch('b5', '5-bit brightness',
                    'Finer control of dim colours (fast driver).'),
              if (_has('dith')) // 2.7
              _switch('dith', 'Dithering', 'Smooths steps between dim colours.'),
              if (_has('eo')) // 2.7
              _switch('eo', _isDragon() ? 'Every other LED, on every spoke' : 'Every other LED', ''), // 2.7 dragon wording
              if (_has('flip')) // 2.7
              _switch('flip', _isDragon() ? 'Flip tip / hub' : 'Flip tip / handle', // 2.7 dragon wording
                  _isDragon() ? 'Turns the picture inside out.' : ''),
            ],
          ),
          PrimaryButton(
            label: 'Save as baseline',
            icon: Icons.save_rounded,
            onPressed: () => _write('*ft save'),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 6, 4, 14),
            child: Text('This prop will start with these settings.',
                style: TextStyle(color: AppColors.mutedText, fontSize: 12.5)),
          ),
          Row(children: [
            Expanded(
              child: SecondaryButton(
                label: 'Undo changes',
                icon: Icons.undo_rounded,
                onPressed: () async {
                  setState(() => _unsaved = false);
                  await _write('*ft undo');
                  if (mounted) _askAll();
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SecondaryButton(
                label: 'Type defaults',
                icon: Icons.restart_alt_rounded,
                onPressed: () async {
                  setState(() => _unsaved = true); // not saved until Save
                  await _write('*ft reset');
                  if (mounted) _askAll();
                },
              ),
            ),
          ]),
        ],
      ],
    );
  }
}
