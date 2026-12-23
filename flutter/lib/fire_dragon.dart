// Fire Dragon: a ring of fire on the dragon staff whose colour follows the
// spin speed. Dragon ('d') only. The colour and spin settings need prop
// firmware 2.7.027 or later; older firmware (2.7.024+) plays it in plain fire
// colours.
//
// The animations are in assets/images (firering, firetorch, firewhirl, fireblaze .bmp). // 2.7 firedragon and fireswirl are no longer used
// They are dragon animation files in which each pixel's colour number is its
// heat (0 black - 255 hottest) and bytes 50-53 hold "FIRE", so the prop can
// recolour them by changing only the colour table.
//
// Commands (app -> prop, plain text on the normal command characteristic):
//   *fd ?              the prop replies with every value, then "fd end"
//   *fd n=1..4         how many colours are used
//   *fd spin=0|1       1: the fire turns with the spokes
//   *fd cN=H,S,F       colour N: hue 0-359, strength 0-100, start speed in
//                      tenths of a turn a second (colour 1 is always 0)
//   *fd rate=25..300   animation speed in %, 100 = as made. Only on firmware that
//                      sends "fd rate=" in its reply to "*fd ?"
//   *fd save           keep the values for the next start-up
// Each is echoed back ("fd n=3"); "fd saved"; "fd err"; "fd dragon only".

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/ui_kit.dart';
import 'package:PixelProps/constants.dart' as Constants;

/// Name on the prop (and of the asset file) -> name on screen.
const Map<String, String> fireAnimations = {
  'firering': 'Ring', // 2.7
  'firetorch': 'Torch', // 2.7
  'firewhirl': 'Whirl', // 2.7
  'fireblaze': 'Blaze',
  // 2.7 were: 'firedragon': 'Flicker' and 'fireswirl': 'Swirl'
};

/// Speeds a colour can start at: 0.5 to 4 turns a second in halves (in tenths).
const List<int> _startSpeeds = [5, 10, 15, 20, 25, 30, 35, 40];

/// Room one animation takes on the prop (123,766 bytes in 4 KB blocks).
const int _fireFileRoom = 126976;

bool fireDragonPropType() =>
    Constants.prop_type.replaceAll('\u0000', '').trim() == 'd';

// ------------------------------------------------------------- the Custom card

class FireDragonCard extends StatelessWidget {
  const FireDragonCard({
    super.key,
    required this.bleCharacteristic,
    required this.isConnected,
    required this.onProp,
    required this.changed, // 2.7
    required this.upload,
    required this.play,
    required this.addToSequence, // 2.7
    required this.startWith, // 2.7
  });

  final BluetoothCharacteristic? bleCharacteristic;
  final bool Function() isConnected;

  /// Whether the prop has a pattern with this name.
  final bool Function(String name) onProp;

  /// 2.7 Whether the app's animation differs from the one last sent to the prop.
  final Future<bool> Function(String name) changed; // 2.7

  /// Sends one animation from the app's assets. True when it is on the prop.
  final Future<bool> Function(String name) upload;
  final void Function(String name) play;

  /// 2.7 Adds an animation to the end of the sequence on the Sequence page.
  final void Function(String name) addToSequence; // 2.7

  /// 2.7 Replaces the prop's sequence with this one animation, played for good.
  /// True when it was sent.
  final Future<bool> Function(String name) startWith; // 2.7

  @override
  Widget build(BuildContext context) {
    if (!fireDragonPropType()) return const SizedBox.shrink();
    return Card(
      child: ListTile(
        leading: const Icon(Icons.local_fire_department_rounded,
            color: AppColors.orange),
        title: const Text('Fire Dragon'),
        subtitle: const Text('Fire that changes colour as you spin faster'),
        trailing: const Icon(Icons.arrow_forward_ios),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => FireDragonPage(
                bleCharacteristic: bleCharacteristic,
                isConnected: isConnected,
                onProp: onProp,
                changed: changed, // 2.7
                upload: upload,
                play: play,
                addToSequence: addToSequence, // 2.7
                startWith: startWith))), // 2.7
      ),
    );
  }
}

