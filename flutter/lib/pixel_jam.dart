// 2.7 Pixel Jam (Custom tab): play the prop live, like a drum kit. Drums flash
// colours over the pattern that is playing, with effects, a beat, a loop, a
// pattern picker and faders.
//
// Patterns, Brightness and Blackout use commands every prop has. The drums,
// effects, White and Fade all need firmware that answers "*jam=1" with
// "jam on"; until then they only light the picture on this page.
//
//   *jam=1 / *jam=0      start / stop ("jam on" / "jam off")
//   *jhERRGGBBrrggbbTT   a hit. E: f flash, h held, s stays, w wipe,
//                        p sparkle, t strobe, r rainbow. Colours for even and
//                        odd LEDs. TT: the fade in tenths of a second, 01 to 30
//   *jrTT                let go of an h hit: it fades out
//   *jc                  clear the hit
//   *jlNNN               Fade all, 000 to 100
//   *jb1 / *jb0          Blackout / back again

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/constants.dart' as Constants;
import 'package:PixelProps/pattern_bmp.dart';
import 'package:PixelProps/preview_cache.dart';

/// A set of eight colours, one for each drum in [_drumNames] order.
class JamColours {
  const JamColours(this.name, this.colours);
  final String name;
  final List<int> colours; // RRGGBB
}

const List<JamColours> jamSets = [
  JamColours('Classic', [
    0xFF1E1E, 0xFF7800, 0xFFD700, 0x14DC46, 0x00D7FF, 0x2D50FF, 0xA53CFF,
    0xFFFFFF, //
  ]),
  JamColours('Fire', [
    0xFF1400, 0xFF4600, 0xFF8200, 0xFFBE00, 0xC8001E, 0xFF5F14, 0xFF2D3C,
    0xFFEBAA, //
  ]),
  JamColours('Ocean', [
    0x0032FF, 0x0082FF, 0x00D7FF, 0x00FFBE, 0x1E14C8, 0x5AAAFF, 0x00AAA0,
    0xD7F5FF, //
  ]),
  JamColours('Party', [
    0xFF005A, 0xFF6E00, 0xFFD200, 0x9600FF, 0xFF00C8, 0x4628FF, 0xFF3C28,
    0xFFBEE6, //
  ]),
  JamColours('Neon', [
    0xFF00AA, 0xC8FF00, 0x00FFE6, 0xFF5A00, 0x961EFF, 0x28FF3C, 0x0078FF,
    0xFFFF5A, //
  ]),
];

const List<String> _drumNames = [
  'Bass', 'Snare', 'High tom', 'Mid tom', 'Floor tom', 'Hi-hat', 'Crash',
  'Ride', //
];

// Pads 0 to 7 are the drums, then the effects, then White
const List<String> _fxNames = ['Wipe', 'Sparkle', 'Strobe', 'Rainbow'];
const String _fxLetters = 'wptr';
const int _firstFx = 8, _white = 12;

enum JamMode {
  flash('Flash and fade'),
  held('While held'),
  stay('Stay on');

  const JamMode(this.label);
  final String label;
}

String _hex6(int rgb) => rgb.toRadixString(16).padLeft(6, '0').toUpperCase();

/// The command for a hit. [kind] is one of f h s w p t r; [tenths] the fade.
String jamHit(String kind, int even, int odd, int tenths) =>
    '*jh$kind${_hex6(even)}${_hex6(odd)}${_two(tenths)}';

String jamRelease(int tenths) => '*jr${_two(tenths)}';

String jamLevel(int percent) =>
    '*jl${percent.clamp(0, 100).toString().padLeft(3, '0')}';

String _two(int tenths) => tenths.clamp(1, 30).toString().padLeft(2, '0');

/// Sends one command at a time. Bluetooth is slower than fingers, so a command
/// that is still waiting is dropped when a newer one makes it pointless.
class JamSender {
  JamSender(this._write);
  final Future<void> Function(String text) _write;
  final List<String> _waiting = [];
  bool _busy = false;

  static bool _isHit(String s) =>
      s.startsWith('*jh') || s.startsWith('*jr') || s == '*jc';

  void add(String text) {
    if (text.startsWith('*jh') || text == '*jc') _waiting.removeWhere(_isHit);
    if (text.startsWith('*jl')) {
      _waiting.removeWhere((s) => s.startsWith('*jl'));
    }
    _waiting.add(text);
    _run();
  }

  void clear() => _waiting.clear();

  Future<void> _run() async {
    if (_busy) return;
    _busy = true;
    while (_waiting.isNotEmpty) {
      final String text = _waiting.removeAt(0);
      try {
        await _write(text);
      } catch (e) {
        print('Pixel Jam: could not send "$text": $e');
      }
    }
    _busy = false;
  }
}

/// The card on the Custom tab.
class PixelJamCard extends StatelessWidget {
  const PixelJamCard({
    super.key,
    required this.bleCharacteristic,
    required this.isConnected,
    required this.patterns,
    required this.playing,
    required this.play,
    required this.ledsOn,
    required this.setLeds,
    required this.brightness,
    required this.setBrightness,
    required this.closed,
  });

  /// Asked for each time, as reconnecting gives a new one.
  final BluetoothCharacteristic? Function() bleCharacteristic;
  final bool Function() isConnected;

  /// The names of the patterns on the prop.
  final List<String> Function() patterns;

  /// The pattern played last, or ''.
  final String Function() playing;
  final void Function(String name, int bright) play;
  final bool Function() ledsOn;

  /// The same as the LEDs on/off switch.
  final void Function(bool on) setLeds;
  final int Function() brightness;
  final void Function(int level) setBrightness;

  /// The page has been left.
  final VoidCallback closed;

  @override
  Widget build(BuildContext context) => Card(
          child: ListTile(
        leading: const Icon(Icons.music_note_rounded, color: AppColors.orange),
        title: const Text('Pixel Jam'),
        subtitle: const Text('Play the prop live, like a drum kit.'),
        trailing: const Icon(Icons.arrow_forward_ios),
        onTap: () async {
          await Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => PixelJamPage(this)));
          closed();
        },
      ));
}

class PixelJamPage extends StatefulWidget {
  const PixelJamPage(this.prop, {super.key});

  /// How to reach the prop.
  final PixelJamCard prop;

  @override
  State<PixelJamPage> createState() => PixelJamPageState();
}

/// What is lit over the pattern. As on the prop, a new hit replaces the last.
class _Lit {
  _Lit(this.pad, this.kind, this.even, this.odd, this.start);
  final int pad;
  final String kind;
  final int even, odd;
  double start; // when it was hit, or let go of
  bool released = false;

  bool get holds => kind == 's' || (kind == 'h' && !released);
}

/// How brightly a drum on the screen glows.
class _Glow {
  _Glow(this.start, this.holds);
  double start;
  bool holds;
}

class PixelJamPageState extends State<PixelJamPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const String _starsKey = 'pixel_jam_stars';

  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier(0); // redraws the lights
  final ValueNotifier<int> _changed = ValueNotifier(0); // redraws the list
  double _now = 0; // seconds since the page opened

  // The prop
  late final JamSender _sender = JamSender(_write);
  StreamSubscription<String>? _sub;
  Timer? _ask;
  BluetoothCharacteristic? _jamOn; // the connection that said "jam on"
  bool _dark = false; // Blackout is held
  bool _darkByOff = false; // done with the LEDs on/off command

  // The pads
  bool _kit = true;
  JamMode _mode = JamMode.flash;
  int _set = 0;
  bool _two = false;
  int _last = 0; // the drum hit last: effects and On beat use its colour
  _Lit? _lit;
  final Map<int, _Glow> _glows = {};
  final Map<int, int> _fingers = {}; // finger -> the pad it is on

  // The faders
  int _level = 100; // Fade all, percent
  int _fade = 6; // tenths of a second
  late int _bright;

  // The beat and the loop
  final List<double> _taps = [];
  int _bpm = 120;
  double _beatStart = 0;
  int _beat = 0;
  bool _onBeat = false;
  String _loop = 'off'; // off, rec, play
  final List<(double, int)> _notes = [];
  double _loopStart = 0, _loopLength = 1;
  int _nextNote = 0;

  // The patterns
  Map<String, File> _files = {};
  List<String> _stars = [];
  String _pattern = ''; // '' : none (LEDs off)
  bool _known = false; // whether _pattern is what the prop is showing
  String? _next; // waiting for the beat
  bool _wait = false;
  PixelGrid? _picture; // the pattern, for the strip at the top

  bool get _live =>
      _jamOn != null &&
      widget.prop.isConnected() &&
      identical(_jamOn, widget.prop.bleCharacteristic());

  bool get _canAsk =>
      widget.prop.isConnected() && Constants.propFirmwareAtLeast(2, 7, 57);

  double get _fadeSec => _fade / 10;

  @override
  void initState() {
    super.initState();
    _bright = widget.prop.brightness().clamp(1, Constants.maxBrightness());
    if (widget.prop.isConnected()) {
      _pattern = widget.prop.ledsOn() ? widget.prop.playing() : '';
      _known = _pattern.isNotEmpty || !widget.prop.ledsOn();
    }
    _ticker = createTicker(_tick)..start();
    WidgetsBinding.instance.addObserver(this);
    _sub = Constants.propMessages.stream.listen(_onMessage);
    _askProp();
    // Again after a reconnection, and to bring the note up to date
    _ask = Timer.periodic(const Duration(seconds: 2), (_) => _askProp());
    _readStars();
    _readFiles();
  }

  @override
  void dispose() {
    _releaseAll();
    if (_live) {
      _sender.clear();
      _sender.add('*jc');
      _sender.add('*jam=0');
    }
    _ask?.cancel();
    _sub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _frame.dispose();
    _changed.dispose();
    super.dispose();
  }

  /// Nothing is left held when the app goes off the screen.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused) return;
    _releaseAll();
    _clearHit();
  }

  // ---- The prop

  Future<void> _write(String text) async {
    // While a picture is being sent the prop would take this as part of it
    if (Constants.patternUploads > 0) return;
    await widget.prop.bleCharacteristic()?.write(text.codeUnits);
  }

  void _send(String text) {
    if (_live) _sender.add(text);
  }

  void _askProp() {
    if (!mounted) return;
    if (_jamOn != null && !_live) _jamOn = null;
    if (!_live && _canAsk) _sender.add('*jam=1');
    setState(() {});
  }

  void _onMessage(String raw) {
    if (!mounted) return;
    final String s = raw.replaceAll('\u0000', '').trim();
    if (s == 'jam on' && !_live) {
      setState(() => _jamOn = widget.prop.bleCharacteristic());
      if (_level != 100) _send(jamLevel(_level));
    } else if (s == 'jam off') {
      setState(() => _jamOn = null);
    }
  }

  /// Why the drums aren't lighting the prop, or null when they are.
  String? get _note {
    if (_live) return null;
    if (!widget.prop.isConnected()) {
      return 'No prop connected: this only plays on the screen.';
    }
    return 'Drums and Fade all: on the screen only.';
  }

  void _explain() => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('On the screen only'),
          content: Text(!widget.prop.isConnected()
              ? 'Connect to a prop first. Until then you can try everything out here.'
              : 'The drums, effects, White and Fade all need newer firmware on '
                  'the prop. Patterns, Brightness and Blackout work now.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK')),
          ],
        ),
      );

  // ---- Hits

  int _colour(int drum) => jamSets[_set].colours[drum % 8];

  /// A pad is pressed. [auto]: by On beat or the loop, not by a finger.
  void _hit(int pad, {bool auto = false}) {
    if (pad < _firstFx) _last = pad;
    if (!auto && _loop == 'rec') _notes.add((_now - _loopStart, pad));

    final bool fx = pad >= _firstFx && pad < _white;
    final String kind = fx
        ? _fxLetters[pad - _firstFx]
        : auto
            ? 'f'
            : pad == _white || _mode == JamMode.held
                ? 'h'
                : _mode == JamMode.stay
                    ? 's'
                    : 'f';
    final bool holds = kind == 'h' || kind == 's';
    if (kind == 's') _glows.removeWhere((_, g) => g.holds);
    // The loop doesn't take away what a finger is still holding
    final bool fingerOnIt = _glows[pad]?.holds ?? false;
    if (!(auto && fingerOnIt)) _glows[pad] = _Glow(_now, holds);
    if (auto && (_lit?.kind == 'h' && !_lit!.released)) return;

    final int even = pad == _white ? 0xFFFFFF : _colour(_last);
    final int odd = pad == _white || !_two ? even : _colour(_last + 4);
    _lit = _Lit(pad, kind, even, odd, _now);
    _send(jamHit(kind, even, odd, _fade));
  }

  /// The finger is off the pad.
  void _release(int pad) {
    final glow = _glows[pad];
    if (glow == null || !glow.holds) return;
    if (_lit?.pad == pad && _lit!.kind == 's') return;
    glow
      ..holds = false
      ..start = _now;
    final lit = _lit;
    if (lit == null || lit.pad != pad || lit.kind != 'h') return;
    // Another pad may still be held: go back to that one
    final int? other = _fingers.values
        .where((id) => id != pad && (_glows[id]?.holds ?? false))
        .lastOrNull;
    if (other != null) {
      final int even = other == _white ? 0xFFFFFF : _colour(other);
      final int odd = other == _white || !_two ? even : _colour(other + 4);
      _lit = _Lit(other, 'h', even, odd, _now);
      _send(jamHit('h', even, odd, _fade));
      return;
    }
    lit
      ..released = true
      ..start = _now;
    _send(jamRelease(_fade));
  }

  void _down(int finger, int pad) {
    _fingers[finger] = pad;
    _hit(pad);
  }

  void _up(int finger) {
    final int? pad = _fingers.remove(finger);
    if (pad != null && !_fingers.containsValue(pad)) _release(pad);
  }

  void _releaseAll() {
    for (final f in _fingers.keys.toList()) {
      _up(f);
    }
    _blackout(false);
  }

  void _clearHit() {
    _fingers.clear();
    _glows.clear();
    _lit = null;
    _send('*jc');
  }

  void _blackout(bool on) {
    if (on == _dark) return;
    _dark = on;
    if (on) {
      if (_live) {
        _send('*jb1');
      } else if (widget.prop.isConnected() &&
          widget.prop.ledsOn() &&
          Constants.patternUploads == 0) {
        _darkByOff = true;
        widget.prop.setLeds(false);
      }
    } else if (_darkByOff) {
      _darkByOff = false;
      if (widget.prop.isConnected()) widget.prop.setLeds(true);
    } else {
      _send('*jb0');
    }
  }

  // ---- The beat and the loop

  void _tick(Duration time) {
    _now = time.inMicroseconds / 1e6;
    final int beat = ((_now - _beatStart) * _bpm / 60).floor();
    if (beat != _beat) {
      _beat = beat;
      if (_onBeat) _hit(_last, auto: true);
      final String? next = _next;
      if (next != null) _play(next);
    }
    if (_loop == 'play') {
      while (_nextNote < _notes.length &&
          _now - _loopStart >= _notes[_nextNote].$1) {
        _hit(_notes[_nextNote++].$2, auto: true);
      }
      if (_now - _loopStart >= _loopLength) {
        _loopStart += _loopLength;
        // A long pause: don't play all the missed rounds at once
        if (_now - _loopStart >= _loopLength) _loopStart = _now;
        _nextNote = 0;
      }
    }
    _glows.removeWhere((_, g) => !g.holds && _now - g.start >= _fadeSec);
    final lit = _lit;
    if (lit != null && !lit.holds && _now - lit.start >= _fadeSec) _lit = null;
    _frame.value++;
  }

  void _tapBeat() {
    if (_taps.isNotEmpty && _now - _taps.last > 2) _taps.clear();
    _taps.add(_now);
    if (_taps.length > 5) _taps.removeAt(0);
    if (_taps.length > 1 && _now > _taps.first) {
      _bpm = (60 * (_taps.length - 1) / (_now - _taps.first))
          .round()
          .clamp(40, 220);
    }
    _beatStart = _now;
    _beat = 0;
    setState(() {});
  }

  void _loopTap() => setState(() {
        if (_loop == 'off') {
          _notes.clear();
          _loopStart = _now;
          _loop = 'rec';
        } else if (_loop == 'rec' && _notes.isNotEmpty) {
          _loopLength = math.max(0.5, _now - _loopStart);
          _loopStart = _now;
          _nextNote = 0;
          _loop = 'play';
        } else {
          _loop = 'off';
        }
      });

  // ---- Patterns

  static String _label(String name) => name.isEmpty
      ? 'no pattern'
      : name.replaceFirst(RegExp(r'^!\d\d'), '').replaceAll('_', ' ').trim();

  List<String> get _names {
    final seen = <String>{};
    return [
      for (final n in widget.prop.patterns())
        if (n.trim().isNotEmpty && seen.add(n)) n
    ];
  }

  /// None, the starred ones, then the rest.
  List<String> get _ordered {
    final names = _names;
    return [
      '',
      for (final n in _stars)
        if (names.contains(n)) n,
      for (final n in names)
        if (!_stars.contains(n)) n,
    ];
  }

  Future<void> _readStars() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _stars = prefs.getStringList(_starsKey) ?? []);
    _changed.value++;
  }

  Future<void> _star(String name) async {
    setState(() => _stars = _stars.contains(name)
        ? ([..._stars]..remove(name))
        : [..._stars, name]);
    _changed.value++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_starsKey, _stars);
  }

  /// The phone's copies of the pictures: this prop's own folder first.
  Future<void> _readFiles() async {
    final found = <String, File>{};
    void read(Directory d) {
      if (!d.existsSync()) return;
      for (final e in d.listSync()) {
        if (e is File && e.path.toLowerCase().endsWith('.bmp')) {
          found.putIfAbsent(p.basename(e.path).split('.').first, () => e);
        }
      }
    }

    try {
      final docs = (await getApplicationDocumentsDirectory()).path;
      if (Constants.chipid_patterns_directory.isNotEmpty) {
        read(Directory('$docs/${Constants.chipid_patterns_directory}'));
      }
      final base = Directory('$docs/${Constants.PATTERN_DIRECTORY}');
      if (base.existsSync()) {
        base.listSync().whereType<Directory>().forEach(read);
      }
    } catch (e) {
      print('Pixel Jam: could not read the patterns: $e');
    }
    if (!mounted) return;
    setState(() => _files = found);
    _changed.value++;
    _readPicture();
  }

  Future<void> _readPicture() async {
    final String name = _pattern;
    PixelGrid? grid;
    final File? file = _files[name];
    if (file != null) {
      try {
        grid = await gridFromPatternFile(await file.readAsBytes(), _leds);
      } catch (e) {
        print('Pixel Jam: could not read $name: $e');
      }
    }
    if (mounted && name == _pattern) _picture = grid;
  }

  void _choose(String name) {
    if (!widget.prop.isConnected()) {
      Constants.pleaseconnect(context);
      return;
    }
    if (_wait && !(_known && name == _pattern)) {
      setState(() => _next = name);
      _changed.value++;
    } else {
      _play(name);
    }
  }

  void _play(String name) {
    _next = null;
    if (!widget.prop.isConnected() || Constants.patternUploads > 0) {
      setState(() {});
      _changed.value++;
      return;
    }
    if (name.isEmpty) {
      if (widget.prop.ledsOn()) widget.prop.setLeds(false);
    } else {
      widget.prop.play(name, _bright);
    }
    // The prop is showing it now, so letting go of Blackout has nothing to undo
    _darkByOff = false;
    setState(() {
      _pattern = name;
      _known = true;
    });
    _changed.value++;
    _readPicture();
  }

  void _surprise() {
    final others = [
      for (final n in _names)
        if (n != _pattern) n
    ];
    if (others.isNotEmpty)
      _choose(others[math.Random().nextInt(others.length)]);
  }

  // ---- The page

  static const Color _on = AppColors.cyan;
  static const Color _button = AppColors.surfaceRaised;

  @override
  Widget build(BuildContext context) {
    return PopScope(
        onPopInvokedWithResult: (_, __) => _releaseAll(),
        child: Scaffold(
          appBar: PagesAppBar(doleading: true, ptitle: 'Pixel Jam'),
          body: SafeArea(
            top: false,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.1,
              child: LayoutBuilder(builder: (context, box) {
                final double width = math.min(box.maxWidth, 520) - 24;
                // Shorter rows on a shorter screen, so the drums stay big
                final bool tall = box.maxHeight >= 790;
                final double gap = tall ? 9 : 6;
                final String? note = _note;
                final double rest = (tall ? 456 : 398) +
                    gap * 8 +
                    (note == null ? 0 : 26 + gap);
                final double pads = math.max(
                    200,
                    math.min(width * _kitSize.height / _kitSize.width,
                        box.maxHeight - rest));
                final rows = <Widget>[
                  SizedBox(
                    height: tall ? 44 : 34,
                    child: Semantics(
                      label: 'Preview of the lights on the prop',
                      child: RepaintBoundary(
                          child: CustomPaint(painter: _StripPainter(this))),
                    ),
                  ),
                  if (note != null) _noteRow(note),
                  _modeRow(tall ? 42 : 38),
                  SizedBox(height: pads, child: _kit ? _drums() : _grid()),
                  _fxRow(tall ? 46 : 42),
                  _setRow(tall ? 46 : 42),
                  _faders(tall ? 32 : 28),
                  _patternRow(tall ? 80 : 70),
                  _bottomRow(tall ? 58 : 50),
                ];
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: gap),
                      child: SizedBox(
                        width: width,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (int i = 0; i < rows.length; i++) ...[
                              if (i > 0) SizedBox(height: gap),
                              rows[i],
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ));
  }

  Widget _noteRow(String note) => InkWell(
        onTap: _explain,
        child: SizedBox(
          height: 26,
          child: Row(children: [
            const Icon(Icons.info_outline_rounded,
                size: 18, color: AppColors.orange),
            const SizedBox(width: 8),
            Expanded(
                child: Text(note,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.subtitleText))),
          ]),
        ),
      );

  /// A flat button that acts when it is tapped.
  Widget _tapButton(
          {required Widget child,
          required VoidCallback onTap,
          bool selected = false,
          Color? colour,
          double radius = 14}) =>
      Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: colour ?? (selected ? AppColors.cyanDim : _button),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius),
              side: BorderSide(
                  color: selected ? _on : AppColors.border, width: 1.5)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: onTap, child: Center(child: child)),
        ),
      );

  /// A button that acts as soon as it is touched, and again when let go of.
  Widget _touchButton(
          {required Widget child,
          required Color colour,
          required void Function(int finger) down,
          void Function(int finger)? up,
          Color? line}) =>
      _TouchButton(
          colour: colour,
          line: line,
          down: down,
          up: up ?? (_) {},
          child: child);

  Widget _modeRow(double h) => SizedBox(
        height: h,
        child: Row(children: [
          for (final m in JamMode.values) ...[
            Expanded(
              child: _tapButton(
                radius: h / 2,
                selected: _mode == m,
                onTap: () {
                  _clearHit();
                  setState(() => _mode = m);
                },
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(m.label,
                        maxLines: 1,
                        style: heading(
                            size: 13,
                            colour: _mode == m ? _on : AppColors.text))),
              ),
            ),
            const SizedBox(width: 6),
          ],
          SizedBox(
            width: h + 8,
            child: Tooltip(
              message: _kit ? 'Show pads' : 'Show drums',
              child: _tapButton(
                radius: h / 2,
                onTap: () {
                  _releaseAll();
                  setState(() => _kit = !_kit);
                },
                child: Icon(
                    _kit ? Icons.grid_view_rounded : Icons.album_rounded,
                    size: 20,
                    color: _on),
              ),
            ),
          ),
        ]),
      );

  Widget _drums() => LayoutBuilder(builder: (context, box) {
        final double scale = math.min(
            box.maxWidth / _kitSize.width, box.maxHeight / _kitSize.height);
        final Offset at = Offset((box.maxWidth - _kitSize.width * scale) / 2,
            (box.maxHeight - _kitSize.height * scale) / 2);
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            final int? pad = jamDrumAt((e.localPosition - at) / scale);
            if (pad != null) _down(e.pointer, pad);
          },
          onPointerUp: (e) => _up(e.pointer),
          onPointerCancel: (e) => _up(e.pointer),
          child: RepaintBoundary(
              child: CustomPaint(
                  size: box.biggest, painter: _KitPainter(this, at, scale))),
        );
      });

  static Color _ink(int c) =>
      ((c >> 16) & 255) * .3 + ((c >> 8) & 255) * .59 + (c & 255) * .11 > 95
          ? AppColors.background
          : Colors.white;

  Widget _grid() => Column(children: [
        for (int r = 0; r < 2; r++) ...[
          if (r > 0) const SizedBox(height: 8),
          Expanded(
            child:
                Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (int i = r * 4; i < r * 4 + 4; i++) ...[
                if (i > r * 4) const SizedBox(width: 8),
                Expanded(
                  child: _touchButton(
                    colour: Color(0xFF000000 | _colour(i)),
                    down: (f) => _down(f, i),
                    up: _up,
                    child: Text(_drumNames[i],
                        textAlign: TextAlign.center,
                        style: heading(size: 15, colour: _ink(_colour(i)))),
                  ),
                ),
              ],
            ]),
          ),
        ],
      ]);

  Widget _fxRow(double h) => SizedBox(
        height: h,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (int i = 0; i < _fxNames.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _touchButton(
                colour: _button,
                line: AppColors.orange,
                down: (f) => _down(f, _firstFx + i),
                up: _up,
                child: Text(_fxNames[i], maxLines: 1, style: heading(size: 14)),
              ),
            ),
          ],
        ]),
      );

  Widget _setRow(double h) {
    Widget button(String name, List<int> colours, bool on, VoidCallback tap) =>
        Expanded(
          child: _tapButton(
            radius: 10,
            selected: on,
            colour: _button,
            onTap: tap,
            child: Column(children: [
              Expanded(
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final c in colours)
                        Expanded(
                            child: ColoredBox(color: Color(0xFF000000 | c))),
                    ]),
              ),
              SizedBox(
                  height: h * .56,
                  child: Center(
                      child:
                          Text(name, maxLines: 1, style: heading(size: 12)))),
            ]),
          ),
        );
    return SizedBox(
      height: h,
      child: Row(children: [
        for (int i = 0; i < jamSets.length; i++) ...[
          button(jamSets[i].name, jamSets[i].colours.sublist(0, 5), _set == i,
              () => setState(() => _set = i)),
          const SizedBox(width: 6),
        ],
        button(
            '2-tone',
            [for (int i = 0; i < 8; i++) _colour(i.isEven ? 0 : 4)],
            _two,
            () => setState(() => _two = !_two)),
      ]),
    );
  }

  Widget _faders(double h) => Column(children: [
        _fader(h, 'Fade all', AppColors.orange, _level, 0, 100, '$_level%',
            (v) {
          _level = v;
          _send(jamLevel(v));
        }),
        _fader(h, 'Flash fade', _on, _fade, 1, 30,
            '${_fadeSec.toStringAsFixed(1)} s', (v) => _fade = v),
        _fader(h, 'Brightness', _on, _bright, 1, Constants.maxBrightness(),
            '$_bright', (v) {
          _bright = v;
          if (widget.prop.isConnected() && Constants.patternUploads == 0) {
            widget.prop.setBrightness(v);
          }
        }),
      ]);

  Widget _fader(double h, String name, Color colour, int value, int min,
          int max, String text, void Function(int v) set) =>
      SizedBox(
        height: h,
        child: Row(children: [
          SizedBox(
              width: 80,
              child: Text(name, style: const TextStyle(fontSize: 14))),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 6,
                activeTrackColor: colour,
                thumbColor: colour,
                overlayShape: SliderComponentShape.noOverlay,
                tickMarkShape: SliderTickMarkShape.noTickMark,
              ),
              child: Slider(
                value: value.clamp(min, max).toDouble(),
                min: min.toDouble(),
                max: max.toDouble(),
                divisions: max - min,
                semanticFormatterCallback: (_) => '$name $text',
                onChanged: (v) {
                  if (v.round() != value) setState(() => set(v.round()));
                },
              ),
            ),
          ),
          SizedBox(
              width: 48,
              child: Text(text,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 14, color: colour))),
        ]),
      );

  /// A pattern's picture, or its name when the phone has no copy of it.
  Widget _thumb(String name, {bool label = true}) {
    if (name.isEmpty) return const ColoredBox(color: Colors.black);
    Widget text() => Container(
          color: AppColors.background,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(4),
          child: Text(label ? _label(name) : 'No picture',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: AppColors.mutedText)),
        );
    final File? file = _files[name];
    if (file == null) return text();
    return PatternThumb(file,
        fit: BoxFit.cover,
        quarterTurns: 1,
        errorBuilder: (_, __, ___) => text());
  }

  Color _tileLine(String name) => _known && name == _pattern
      ? _on
      : name == _next
          ? AppColors.orange
          : AppColors.border;

  Widget _patternRow(double h) {
    final names = _ordered;
    final double tile = h - 22;
    return SizedBox(
      height: h,
      child: Column(children: [
        SizedBox(
          height: 22,
          child: Row(children: [
            const Text('Pattern: ',
                style: TextStyle(fontSize: 14, color: AppColors.mutedText)),
            Expanded(
                child: Text(_known ? _label(_pattern) : 'tap one to play it',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14))),
            if (_next != null)
              Flexible(
                  child: Text('next: ${_label(_next!)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14, color: AppColors.orange))),
          ]),
        ),
        SizedBox(
          height: tile,
          child: Row(children: [
            Expanded(
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: names.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => SizedBox(
                  width: 76,
                  child: Semantics(
                    button: true,
                    label: _label(names[i]),
                    child: GestureDetector(
                      onTap: () => _choose(names[i]),
                      child: _framed(_tileLine(names[i]), 10, _thumb(names[i])),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 58,
              child: _tapButton(
                  radius: 10,
                  onTap: _openList,
                  child: Text('All', style: heading(size: 15, colour: _on))),
            ),
          ]),
        ),
      ]),
    );
  }

  static Widget _framed(Color line, double radius, Widget child) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            color: Colors.black, borderRadius: BorderRadius.circular(radius)),
        foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: line, width: 2)),
        child: SizedBox.expand(child: child),
      );

  Widget _bottomRow(double h) {
    Widget words(String top, String under, {Color? ink, Color? inkUnder}) =>
        Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(top, maxLines: 1, style: heading(size: 13, colour: ink)),
          Text(under,
              maxLines: 1,
              style: TextStyle(
                  fontSize: 12,
                  color: inkUnder ?? ink ?? AppColors.subtitleText)),
        ]);
    final buttons = <Widget>[
      _touchButton(
          colour: _button,
          line: AppColors.border,
          down: (_) => _tapBeat(),
          child: words('Tap beat', '$_bpm BPM')),
      _tapButton(
          selected: _onBeat,
          onTap: () => setState(() => _onBeat = !_onBeat),
          child: words('On beat', _onBeat ? 'on' : 'off')),
      _tapButton(
          selected: _loop == 'play',
          colour: _loop == 'rec' ? const Color(0xFFA81C1C) : null,
          onTap: _loopTap,
          child: words(
              'Loop',
              switch (_loop) {
                'rec' => 'stop',
                'play' => 'clear',
                _ => 'record'
              },
              inkUnder: _loop == 'rec' ? Colors.white : null)),
      _touchButton(
          colour: Colors.white,
          down: (f) => _down(f, _white),
          up: _up,
          child: words('White', 'hold', ink: AppColors.onAccent)),
      _touchButton(
          colour: AppColors.orange,
          down: (_) => _blackout(true),
          up: (_) => _blackout(false),
          child: words('Blackout', 'hold', ink: AppColors.onAccent)),
    ];
    return SizedBox(
      height: h,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (int i = 0; i < buttons.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: buttons[i]),
        ],
      ]),
    );
  }

  void _openList() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: AppColors.surface,
        builder: (_) =>
            FractionallySizedBox(heightFactor: 0.86, child: _PatternList(this)),
      );
}