// -------------------------------------------------------------------- the page

class _FireColour {
  _FireColour(this.hue, this.sat, this.from);
  int hue; // 0-359
  int sat; // 0-100
  int from; // start speed, tenths of a turn a second
}

class FireDragonPage extends StatefulWidget {
  const FireDragonPage({
    super.key,
    required this.bleCharacteristic,
    required this.isConnected,
    required this.onProp,
    required this.changed, // 2.7
    required this.upload,
    required this.play,
    required this.addToSequence, // 2.7
    required this.startWith, // 2.7
  });

  final BluetoothCharacteristic? bleCharacteristic;
  final bool Function() isConnected;
  final bool Function(String name) onProp;
  final Future<bool> Function(String name) changed; // 2.7
  final Future<bool> Function(String name) upload;
  final void Function(String name) play;

  /// 2.7 Adds an animation to the end of the sequence on the Sequence page.
  final void Function(String name) addToSequence; // 2.7

  /// 2.7 Replaces the prop's sequence with this one animation, played for good.
  /// True when it was sent.
  final Future<bool> Function(String name) startWith; // 2.7

  @override
  State<FireDragonPage> createState() => _FireDragonPageState();
}

class _FireDragonPageState extends State<FireDragonPage> {
  // The firmware's defaults, shown until the prop's own values arrive
  List<_FireColour> _rows = [
    _FireColour(20, 100, 0),
    _FireColour(120, 100, 10),
    _FireColour(215, 100, 20),
    _FireColour(290, 100, 30),
  ];
  late _FireColour _picked = _rows.first;
  bool _spin = false;
  int _rate = 100; // animation speed, %
  bool _hasRate = false; // this prop's firmware can change it
  String _anim = fireAnimations.keys.first;

  StreamSubscription<String>? _sub;
  Timer? _replyTimer;
  bool _loaded = false; // the prop's values have arrived: the settings work
  bool _noReply = false; // connected, but no answer: older firmware
  final Map<String, String> _got = {}; // values in the reply being received
  int _asks = 0;