/// Every pattern on the prop, with a search and stars.
class _PatternList extends StatefulWidget {
  const _PatternList(this.jam);
  final PixelJamPageState jam;

  @override
  State<_PatternList> createState() => _PatternListState();
}

class _PatternListState extends State<_PatternList> {
  String _find = '';
  bool _starred = false;

  @override
  Widget build(BuildContext context) {
    final jam = widget.jam;
    return ValueListenableBuilder(
      valueListenable: jam._changed,
      builder: (context, _, __) {
        final words = _find
            .toLowerCase()
            .split(RegExp(r'[ _]+'))
            .where((w) => w.isNotEmpty);
        final names = [
          for (final n in jam._names)
            if ((!_starred || jam._stars.contains(n)) &&
                words.every(PixelJamPageState._label(n).toLowerCase().contains))
              n
        ];
        Widget choice(String text, bool on, VoidCallback tap) => Expanded(
              child: SizedBox(
                height: 44,
                child: jam._tapButton(
                    radius: 22,
                    selected: on,
                    onTap: tap,
                    child: Text(text,
                        maxLines: 1,
                        style: heading(
                            size: 13,
                            colour: on ? AppColors.cyan : AppColors.text))),
              ),
            );
        return Padding(
          padding: EdgeInsets.fromLTRB(
              16, 14, 16, MediaQuery.viewInsetsOf(context).bottom),
          child: Column(children: [
            Row(children: [
              Expanded(child: Text('Patterns', style: heading(size: 21))),
              FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.orange,
                      foregroundColor: AppColors.onAccent),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Done')),
            ]),
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(
                  hintText: 'Find a pattern',
                  prefixIcon: Icon(Icons.search_rounded)),
              onChanged: (v) => setState(() => _find = v),
            ),
            const SizedBox(height: 12),
            Row(children: [
              choice('Favourites', _starred,
                  () => setState(() => _starred = !_starred)),
              const SizedBox(width: 8),
              choice('Wait for beat', jam._wait, () {
                jam.setState(() {
                  jam._wait = !jam._wait;
                  jam._next = null;
                });
                jam._changed.value++;
              }),
              const SizedBox(width: 8),
              choice('Surprise me', false, jam._surprise),
            ]),
            const SizedBox(height: 12),
            Expanded(
              child: names.isEmpty
                  ? const Center(child: Text('No patterns found.'))
                  : GridView.builder(
                      padding: const EdgeInsets.only(bottom: 20),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 240,
                              mainAxisExtent: 112,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12),
                      itemCount: names.length,
                      itemBuilder: (_, i) => _tile(jam, names[i]),
                    ),
            ),
          ]),
        );
      },
    );
  }

  Widget _tile(PixelJamPageState jam, String name) {
    final bool star = jam._stars.contains(name);
    return GestureDetector(
      onTap: () => jam._choose(name),
      child: PixelJamPageState._framed(
        jam._tileLine(name),
        12,
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: jam._thumb(name, label: false)),
          Container(
            height: 44,
            color: AppColors.background,
            padding: const EdgeInsets.only(left: 12),
            child: Row(children: [
              Expanded(
                  child: Text(PixelJamPageState._label(name),
                      maxLines: 1, overflow: TextOverflow.ellipsis)),
              IconButton(
                tooltip: star ? 'Remove from favourites' : 'Add to favourites',
                icon: Icon(
                    star ? Icons.star_rounded : Icons.star_border_rounded,
                    color: const Color(0xFFFFC93D)),
                onPressed: () => jam._star(name),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _TouchButton extends StatefulWidget {
  const _TouchButton(
      {required this.colour,
      this.line,
      required this.down,
      required this.up,
      required this.child});
  final Color colour;
  final Color? line;
  final void Function(int finger) down, up;
  final Widget child;

  @override
  State<_TouchButton> createState() => _TouchButtonState();
}

class _TouchButtonState extends State<_TouchButton> {
  final Set<int> _on = {};

  void _end(int finger) {
    if (!_on.remove(finger)) return;
    if (mounted) setState(() {});
    if (_on.isEmpty) widget.up(finger);
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        onTap: () {
          widget.down(-1);
          widget.up(-1);
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            setState(() => _on.add(e.pointer));
            widget.down(e.pointer);
          },
          onPointerUp: (e) => _end(e.pointer),
          onPointerCancel: (e) => _end(e.pointer),
          child: Container(
            alignment: Alignment.center,
            foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: _on.isEmpty ? null : Colors.white.withValues(alpha: .3)),
            decoration: BoxDecoration(
                color: widget.colour,
                borderRadius: BorderRadius.circular(14),
                border: widget.line == null
                    ? null
                    : Border.all(color: widget.line!, width: 1.5)),
            child: widget.child,
          ),
        ),
      );
}

// ---- The drawings

const int _leds = 36; // in the strip at the top

class _StripPainter extends CustomPainter {
  _StripPainter(this.jam) : super(repaint: jam._frame);
  final PixelJamPageState jam;

  @override
  bool shouldRepaint(_StripPainter old) => true;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
        Paint()..color = Colors.black);
    final double t = jam._now;
    final double k =
        (.3 + .7 * jam._bright / Constants.maxBrightness()) * jam._level / 100;
    final double step = (size.width - 20) / _leds;
    final PixelGrid? pic = jam._picture;
    final int col = pic == null ? 0 : (t * 12).floor() % pic.cols;
    for (int i = 0; i < _leds; i++) {
      final int c =
          jam._dark ? 0 : jam._over(pic == null ? 0 : pic.at(i, col), i, t);
      int part(int shift) => (((c >> shift) & 255) * k).round();
      final Color colour = Color.fromARGB(255, part(16), part(8), part(0));
      if (part(16) + part(8) + part(0) == 0) continue;
      final Offset at = Offset(10 + (i + .5) * step, size.height / 2);
      canvas.drawCircle(
          at,
          step * 1.7,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = RadialGradient(colors: [
              colour.withValues(alpha: .5),
              colour.withValues(alpha: 0)
            ]).createShader(Rect.fromCircle(center: at, radius: step * 1.7)));
      canvas.drawRect(
          Rect.fromCenter(center: at, width: step * .62, height: step * .85),
          Paint()..color = colour);
    }
  }
}

extension on PixelJamPageState {
  /// LED [i] of the pattern with the hit over it: the brighter of the two for
  /// red, green and blue.
  int _over(int under, int i, double t) {
    final lit = _lit;
    if (lit == null) return under & 0xFFFFFF;
    final double age = t - lit.start;
    double a = lit.holds ? 1 : (1 - age / _fadeSec).clamp(0.0, 1.0);
    int c = i.isEven ? lit.even : lit.odd;
    switch (lit.kind) {
      case 'w':
        final double out = (i + .5 - _leds / 2).abs() / (_leds / 2);
        if (out > age / _fadeSec * 2) a = 0;
      case 'p':
        if (math.sin(i * 91.7 + (t * 8).floor() * 37.3) < .55) a = 0;
      case 't':
        a = (age * 8) % 1 < .5 ? 1 : 0;
      case 'r':
        c = HSVColor.fromAHSV(1, ((i / _leds + t) % 1) * 360, 1, 1)
            .toColor()
            .toARGB32();
    }
    int part(int s) =>
        math.max((under >> s) & 255, (((c >> s) & 255) * a).round()) << s;
    return part(16) | part(8) | part(0);
  }
}

const Size _kitSize = Size(358, 280);

enum _Kind { cymbal, drum, bass }

class _Piece {
  const _Piece(this.pad, this.name, this.kind, this.x, this.y, this.w, this.h,
      [this.tilt = 0]);
  final int pad;
  final String name;
  final _Kind kind;
  final double x, y, w, h;
  final double tilt; // degrees
  Rect get rect => Rect.fromLTWH(x, y, w, h);
}

// In drawing order: the last ones are on top
const List<_Piece> _pieces = [
  _Piece(6, 'Crash cymbal', _Kind.cymbal, 30, 6, 116, 48, -8),
  _Piece(7, 'Ride cymbal', _Kind.cymbal, 226, 14, 126, 48, 9),
  _Piece(0, 'Bass drum', _Kind.bass, 101, 112, 156, 156),
  _Piece(2, 'High tom', _Kind.drum, 88, 58, 84, 66, -5),
  _Piece(3, 'Mid tom', _Kind.drum, 186, 58, 84, 66, 5),
  _Piece(5, 'Hi-hat', _Kind.cymbal, 0, 82, 78, 48),
  _Piece(1, 'Snare drum', _Kind.drum, 10, 142, 96, 62),
  _Piece(4, 'Floor tom', _Kind.drum, 256, 140, 100, 112),
];

/// The drum at a point of the 358 x 280 drawing, or null.
int? jamDrumAt(Offset at) {
  for (final d in _pieces.reversed) {
    final bool inside = d.kind == _Kind.bass
        ? (at - d.rect.center).distance <= d.w / 2
        : d.rect.contains(at);
    if (inside) return d.pad;
  }
  return null;
}

class _KitPainter extends CustomPainter {
  _KitPainter(this.jam, this.at, this.scale) : super(repaint: jam._frame);
  final PixelJamPageState jam;
  final Offset at;
  final double scale;

  @override
  bool shouldRepaint(_KitPainter old) => true;

  @override
  SemanticsBuilderCallback get semanticsBuilder => (_) => [
        for (final d in _pieces)
          CustomPainterSemantics(
            rect: Rect.fromLTWH(at.dx + d.x * scale, at.dy + d.y * scale,
                d.w * scale, d.h * scale),
            properties: SemanticsProperties(
                button: true,
                label: d.name,
                textDirection: TextDirection.ltr,
                onTap: () {
                  jam._down(-1, d.pad);
                  jam._up(-1);
                }),
          ),
      ];

  @override
  bool shouldRebuildSemantics(_KitPainter old) =>
      old.at != at || old.scale != scale;

  static Paint _line(Color c, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..color = c;
  static Paint _fill(Color c) => Paint()..color = c;

  static void _dashes(Canvas canvas, Path path, Paint paint) {
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 11) {
        canvas.drawPath(m.extractPath(d, math.min(d + 7, m.length)), paint);
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(scale);
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(179, 266), width: 344, height: 24),
        _fill(const Color(0xFF1A2029)));
    final stand = _line(const Color(0xFF5B6675), 3)
      ..strokeCap = StrokeCap.round;
    for (final (x, top, foot, low, spread) in const [
      (88.0, 30.0, 240.0, 268.0, 22.0),
      (290.0, 40.0, 240.0, 268.0, 22.0),
      (36.0, 92.0, 240.0, 266.0, 19.0),
      (62.0, 190.0, 236.0, 266.0, 23.0),
    ]) {
      canvas.drawLine(Offset(x, top), Offset(x, low - 4), stand);
      canvas.drawLine(Offset(x, foot), Offset(x - spread, low), stand);
      canvas.drawLine(Offset(x, foot), Offset(x + spread, low), stand);
    }
    canvas.drawLine(const Offset(160, 110), const Offset(160, 130), stand);
    canvas.drawLine(const Offset(198, 110), const Offset(198, 130), stand);

    for (final d in _pieces) {
      final glow = jam._glows[d.pad];
      final double a = glow == null
          ? 0
          : glow.holds
              ? 1
              : (1 - (jam._now - glow.start) / jam._fadeSec).clamp(0.0, 1.0);
      final Color c = Color(0xFF000000 | jam._colour(d.pad));
      canvas.save();
      canvas.translate(d.rect.center.dx, d.rect.center.dy);
      if (a > 0) {
        final halo = Rect.fromCenter(
            center: Offset.zero, width: d.w + 52, height: d.h + 52);
        canvas.drawOval(
            halo,
            Paint()
              ..shader = RadialGradient(
                      colors: [c.withValues(alpha: a), c.withValues(alpha: 0)])
                  .createShader(halo));
      }
      canvas.rotate(d.tilt * math.pi / 180);
      canvas.translate(-d.w / 2, -d.h / 2);
      switch (d.kind) {
        case _Kind.bass:
          _bass(canvas, d, c, a);
        case _Kind.drum:
          _drum(canvas, d, c, a);
        case _Kind.cymbal:
          _cymbal(canvas, d, c, a);
      }
      canvas.restore();
    }
    canvas.restore();
  }

  void _bass(Canvas canvas, _Piece d, Color c, double a) {
    const mid = Offset(78, 78);
    canvas.drawCircle(mid, 74, _fill(const Color(0xFF12171E)));
    canvas.drawCircle(mid, 74, _line(const Color(0xFFAAB4C2), 7));
    canvas.drawCircle(mid, 64, _fill(c.withValues(alpha: .12 + .8 * a)));
    _dashes(canvas, Path()..addOval(Rect.fromCircle(center: mid, radius: 64)),
        _line(c, 7));
    for (final (text, size, y) in const [
      ('PIXEL', 26.0, 64.0),
      ('JAM', 32.0, 92.0)
    ]) {
      final t = TextPainter(
          text: TextSpan(
              text: text,
              style: heading(
                  size: size, weight: FontWeight.w700, colour: Colors.white)),
          textDirection: TextDirection.ltr)
        ..layout();
      t.paint(canvas, Offset(78 - t.width / 2, y - t.height / 2));
      t.dispose();
    }
  }

  void _drum(Canvas canvas, _Piece d, Color c, double a) {
    final double r = d.w - 4, b = d.h - 18;
    Path curve(double y) => Path()
      ..moveTo(4, y)
      ..arcToPoint(Offset(r, y),
          radius: Radius.elliptical(d.w / 2 - 4, 14), clockwise: false);
    final body = curve(b)
      ..lineTo(r, 16)
      ..lineTo(4, 16)
      ..close();
    canvas.drawPath(body, _fill(const Color(0xFF2B3440)));
    canvas.drawPath(body, _line(const Color(0xFFAAB4C2), 2));
    canvas.drawPath(body, _fill(c.withValues(alpha: .2 + .6 * a)));
    _dashes(canvas, curve(b - 8), _line(c, 7));
    final head = Rect.fromLTRB(4, 2, r, 30);
    canvas.drawOval(head, _fill(const Color(0xFFE8ECF1)));
    canvas.drawOval(head, _fill(c.withValues(alpha: .95 * a)));
    canvas.drawOval(head, _line(const Color(0xFFAAB4C2), 4));
  }

  void _cymbal(Canvas canvas, _Piece d, Color c, double a) {
    Rect oval(double y, double rx, double ry) => Rect.fromCenter(
        center: Offset(d.w / 2, y), width: rx * 2, height: ry * 2);
    final double rx = d.w / 2 - 4;
    if (d.pad == 5) {
      canvas.drawOval(oval(32, rx, 9), _fill(const Color(0xFF8A6A1E)));
    }
    final top = oval(24, rx, 12);
    canvas.drawOval(top, _fill(const Color(0xFFD3A93F)));
    canvas.drawOval(top, _fill(c.withValues(alpha: .95 * a)));
    _dashes(canvas, Path()..addOval(top), _line(c, 5));
    canvas.drawOval(oval(19, 11, 6), _fill(const Color(0xFFF0CF74)));
  }
}