  // What the prop has now, by setting ("c1", "n", "spin"). Only differences are
  // sent, one message at a time, so dragging a slider can't flood the prop.
  final Map<String, String> _sent = {};
  bool _sending = false;
  bool _unsaved = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _sub = Constants.propMessages.stream.listen(_onMessage);
    if (widget.isConnected()) {
      _ask();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _offerUpload();
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _replyTimer?.cancel();
    super.dispose();
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  // ------------------------------------------------------ talking to the prop

  Future<bool> _write(String text) async {
    final ble = widget.bleCharacteristic;
    if (ble == null) return false;
    try {
      await ble.write(text.codeUnits);
      return true;
    } catch (e) {
      print('Fire Dragon: could not send "$text": $e');
      return false;
    }
  }

  void _ask() {
    _asks++;
    _got.clear();
    _replyTimer?.cancel();
    _replyTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && !_loaded) setState(() => _noReply = true);
    });
    _write('*fd ?');
  }

  void _onMessage(String raw) {
    if (!mounted) return;
    final s = raw.replaceAll('\u0000', '').trim();
    if (!s.startsWith('fd ')) return;
    if (s == 'fd saved') {
      setState(() => _unsaved = false);
      _say('Saved on the prop.');
      return;
    }
    if (s == 'fd dragon only') {
      _replyTimer?.cancel();
      setState(() => _noReply = true);
      return;
    }
    if (_loaded) return; // echoes of what this page sent
    if (s == 'fd end') {
      _takeReply();
      return;
    }
    final m = RegExp(r'^fd (n|spin|rate|c[1-4])=([\d,]+)$').firstMatch(s);
    if (m != null) _got[m[1]!] = m[2]!;
  }

  /// Every value has arrived: show them. If one went missing, asks once more.
  void _takeReply() {
    final rows = <_FireColour>[];
    for (int i = 1; i <= 4; i++) {
      final v = (_got['c$i'] ?? '').split(',').map(int.tryParse).toList();
      if (v.length != 3 || v.contains(null)) break;
      rows.add(_FireColour(v[0]!, v[1]!, i == 1 ? 0 : v[2]!));
    }
    final int? n = int.tryParse(_got['n'] ?? '');
    if (rows.length != 4 || n == null || n < 1 || n > 4 || _got['spin'] == null) {
      if (_asks < 3) _ask();
      return;
    }
    _replyTimer?.cancel();
    setState(() {
      _sent
        ..clear()
        ..addAll(_got);
      _rows = rows.sublist(0, n);
      _picked = _rows.first;
      _spin = _got['spin'] == '1';
      final int? rate = int.tryParse(_got['rate'] ?? '');
      _hasRate = rate != null;
      _rate = (rate ?? 100).clamp(25, 300).toInt();
      _loaded = true;
      _noReply = false;
    });
  }

  /// What the prop should have, colours first so a new one is right when shown.
  Map<String, String> get _wanted => {
        for (int i = 0; i < _rows.length; i++)
          'c${i + 1}': '${_rows[i].hue},${_rows[i].sat},${_rows[i].from}',
        'n': '${_rows.length}',
        'spin': _spin ? '1' : '0',
        if (_hasRate) 'rate': '$_rate',
      };

  /// Sends whatever differs from what the prop has. True when all of it went.
  Future<bool> _sync() async {
    if (!_loaded) return false;
    while (_sending) {
      await Future.delayed(const Duration(milliseconds: 50));
      if (!mounted) return false;
    }
    _sending = true;
    try {
      while (mounted) {
        final todo =
            _wanted.entries.where((e) => _sent[e.key] != e.value).toList();
        if (todo.isEmpty) return true;
        final e = todo.first;
        if (!await _write('*fd ${e.key}=${e.value}')) {
          _say("Could not send to the prop. Check it's still connected.");
          return false;
        }
        _sent[e.key] = e.value;
        await Future.delayed(const Duration(milliseconds: 80));
      }
      return false;
    } finally {
      _sending = false;
    }
  }

  void _change(VoidCallback change) {
    setState(() {
      change();
      _unsaved = true;
    });
    if (!_sending) _sync(); // a send in progress picks up the new values itself
  }

  Future<void> _save() async {
    if (await _sync() && !await _write('*fd save')) {
      _say("Could not send to the prop. Check it's still connected.");
    }
  }

  // ------------------------------------------------------- upload and playing

  /// Asks to upload the animations the prop hasn't got, and any that have
  /// changed in the app since they were sent. [only]: just that one.
  /// True if nothing is missing any more.
  Future<bool> _offerUpload({String? only}) async {
    final missing = [
      for (final n in fireAnimations.keys)
        if ((only == null || n == only) && !widget.onProp(n)) n
    ];
    final changed = <String>[]; // 2.7 on the prop, but not the app's version
    for (final n in fireAnimations.keys) { // 2.7
      if ((only == null || n == only) && // 2.7
          widget.onProp(n) && // 2.7
          await widget.changed(n)) changed.add(n); // 2.7
    } // 2.7
    if (!mounted) return false; // 2.7
    final todo = [...changed, ...missing]; // 2.7
    if (todo.isEmpty) return true; // 2.7 was: missing.isEmpty
    if (_uploading) return false;
    // Room: the prop's {-u number (free space less a margin), sent on connecting
    final int? free = Constants.propUploadLimit;
    // 2.7 A changed one replaces the old file, so it only needs room while it is sent
    final int room = math.max(1, missing.length) * _fireFileRoom; // 2.7
    final bool tight = free != null && free < room; // 2.7 was: missing.length * _fireFileRoom
    if (tight && (todo.length == 1 || missing.isEmpty)) { // 2.7 was: missing.length == 1
      _say('Not enough room on the prop for the fire animation (about 125 KB). Remove some patterns first.');
      return false;
    }
    final List<String> send = !tight // 2.7 was: tight ? [_anim] : missing
        ? todo // 2.7
        : [todo.contains(_anim) ? _anim : todo.first]; // 2.7
    final int newer = send.where(changed.contains).length; // 2.7
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(newer > 0 // 2.7
            ? 'Update the fire animations?' // 2.7
            : 'Upload the fire animations?'),
        content: Text(newer > 0 // 2.7
            ? 'The app has new versions for your dragon: ${send.map((n) => fireAnimations[n]).join(', ')}. About ${send.length * 125} KB to send.' // 2.7
            : send.length > 1
            ? 'Your dragon needs these first: ${send.length} animations, about ${send.length * 125} KB. You only need to do this once.'
            : 'Your dragon needs the ${fireAnimations[send.first]} animation first, about 125 KB.'
                '${tight ? ' There isn\'t room for them all.' : ''}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(c).pop(false),
              child: const Text('Not now')),
          FilledButton(
              onPressed: () => Navigator.of(c).pop(true),
              child: const Text('Upload')),
        ],
      ),
    );
    if (yes != true || !mounted) return false;
    setState(() => _uploading = true);
    bool ok = true;
    try {
      for (final n in send) {
        ok = widget.isConnected() && await widget.upload(n);
        if (!ok || !mounted) break;
      }
    } catch (e) {
      print('Fire Dragon: upload failed: $e');
      ok = false;
    }
    if (!mounted) return false;
    setState(() => _uploading = false);
    if (!ok) _say('The fire animation could not be sent to the prop.');
    return ok;
  }

  Future<void> _play() async {
    if (!widget.isConnected()) {
      Constants.pleaseconnect(context);
      return;
    }
    if (!widget.onProp(_anim) && !await _offerUpload(only: _anim)) return;
    if (!mounted) return;
    widget.play(_anim);
  }

  /// 2.7 The animation is on the dragon, and it will remember these colours
  /// when it is switched off. A sequence plays the fire in the saved colours.
  Future<bool> _readyForSequence() async { // 2.7
    if (!widget.isConnected()) { // 2.7
      Constants.pleaseconnect(context); // 2.7
      return false; // 2.7
    } // 2.7
    if (!widget.onProp(_anim) && !await _offerUpload(only: _anim)) return false; // 2.7
    if (!mounted) return false; // 2.7
    if (_loaded && _unsaved) await _save(); // 2.7
    return mounted; // 2.7
  } // 2.7

  Future<void> _addToSequence() async { // 2.7
    final String name = _anim; // 2.7
    if (!await _readyForSequence()) return; // 2.7
    widget.addToSequence(name); // 2.7
    _say('Added ${fireAnimations[name]} to the end of the sequence. Set its time on the Sequence page, then press Run on prop.'); // 2.7
  } // 2.7

  Future<void> _startWith() async { // 2.7
    final String name = _anim; // 2.7
    if (!widget.isConnected()) { // 2.7
      Constants.pleaseconnect(context); // 2.7
      return; // 2.7
    } // 2.7
    final yes = await showDialog<bool>( // 2.7
      context: context, // 2.7
      builder: (c) => AlertDialog( // 2.7
        title: Text('Run Fire Dragon at start-up?'), // 2.7
        content: Text( // 2.7
            'This replaces the sequence on the dragon with just ${fireAnimations[name]}, which plays until you choose something else.\n\n' // 2.7
            'Sequences saved on this phone are not changed. If the one on the dragon isn\'t saved on a phone, it will be lost.'), // 2.7
        actions: [ // 2.7
          TextButton( // 2.7
              onPressed: () => Navigator.of(c).pop(false), // 2.7
              child: const Text('Cancel')), // 2.7
          FilledButton( // 2.7
              onPressed: () => Navigator.of(c).pop(true), // 2.7
              child: const Text('Replace')), // 2.7
        ], // 2.7
      ), // 2.7
    ); // 2.7
    if (yes != true || !mounted || !await _readyForSequence()) return; // 2.7
    setState(() => _uploading = true); // 2.7
    bool ok = false; // 2.7
    try { // 2.7
      ok = await widget.startWith(name); // 2.7
    } catch (e) { // 2.7
      print('Fire Dragon: could not send the sequence: $e'); // 2.7
    } // 2.7
    if (!mounted) return; // 2.7
    setState(() => _uploading = false); // 2.7
    _say(ok // 2.7
        ? 'Sent. Fire Dragon (${fireAnimations[name]}) will run at start-up.' // 2.7
        : 'The sequence was not sent to the dragon.'); // 2.7
  } // 2.7

  // ------------------------------------------------------------------ colours

  List<int> get _freeSpeeds => [
        for (final s in _startSpeeds)
          if (!_rows.any((r) => r.from == s)) s
      ];

  void _sortRows() => _rows.sort((a, b) => a.from.compareTo(b.from));

  void _addColour() {
    final free = _freeSpeeds;
    if (_rows.length >= 4 || free.isEmpty) return;
    final int last = _rows.last.from;
    // A whole turn a second above the last one, or the nearest free speed
    final int from = free.contains(last + 10)
        ? last + 10
        : free.firstWhere((s) => s > last, orElse: () => free.first);
    _change(() {
      _picked = _FireColour((_rows.last.hue + 90) % 360, 100, from);
      _rows.add(_picked);
      _sortRows();
    });
  }

  String _num(int tenths) =>
      tenths % 10 == 0 ? '${tenths ~/ 10}' : '${tenths / 10}';

  String _speedText(int tenths) => tenths == 0
      ? 'From a standstill'
      : 'From ${_num(tenths)} ${tenths == 10 ? 'turn' : 'turns'} a second';

  // ----------------------------------------------------------------------- UI

  Widget _swatch(_FireColour c, {double size = 34}) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color:
              HSVColor.fromAHSV(1, c.hue.toDouble(), c.sat / 100, 1).toColor(),
          border: Border.all(
              color: identical(c, _picked) ? AppColors.text : AppColors.border,
              width: 2),
        ),
      );

  Widget _colourRow(_FireColour c) {
    final bool first = identical(c, _rows.first);
    final bool open = identical(c, _picked);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: _swatch(c),
        title: Text(_speedText(c.from)),
        trailing: first
            ? null
            : IconButton(
                tooltip: 'Remove this colour',
                icon: const Icon(Icons.close_rounded, color: AppColors.mutedText),
                onPressed: _loaded
                    ? () => _change(() {
                          _rows.remove(c);
                          if (open) _picked = _rows.first;
                        })
                    : null),
        onTap: () => setState(() => _picked = c),
      ),
      if (open) ...[
        const FieldLabel('Colour'),
        Stack(alignment: Alignment.center, children: [
          Container(
            height: 10,
            margin: const EdgeInsets.symmetric(horizontal: 22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              gradient: LinearGradient(colors: [
                for (int h = 0; h <= 360; h += 60)
                  HSVColor.fromAHSV(1, (h % 360).toDouble(), 1, 1).toColor()
              ]),
            ),
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: Colors.transparent,
              inactiveTrackColor: Colors.transparent,
              disabledActiveTrackColor: Colors.transparent,
              disabledInactiveTrackColor: Colors.transparent,
            ),
            child: Slider(
              min: 0,
              max: 359,
              value: c.hue.toDouble(),
              onChanged:
                  _loaded ? (v) => _change(() => c.hue = v.round()) : null,
            ),
          ),
        ]),
        FieldLabel('Strength (${c.sat}%)'),
        Slider(
          min: 0,
          max: 100,
          value: c.sat.toDouble(),
          onChanged: _loaded ? (v) => _change(() => c.sat = v.round()) : null,
        ),
        if (!first) ...[
          const FieldLabel('Starts at (turns a second)'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in _startSpeeds)
              choiceChip(
                label: _num(s),
                selected: c.from == s,
                onTap: () {
                  if (!_loaded || c.from == s) return;
                  _change(() {
                    // Taken by another colour: the two swap speeds
                    for (final o in _rows) {
                      if (!identical(o, c) && o.from == s) o.from = c.from;
                    }
                    c.from = s;
                    _sortRows();
                  });
                },
              ),
          ]),
        ],
        const SizedBox(height: 10),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: 'Fire Dragon',
      appBar: PagesAppBar(doleading: true, ptitle: 'Fire Dragon'),
      children: [
        SectionCard(
          children: [
            Center(
                child: FirePreview(
                    name: _anim,
                    hue: _picked.hue,
                    strength: _picked.sat,
                    rate: _rate)),
            const SizedBox(height: 12),
            Center(
              child: Wrap(spacing: 8, children: [
                for (final e in fireAnimations.entries)
                  choiceChip(
                      label: e.value,
                      selected: _anim == e.key,
                      onTap: () => setState(() => _anim = e.key)),
              ]),
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: _uploading ? 'Uploading…' : 'Play on the dragon',
              icon: Icons.play_arrow_rounded,
              onPressed: _uploading ? null : _play,
            ),
            const SizedBox(height: 8), // 2.7
            SecondaryButton( // 2.7
              label: 'Add to sequence', // 2.7
              icon: Icons.playlist_add_rounded, // 2.7
              onPressed: _uploading ? null : _addToSequence, // 2.7
            ), // 2.7
            const SizedBox(height: 8), // 2.7
            SecondaryButton( // 2.7
              label: 'Run Fire Dragon at start-up', // 2.7
              icon: Icons.all_inclusive_rounded, // 2.7
              onPressed: _uploading ? null : _startWith, // 2.7
            ), // 2.7
          ],
        ),
        if (!widget.isConnected())
          const NoteBox('Connect to your dragon to play the fire and change its settings.')
        else if (_noReply)
          const NoteBox(
              'The colour and spin settings need newer prop software (2.7.027 or later). You can still play the fire in its normal colours.'),
        SectionCard(
          title: 'Colours by speed',
          icon: Icons.speed_rounded,
          subtitle:
              'The fire glides to the next colour as you spin faster. Tap a colour to see it or change it.',
          children: [
            for (final c in List.of(_rows)) _colourRow(c),
            if (_rows.length < 4 && _freeSpeeds.isNotEmpty)
              SecondaryButton(
                  label: 'Add a colour',
                  icon: Icons.add_rounded,
                  onPressed: _loaded ? _addColour : null),
          ],
        ),
        SectionCard(
          title: 'Movement',
          icon: Icons.rotate_right_rounded,
          children: [
            FieldLabel('Animation speed ($_rate%)'),
            Slider(
              min: 25,
              max: 300,
              divisions: 55, // steps of 5%
              value: _rate.toDouble(),
              onChanged: _loaded && _hasRate
                  ? (v) => _change(() => _rate = v.round())
                  : null,
            ),
            if (_loaded && !_hasRate)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('Animation speed needs newer prop software.',
                    style:
                        TextStyle(color: AppColors.mutedText, fontSize: 12.5)),
              ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Spin with the staff'),
              subtitle: const Text(
                  'On: the fire turns with the spokes, at the speed you are spinning. Off: it stays still in the air and flickers.'),
              value: _spin,
              onChanged:
                  _loaded ? (v) => _change(() => _spin = v ?? false) : null,
            ),
          ],
        ),
        PrimaryButton(
          label: 'Save on the dragon',
          icon: Icons.save_rounded,
          onPressed: _loaded && _unsaved ? _save : null,
        ),
        const HintText(
            'Changes show straight away. Save keeps them for the next time the dragon is switched on.'),
      ],
    );
  }
}

// ----------------------------------------------------------------- the preview

/// The colour table for one colour, the same sums as fire_palette() in the
/// firmware (Bitmap.cpp): entry 0 black, 255 hottest, as R, G, B, A bytes.
Uint8List firePalette(double hue, double strength) {
  const at = [0.0, 0.10, 0.30, 0.52, 0.74, 0.92, 1.0];
  const off = [-23.0, -23.0, -18.0, 0.0, 16.0, 29.0, 32.0];
  const st = [1.0, 1.0, 1.0, 1.0, 1.0, 0.85, 0.42];
  const val = [0.0, 0.35, 0.84, 1.0, 1.0, 1.0, 1.0];
  final double lean = math.sin(hue * 3 * math.pi / 180);
  final out = Uint8List(256 * 4);
  int k = 0;
  for (int i = 0; i < 256; i++) {
    final double p = i / 255;
    while (k < 5 && p > at[k + 1]) {
      k++;
    }
    final double t = (p - at[k]) / (at[k + 1] - at[k]);
    double mix(List<double> a) => a[k] + (a[k + 1] - a[k]) * t;
    final double h = (hue + lean * mix(off)) % 360; // never negative in Dart
    final double v = mix(val), c = v * mix(st) * strength / 100;
    final double x = c * (1 - ((h / 60) % 2 - 1).abs()), m = v - c;
    final (double r, double g, double b) = switch (h ~/ 60) {
      0 => (c, x, 0.0),
      1 => (x, c, 0.0),
      2 => (0.0, c, x),
      3 => (0.0, x, c),
      4 => (x, 0.0, c),
      _ => (c, 0.0, x),
    };
    out[i * 4] = ((r + m) * 255).round().clamp(0, 255);
    out[i * 4 + 1] = ((g + m) * 255).round().clamp(0, 255);
    out[i * 4 + 2] = ((b + m) * 255).round().clamp(0, 255);
    out[i * 4 + 3] = 255;
  }
  return out;
}

/// Plays one of the fire animations in a chosen colour, gliding to a new one
/// the short way round the colours, as the prop does.
class FirePreview extends StatefulWidget {
  const FirePreview(
      {super.key,
      required this.name,
      required this.hue,
      required this.strength,
      this.rate = 100});
  final String name;
  final int hue, strength;
  final int rate; // animation speed, %

  @override
  State<FirePreview> createState() => _FirePreviewState();
}

class _FirePreviewState extends State<FirePreview> {
  Uint8List? _file;
  String _fileName = '';
  int _w = 0, _frames = 0, _start = 0;
  double _at = 0; // frame being shown; moves on by the speed
  late double _hue = widget.hue.toDouble();
  late double _strength = widget.strength.toDouble();
  ui.Image? _image;
  bool _busy = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(milliseconds: 60), (_) => _next());
  }

  @override
  void didUpdateWidget(FirePreview old) {
    super.didUpdateWidget(old);
    if (old.name != widget.name) _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _image?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final String name = widget.name;
    try {
      final d = await rootBundle.load('assets/images/$name.bmp');
      if (!mounted || name != widget.name) return;
      final b = ByteData.sublistView(d);
      _start = b.getUint32(10, Endian.little);
      _w = b.getInt32(18, Endian.little);
      _frames = b.getInt32(22, Endian.little) ~/ _w;
      _file = Uint8List.sublistView(d);
      _fileName = name;
      _at = 0;
    } catch (e) {
      print('Fire Dragon: could not read $name: $e');
    }
  }

  void _next() {
    final file = _file;
    if (file == null || _busy || !mounted || _fileName != widget.name) return;
    final double d = (widget.hue - _hue + 540) % 360 - 180;
    _hue = (_hue + d * 0.22) % 360;
    _strength += (widget.strength - _strength) * 0.22;
    final pal = Uint32List.sublistView(firePalette(_hue, _strength));
    final int w = _w, row = (w + 3) & ~3;
    final px = Uint32List(w * w);
    for (int y = 0; y < w; y++) {
      final int from = _start + (_at.floor() * w + (w - 1 - y)) * row; // stored bottom row first
      for (int x = 0; x < w; x++) {
        px[y * w + x] = pal[file[from + x]];
      }
    }
    _at = (_at + widget.rate / 100) % _frames;
    _busy = true;
    ui.decodeImageFromPixels(
        Uint8List.sublistView(px), w, w, ui.PixelFormat.rgba8888, (img) {
      _busy = false;
      if (!mounted) {
        img.dispose();
        return;
      }
      final old = _image;
      setState(() => _image = img);
      old?.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      height: 240,
      decoration:
          const BoxDecoration(shape: BoxShape.circle, color: Colors.black),
      child: _image == null
          ? null
          : RawImage(
              image: _image,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.none),
    );
  }
}
