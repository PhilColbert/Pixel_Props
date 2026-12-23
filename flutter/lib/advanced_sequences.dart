// 2.7 Advanced sequences: a show for several props at once.
//
// One row of patterns for each prop, all on the same time line, with an
// optional song underneath. Opened with the Advanced button on the Sequences
// page. Shows are kept on the phone in their own folder (advanced_sequences),
// so ordinary sequences are not touched.
//
// Sending a show to the props is not here yet: it needs new prop firmware.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:back_button_interceptor/back_button_interceptor.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_waveform/just_waveform.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/constants.dart' as Constants;
import 'package:PixelProps/image_editor.dart' show pickPatternFiles;
import 'package:PixelProps/pattern_bmp.dart' show dragonAnimFrameCount;
import 'package:PixelProps/preview_cache.dart';
import 'package:PixelProps/prop_finder.dart' show isPixelProp;
import 'package:PixelProps/ui_kit.dart';

/// Folder (in the app's documents) where shows are saved.
const String advancedSequencesDirectory = 'advanced_sequences';
const String _lastShowKey = 'advanced_sequence';

const Color _startColour = Color(0xFF5BE38A);
const Color _endColour = Color(0xFFFF6B6B);
const Color _musicColour = Color(0xFFB58CFF);

const String _noLightName = '!No Light';
const String _noLightPath = 'Specials/No Light.bmp';

// ------------------------------------------------------------------ the show

/// One pattern in a prop's row. Saved as the same five values as a row of an
/// ordinary sequence: name, file, seconds, brightness, speed.
class ShowItem {
  ShowItem(this.name, this.path, this.ms, this.bright, this.speed);

  factory ShowItem.fromJson(List r) => ShowItem(
      '${r[0]}',
      '${r[1]}',
      (((double.tryParse('${r[2]}') ?? 10) * 1000).round())
          .clamp(minMs, maxMs)
          .toInt(),
      '${r[3]}',
      '${r[4]}');

  static const int minMs = 100;
  static const int maxMs = 3600 * 1000;

  final String name;
  final String path;
  int ms;
  String bright;
  String speed;

  bool get noLight => name == _noLightName;

  String get label {
    String n = name;
    if (n.startsWith('!')) n = n.substring(1);
    if (n.length > 2 && int.tryParse(n.substring(0, 2)) != null) {
      n = n.substring(2); // built-in patterns are stored as "!05name"
    }
    return n.replaceAll('_', ' ');
  }

  ShowItem copy() => ShowItem(name, path, ms, bright, speed);
  List<String> toJson() => [name, path, secondsText(ms), bright, speed];
}

class ShowProp {
  ShowProp(this.name, [List<ShowItem>? items]) : items = items ?? [];
  String name;
  final List<ShowItem> items;

  int startOf(int index) {
    int t = 0;
    for (int i = 0; i < index; i++) {
      t += items[i].ms;
    }
    return t;
  }

  int get lengthMs => startOf(items.length);
}

/// 10000 -> "10", 1500 -> "1.5"
String secondsText(int ms) {
  if (ms % 1000 == 0) return '${ms ~/ 1000}';
  return (ms / 1000)
      .toStringAsFixed(3)
      .replaceFirst(RegExp(r'0+$'), '');
}

/// 83000 -> "1:23", 83500 -> "1:23.5"
String clockText(int ms) {
  final int tenths = (ms / 100).round();
  final int s = tenths ~/ 10;
  final String t = '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  return tenths % 10 == 0 ? t : '$t.${tenths % 10}';
}

/// Where a dragged pattern goes in [to]: before the first pattern whose
/// middle is later than [ms].
int dropIndex(ShowProp to, int ms) {
  int t = 0;
  for (int i = 0; i < to.items.length; i++) {
    if (ms < t + to.items[i].ms / 2) return i;
    t += to.items[i].ms;
  }
  return to.items.length;
}

/// Moves a pattern to place [toIndex] (counted before it is taken out).
/// Returns its new index.
int moveItem(ShowProp from, int index, ShowProp to, int toIndex) {
  final ShowItem it = from.items.removeAt(index);
  int at = toIndex;
  if (identical(from, to) && toIndex > index) at--;
  at = at.clamp(0, to.items.length).toInt();
  to.items.insert(at, it);
  return at;
}

// ------------------------------------------------------------------ the page

class AdvancedSequencesPage extends StatefulWidget {
  const AdvancedSequencesPage(
      {super.key, this.propName = '', required this.brightness});

  /// The connected prop, used as the first row of a new show ('' for none).
  final String propName;

  /// Brightness given to patterns as they are added.
  final String brightness;

  @override
  State<AdvancedSequencesPage> createState() => _AdvancedSequencesPageState();
}

class _AdvancedSequencesPageState extends State<AdvancedSequencesPage>
    with SingleTickerProviderStateMixin {
  // Sizes on the time line
  static const double _rulerH = 42;
  double _rowH = 66; // less on a small screen, so three props and the song fit
  double _musicH = 58;
  bool _short = false; // a phone held sideways
  static const double _pad = 14; // space before 0:00 and after the end

  bool _ready = false;
  String _docs = '';
  String _showName = '';
  String _savedAs = ''; // the show as last saved or loaded, to spot changes

  final List<ShowProp> _props = [];
  int _lead = 0;
  int _selProp = -1, _selItem = -1;

  // Time line view
  final ScrollController _h = ScrollController();
  final ScrollController _v = ScrollController();
  final ScrollController _vLabels = ScrollController();
  final GlobalKey _lineKey = GlobalKey();
  double _pps = 12; // dots across for one second
  bool _fit = true; // keep the whole show in view until zoomed
  double _viewW = 0;

  // Dragging
  bool _changing = false; // a handle is being dragged
  int _handleFromMs = 0, _handlePrevMs = 0;
  double _handleX = 0;
  int _dragProp = -1, _dragItem = -1;
  int _dropProp = -1, _dropAt = -1;
  Offset _dragAt = Offset.zero, _dragGlobal = Offset.zero;
  Timer? _edgeTimer;

  // Two-finger zoom
  final Map<int, Offset> _fingers = {};
  double _pinchFrom = 0, _pinchPps = 0;

  // Playing
  late final Ticker _ticker = createTicker(_tick);
  final ValueNotifier<int> _now = ValueNotifier(0);
  final Stopwatch _watch = Stopwatch();
  int _playFrom = 0;
  bool _playing = false;

  // Music
  AudioPlayer? _player;
  String _musicFile = ''; // file name in the music folder, '' for none
  String _musicName = '';
  int _musicMs = 0;
  bool _musicOk = false; // the song opened, so it can be played
  List<double> _peaks = const []; // loudness 0 to 1, evenly spread over the song
  String _musicNote = '';
  int _musicLoad = 0; // goes up with each song, so a slow one can't replace it

  // ------------------------------------------------------------- start, stop

  @override
  void initState() {
    super.initState();
    // The phone's Back button: ask about unsaved changes before leaving.
    // Runs before the main page's own Back handler (higher zIndex).
    BackButtonInterceptor.add(_backPressed,
        zIndex: 10, name: 'advancedSequences');
    _v.addListener(_followLabels);
    _open();
  }

  @override
  void dispose() {
    BackButtonInterceptor.remove(_backPressed);
    _edgeTimer?.cancel();
    _ticker.dispose();
    _player?.dispose();
    _now.dispose();
    _h.dispose();
    _v.dispose();
    _vLabels.dispose();
    super.dispose();
  }

  void _followLabels() {
    if (_vLabels.hasClients) _vLabels.jumpTo(_v.offset);
  }

  bool _backPressed(bool stopDefaultButtonEvent, RouteInfo info) {
    if (stopDefaultButtonEvent) return false;
    if (ModalRoute.of(context)?.isCurrent ?? false) {
      _leave();
    } else {
      Navigator.of(context).pop(); // a question or the pattern picker is on top
    }
    return true;
  }

  Directory get _dir => Directory('$_docs/$advancedSequencesDirectory');
  Directory get _musicDir => Directory('${_dir.path}/music');
  File get _music => File('${_musicDir.path}/$_musicFile');

  Future<void> _open() async {
    _docs = (await getApplicationDocumentsDirectory()).path;
    await _musicDir.create(recursive: true);
    _tidyMusic();
    final prefs = await SharedPreferences.getInstance();
    final String last = prefs.getString(_lastShowKey) ?? '';
    final File f = File('${_dir.path}/$last.json');
    if (!mounted) return;
    if (last.isEmpty || !f.existsSync() || !_load(f)) _newShow();
    setState(() => _ready = true);
  }

  // ------------------------------------------------------------ save and load

  Map<String, dynamic> _toJson() => {
        'version': 1,
        'lead': _lead,
        'music': {'file': _musicFile, 'name': _musicName},
        'props': [
          for (final r in _props)
            {
              'name': r.name,
              'items': [for (final i in r.items) i.toJson()]
            }
        ],
      };

  bool get _unsaved => _ready && json.encode(_toJson()) != _savedAs;

  void _newShow() {
    _stopPlaying();
    _clearMusic();
    _props
      ..clear()
      ..add(ShowProp(widget.propName.isEmpty ? 'Prop 1' : widget.propName));
    _lead = 0;
    _selProp = _selItem = -1;
    _showName = '';
    _fit = true;
    _now.value = 0;
    _savedAs = json.encode(_toJson());
  }

  bool _load(File f) {
    try {
      final Map d = json.decode(f.readAsStringSync()) as Map;
      final List<ShowProp> props = [
        for (final r in d['props'] as List)
          ShowProp('${r['name']}',
              [for (final i in r['items'] as List) ShowItem.fromJson(i as List)])
      ];
      if (props.isEmpty) return false;
      _stopPlaying();
      _clearMusic();
      _props
        ..clear()
        ..addAll(props);
      _lead = ((d['lead'] as num?)?.toInt() ?? 0)
          .clamp(0, props.length - 1)
          .toInt();
      _selProp = _selItem = -1;
      _showName = p.basenameWithoutExtension(f.path);
      _musicFile = '${d['music']?['file'] ?? ''}';
      _musicName = '${d['music']?['name'] ?? ''}';
      _fit = true;
      _now.value = 0;
      _savedAs = json.encode(_toJson());
      if (_musicFile.isNotEmpty) _openMusic();
      return true;
    } catch (e) {
      print('Advanced sequences: could not read ${f.path}: $e');
      return false;
    }
  }

  List<File> _savedShows() {
    try {
      return _dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.json'))
          .toList()
        ..sort((a, b) => p
            .basename(a.path)
            .toLowerCase()
            .compareTo(p.basename(b.path).toLowerCase()));
    } catch (_) {
      return [];
    }
  }

  /// Removes this page's own copies of songs that no saved show uses.
  void _tidyMusic() {
    final Set<String> used = {if (_musicFile.isNotEmpty) _musicFile};
    try {
      for (final f in _savedShows()) {
        final Map d = json.decode(f.readAsStringSync()) as Map;
        used.add('${d['music']?['file'] ?? ''}');
      }
      for (final f in _musicDir.listSync().whereType<File>()) {
        final String n = p.basename(f.path);
        if (!used.contains(n) &&
            !(n.endsWith('.wave') &&
                used.contains(n.substring(0, n.length - 5)))) {
          f.deleteSync();
        }
      }
    } catch (e) {
      print('Advanced sequences: songs not tidied: $e'); // leave them all
    }
  }

  Future<bool> _save({bool askName = false}) async {
    String name = _showName;
    if (askName || name.isEmpty) {
      final String? n = await _askText('Save show', 'Show name', name);
      if (n == null || !mounted) return false;
      if (n != _showName && File('${_dir.path}/$n.json').existsSync()) {
        if (!await _askYes('Replace "$n"?',
            'There is already a show with this name.', 'Replace')) {
          return false;
        }
      }
      name = n;
    }
    try {
      final String text = json.encode(_toJson());
      File('${_dir.path}/$name.json').writeAsStringSync(text);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastShowKey, name);
      if (!mounted) return true;
      setState(() {
        _showName = name;
        _savedAs = text;
      });
      _say('Saved "$name"', seconds: 1);
      return true;
    } catch (e) {
      _say("Couldn't save the show: $e");
      return false;
    }
  }

  /// True when it's fine to drop the show on screen.
  Future<bool> _okToDrop() async {
    if (!_unsaved) return true;
    final String? a = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Save this show first?'),
        content: const Text("It has changes that aren't saved."),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(c).pop(),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.of(c).pop('drop'),
              child: const Text("Don't save")),
          TextButton(
              onPressed: () => Navigator.of(c).pop('save'),
              child: const Text('Save')),
        ],
      ),
    );
    if (a == 'drop') return true;
    if (a == 'save' && mounted) return _save();
    return false;
  }

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    final bool ok = await _okToDrop();
    _leaving = false;
    if (ok && mounted) Navigator.of(context).pop();
  }

  bool _leaving = false;

  Future<void> _loadSave() async {
    _stopPlaying();
    final Object? a = await showDialog<Object>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, again) {
        final files = _savedShows();
        return AlertDialog(
          title: const Text('Load / save'),
          content: SizedBox(
            width: 420,
            child: ListView(
              shrinkWrap: true,
              children: [
                Row(children: [
                  Expanded(
                      child: PrimaryButton(
                          icon: Icons.save_rounded,
                          label: 'Save',
                          onPressed: () => Navigator.of(c).pop('save'))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: SecondaryButton(
                          icon: Icons.save_as_rounded,
                          label: 'Save as',
                          onPressed: () => Navigator.of(c).pop('saveas'))),
                ]),
                const SizedBox(height: 10),
                SecondaryButton(
                    icon: Icons.add_rounded,
                    label: 'New show',
                    onPressed: () => Navigator.of(c).pop('new')),
                const SizedBox(height: 10),
                if (files.isEmpty) const HintText('No saved shows yet.'),
                for (final f in files)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.queue_music_rounded),
                    title: Text(p.basenameWithoutExtension(f.path)),
                    onTap: () => Navigator.of(c).pop(f),
                    trailing: IconButton(
                      tooltip: 'Delete',
                      icon: const Icon(Icons.delete_outline_rounded,
                          color: _endColour),
                      onPressed: () async {
                        final n = p.basenameWithoutExtension(f.path);
                        if (await _askYes('Delete "$n"?',
                            "This can't be undone.", 'Delete')) {
                          try {
                            f.deleteSync();
                          } catch (e) {
                            _say("Couldn't delete it: $e");
                          }
                          if (c.mounted) again(() {});
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(c).pop(),
                child: const Text('Close')),
          ],
        );
      }),
    );
    if (!mounted || a == null) return;
    if (a == 'save') {
      await _save();
    } else if (a == 'saveas') {
      await _save(askName: true);
    } else if (await _okToDrop() && mounted) {
      if (a == 'new') {
        setState(_newShow);
      } else if (a is File) {
        bool ok = false;
        setState(() => ok = _load(a));
        if (ok) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_lastShowKey, _showName);
        } else {
          _say("That show couldn't be read.");
        }
      }
    }
  }

  // -------------------------------------------------------------- questions

  void _say(String text, {int seconds = 4}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(text), duration: Duration(seconds: seconds)));
  }

  Future<bool> _askYes(String title, String text, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(c).pop(false),
                child: const Text('Cancel')),
            TextButton(
                onPressed: () => Navigator.of(c).pop(true), child: Text(yes)),
          ],
        ),
      ) ??
      false;

  Future<String?> _askText(String title, String hint, String now,
      {List<String> offers = const [], bool number = false}) async {
    final String? s = await showDialog<String>(
      context: context,
      builder: (_) => _TextQuestion(
          title: title, hint: hint, now: now, offers: offers, number: number),
    );
    return s;
  }

  Future<String?> _askChoice(String title, List<String> values, String now) =>
      showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final v in values)
                  choiceChip(
                      label: v,
                      selected: v == now,
                      onTap: () => Navigator.of(c).pop(v)),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(c).pop(),
                child: const Text('Cancel')),
          ],
        ),
      );

  // ------------------------------------------------------------------- props

  /// Props the app has seen over Bluetooth, for the name question.
  List<String> _seenProps() {
    final Set<String> names = {if (widget.propName.isNotEmpty) widget.propName};
    try {
      for (final r in FlutterBluePlus.lastScanResults) {
        if (!isPixelProp(r)) continue;
        final String n = r.device.platformName.isNotEmpty
            ? r.device.platformName
            : r.device.advName;
        if (n.isNotEmpty) names.add(n);
      }
    } catch (_) {}
    names.removeAll(_props.map((r) => r.name));
    return names.toList();
  }

  Future<void> _addProp() async {
    final String? n = await _askText('Add a prop', "The prop's Bluetooth name",
        '',
        offers: _seenProps());
    if (n == null || !mounted) return;
    if (_props.any((r) => r.name == n)) {
      _say('"$n" is already in this show.');
      return;
    }
    setState(() => _props.add(ShowProp(n)));
  }

  Future<void> _propMenu(int i) async {
    final ShowProp r = _props[i];
    final String? a = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(r.name),
        children: [
          SimpleDialogOption(
              onPressed: () => Navigator.of(c).pop('rename'),
              child: const Text('Change the name')),
          if (i != _lead)
            SimpleDialogOption(
                onPressed: () => Navigator.of(c).pop('lead'),
                child: const Text('Make this the lead prop')),
          if (_props.length > 1)
            SimpleDialogOption(
                onPressed: () => Navigator.of(c).pop('remove'),
                child: const Text('Remove from the show',
                    style: TextStyle(color: _endColour))),
        ],
      ),
    );
    if (a == null || !mounted) return;
    if (a == 'rename') {
      final String? n = await _askText(
          'Change the name', "The prop's Bluetooth name", r.name,
          offers: _seenProps());
      if (n == null || n == r.name || !mounted) return;
      if (_props.any((x) => x.name == n)) {
        _say('"$n" is already in this show.');
        return;
      }
      setState(() => r.name = n);
    } else if (a == 'lead') {
      setState(() => _lead = i);
    } else if (a == 'remove') {
      if (r.items.isNotEmpty &&
          !await _askYes('Remove "${r.name}"?',
              'Its row of patterns goes too.', 'Remove')) {
        return;
      }
      if (!mounted) return;
      setState(() {
        final ShowProp leader = _props[_lead];
        _props.removeAt(i);
        _lead = math.max(0, _props.indexOf(leader));
        _selProp = _selItem = -1;
      });
    }
  }

  // ---------------------------------------------------------------- patterns

  Future<void> _add(int i) async {
    final ShowProp r = _props[i];
    final String? a = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text('Add to ${r.name}'),
        children: [
          SimpleDialogOption(
              onPressed: () => Navigator.of(c).pop('patterns'),
              child: const Text('Patterns')),
          SimpleDialogOption(
              onPressed: () => Navigator.of(c).pop('dark'),
              child: const Text('A gap with no light')),
        ],
      ),
    );
    if (a == null || !mounted) return;
    final List<ShowItem> add = [];
    if (a == 'dark') {
      add.add(ShowItem(_noLightName, _noLightPath, 5000, widget.brightness,
          Constants.defaultspeed));
    } else {
      _stopPlaying();
      final List<File>? picked =
          await pickPatternFiles(context, title: 'Add to ${r.name}');
      if (picked == null || picked.isEmpty || !mounted) return;
      final String base = '$_docs/${Constants.PATTERN_DIRECTORY}/';
      for (final f in picked) {
        // The same form as the Sequences page
        final String rel = f.path.startsWith(base)
            ? f.path.substring(base.length)
            : f.path.startsWith('$_docs/')
                ? f.path.substring(_docs.length + 1)
                : p.basename(f.path);
        add.add(ShowItem(p.basenameWithoutExtension(f.path), rel, 10000,
            widget.brightness, Constants.defaultspeed));
      }
    }
    setState(() {
      r.items.addAll(add);
      _selProp = _props.indexOf(r);
      _selItem = r.items.length - 1;
    });
  }

  ShowItem? get _sel => _selProp >= 0 &&
          _selProp < _props.length &&
          _selItem >= 0 &&
          _selItem < _props[_selProp].items.length
      ? _props[_selProp].items[_selItem]
      : null;

  Future<void> _askLength() async {
    final ShowItem? it = _sel;
    if (it == null) return;
    final String? s = await _askText(
        'How long, in seconds?', 'For example 10 or 1.5', secondsText(it.ms),
        number: true);
    if (s == null || !mounted) return;
    setState(() => it.ms = (double.parse(s) * 1000)
        .round()
        .clamp(ShowItem.minMs, ShowItem.maxMs)
        .toInt());
  }

  File? _fileOf(ShowItem it) {
    for (final path in [
      '$_docs/${Constants.PATTERN_DIRECTORY}/${it.path}',
      '$_docs/${it.path}'
    ]) {
      final f = File(path);
      if (f.existsSync()) return f;
    }
    return null;
  }

  // ------------------------------------------------------------------- times

  int get _propsEndMs => _props.fold(0, (m, r) => math.max(m, r.lengthMs));
  int get _endMs => math.max(_propsEndMs, _musicMs);

  double _x(num ms) => _pad + ms / 1000 * _pps;
  int _msAt(double x) => math.max(0, ((x - _pad) / _pps * 1000).round());

  void _fitNow() {
    if (!_fit || _changing || _dragProp >= 0 || _viewW <= 0) return;
    final double secs = math.max(20, _endMs / 1000);
    _pps = ((_viewW - 2 * _pad - 20) / secs).clamp(0.5, 200).toDouble();
  }

  void _zoomTo(double pps, {double? atX}) {
    final double was = _pps;
    final double at = atX ?? _viewW / 2;
    final double off = _h.hasClients ? _h.offset : 0;
    final double secs = (off + at - _pad) / was;
    setState(() {
      _fit = false;
      _pps = pps.clamp(0.5, 200).toDouble();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_h.hasClients) return;
      _h.jumpTo((secs * _pps + _pad - at)
          .clamp(0, _h.position.maxScrollExtent)
          .toDouble());
    });
  }

  /// Rounds a time being dragged. It sticks to where patterns change on the
  /// other props, the white line and the end of the song.
  int _snap(int ms, int prop) {
    final double near = 8 / _pps * 1000;
    int? best;
    void look(int t) {
      if ((t - ms).abs() <= near &&
          (best == null || (t - ms).abs() < (best! - ms).abs())) {
        best = t;
      }
    }

    for (int i = 0; i < _props.length; i++) {
      if (i == prop) continue;
      int t = 0;
      for (final it in _props[i].items) {
        t += it.ms;
        look(t);
      }
    }
    look(_now.value);
    if (_musicMs > 0) look(_musicMs);
    if (best != null) return best!;
    final int step = _pps >= 40
        ? 100
        : _pps >= 12
            ? 500
            : 1000;
    return (ms / step).round() * step;
  }

  void _handleStart(DragStartDetails d, bool left) {
    final it = _sel;
    if (it == null) return;
    _handleX = d.globalPosition.dx;
    _handleFromMs = it.ms;
    _handlePrevMs = left ? _props[_selProp].items[_selItem - 1].ms : 0;
    setState(() => _changing = true);
  }

  void _handleMove(DragUpdateDetails d, bool left) {
    final it = _sel;
    if (it == null || !_changing) return;
    final ShowProp r = _props[_selProp];
    final int by =
        ((d.globalPosition.dx - _handleX) / _pps * 1000).round();
    setState(() {
      if (left) {
        // Starts sooner or later: the time comes from the pattern before it
        final prev = r.items[_selItem - 1];
        final int both = _handleFromMs + _handlePrevMs;
        final int from = r.startOf(_selItem - 1);
        prev.ms = (_snap(from + _handlePrevMs + by, _selProp) - from)
            .clamp(ShowItem.minMs, both - ShowItem.minMs)
            .toInt();
        it.ms = both - prev.ms;
      } else {
        final int from = r.startOf(_selItem);
        it.ms = (_snap(from + _handleFromMs + by, _selProp) - from)
            .clamp(ShowItem.minMs, ShowItem.maxMs)
            .toInt();
      }
    });
  }

  void _handleEnd() => setState(() => _changing = false);

  // ------------------------------------------------------ moving a pattern

  void _dragStart(int prop, int item, Offset global) {
    HapticFeedback.mediumImpact();
    _dragProp = prop;
    _dragItem = item;
    _selProp = _selItem = -1;
    _dragTo(global);
    _edgeTimer?.cancel();
    _edgeTimer =
        Timer.periodic(const Duration(milliseconds: 30), (_) => _edgeScroll());
  }

  void _dragTo(Offset global) {
    final box = _lineKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || _dragProp < 0) return;
    _dragGlobal = global;
    final Offset at = box.globalToLocal(global);
    final double y = at.dy - _rulerH + (_v.hasClients ? _v.offset : 0);
    setState(() {
      _dragAt = at;
      _dropProp = (y / _rowH).floor().clamp(0, _props.length - 1).toInt();
      _dropAt = dropIndex(_props[_dropProp], _msAt(at.dx));
    });
  }

  void _dragEnd() {
    _edgeTimer?.cancel();
    if (_dragProp < 0) return;
    setState(() {
      final int at = moveItem(
          _props[_dragProp], _dragItem, _props[_dropProp], _dropAt);
      _selProp = _dropProp;
      _selItem = at;
      _dragProp = _dragItem = _dropProp = _dropAt = -1;
    });
  }

  /// Near the left or right edge while moving a pattern: scroll that way.
  void _edgeScroll() {
    if (!mounted || _dragProp < 0 || !_h.hasClients) return;
    final double x = _dragAt.dx - _h.offset;
    final double by = x < 40
        ? -10
        : x > _viewW - 40
            ? 10
            : 0;
    if (by == 0) return;
    final double to =
        (_h.offset + by).clamp(0, _h.position.maxScrollExtent).toDouble();
    if (to == _h.offset) return;
    _h.jumpTo(to);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _dragTo(_dragGlobal);
    });
  }

  // ------------------------------------------------------------------ playing

  void _seek(int ms) {
    final int to = ms.clamp(0, math.max(_endMs, 0)).toInt();
    _now.value = to;
    if (_playing) _startFrom(to);
  }

  void _startFrom(int ms) {
    _playFrom = ms;
    _watch
      ..reset()
      ..start();
    final AudioPlayer? a = _player;
    if (a != null && _musicOk) {
      if (ms < _musicMs) {
        a.seek(Duration(milliseconds: ms)).then((_) {
          if (_playing && mounted) return a.play();
        }).catchError((Object e) {
          print('Advanced sequences: song not played: $e');
        });
      } else {
        a.pause().catchError((_) {});
      }
    }
  }

  void _playPause() {
    if (_playing) {
      setState(_stopPlaying);
      return;
    }
    if (_endMs == 0) {
      _say('Add a pattern or a song first.');
      return;
    }
    setState(() => _playing = true);
    if (_now.value >= _endMs) _now.value = 0;
    _startFrom(_now.value);
    if (!_ticker.isActive) _ticker.start();
  }

  void _stopPlaying() {
    _playing = false;
    _watch.stop();
    if (_ticker.isActive) _ticker.stop();
    _player?.pause().catchError((_) {});
  }

  void _tick(Duration _) {
    int t = _playFrom + _watch.elapsedMilliseconds;
    final AudioPlayer? a = _player;
    // The song keeps the time while it plays, so the line stays on the music
    if (a != null &&
        _musicOk &&
        a.playing &&
        a.processingState == ProcessingState.ready) {
      t = a.position.inMilliseconds;
      _playFrom = t;
      _watch.reset();
    }
    if (t >= _endMs) {
      _now.value = _endMs;
      setState(_stopPlaying);
      return;
    }
    _now.value = t;
    // Keep the line in view
    if (_h.hasClients && _dragProp < 0 && !_changing && _fingers.isEmpty) {
      final double x = _x(t) - _h.offset;
      if (x > _viewW - 30 || x < 0) {
        _h.jumpTo((_x(t) - 60).clamp(0, _h.position.maxScrollExtent).toDouble());
      }
    }
  }

  // -------------------------------------------------------------------- music

  void _clearMusic() {
    _musicLoad++;
    _player?.stop().catchError((_) {});
    _musicFile = _musicName = _musicNote = '';
    _musicMs = 0;
    _musicOk = false;
    _peaks = const [];
  }

  Future<void> _musicMenu() async {
    if (_musicFile.isEmpty) return _pickMusic();
    final String? a = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(_musicName, maxLines: 2, overflow: TextOverflow.ellipsis),
        children: [
          SimpleDialogOption(
              onPressed: () => Navigator.of(c).pop('change'),
              child: const Text('Choose another song')),
          SimpleDialogOption(
              onPressed: () => Navigator.of(c).pop('remove'),
              child: const Text('Remove the song',
                  style: TextStyle(color: _endColour))),
        ],
      ),
    );
    if (!mounted) return;
    if (a == 'change') await _pickMusic();
    if (a == 'remove') {
      setState(() {
        _stopPlaying();
        _clearMusic();
        _now.value = math.min(_now.value, _endMs);
      });
    }
  }

  Future<void> _pickMusic() async {
    setState(_stopPlaying);
    try {
      final FilePickerResult? got = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: const [
            'mp3', 'm4a', 'aac', 'wav', 'ogg', 'flac' //
          ]);
      final String? path = got?.files.single.path;
      if (path == null || !mounted) return;
      // The picker's copy can be cleared by the phone, so keep our own
      final String name = p.basename(path);
      final String ext = p.extension(name).toLowerCase();
      final String file = 'song_${DateTime.now().millisecondsSinceEpoch}$ext';
      await File(path).copy('${_musicDir.path}/$file');
      if (!mounted) return;
      setState(() {
        _clearMusic();
        _musicFile = file;
        _musicName = name;
      });
      await _openMusic();
    } catch (e) {
      _say("Couldn't open that song: $e");
    }
  }

  Future<void> _openMusic() async {
    final int load = ++_musicLoad;
    final File song = _music;
    if (!song.existsSync()) {
      _musicNote = 'The song is missing. Tap to choose it again.';
      return;
    }
    _musicNote = 'Drawing the song…';
    try {
      final AudioPlayer a = _player ??= AudioPlayer();
      final Duration? d = await a.setFilePath(song.path);
      if (!mounted || load != _musicLoad) return;
      setState(() {
        _musicOk = true;
        _musicMs = d?.inMilliseconds ?? 0;
      });
    } catch (e) {
      print('Advanced sequences: song not opened: $e');
    }
    if (!mounted || load != _musicLoad) return;
    Waveform? w;
    try {
      w = await _waveformOf(song);
    } catch (e) {
      print('Advanced sequences: song not drawn: $e');
    }
    if (!mounted || load != _musicLoad) return;
    setState(() {
      if (w != null && w.length > 0) {
        _peaks = _peaksOf(w);
        if (_musicMs == 0) _musicMs = w.duration.inMilliseconds;
      }
      _musicNote = !_musicOk
          ? "This phone can't play this song. Tap to choose another."
          : _peaks.isEmpty
              ? "The song plays, but its picture couldn't be drawn."
              : '';
    });
  }

  Future<Waveform?> _waveformOf(File song) async {
    final File out = File('${song.path}.wave');
    if (out.existsSync() && out.lengthSync() > 20) {
      return JustWaveform.parse(out);
    }
    final WaveformProgress done = await JustWaveform.extract(
            audioInFile: song,
            waveOutFile: out,
            zoom: const WaveformZoom.pixelsPerSecond(20))
        .firstWhere((x) => x.waveform != null)
        .timeout(const Duration(minutes: 2));
    return done.waveform;
  }

  static List<double> _peaksOf(Waveform w) {
    final int n = math.min(w.length, w.data.length ~/ 2);
    final List<double> out = List.filled(n, 0);
    double top = 1;
    for (int i = 0; i < n; i++) {
      final double v =
          math.max(w.getPixelMin(i).abs(), w.getPixelMax(i).abs()).toDouble();
      out[i] = v;
      if (v > top) top = v;
    }
    for (int i = 0; i < n; i++) {
      out[i] /= top;
    }
    return out;
  }

  // ------------------------------------------------------------------ drawing

  @override
  Widget build(BuildContext context) {
    final bool wide = MediaQuery.sizeOf(context).width >= 620;
    _short = MediaQuery.sizeOf(context).height < 420;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: _short ? 44 : 50,
          titleSpacing: 0,
          title: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.15,
            child: wide
                ? Row(children: [
                    Text('Advanced sequences',
                        style: heading(size: 18, colour: AppColors.text)),
                    const SizedBox(width: 12),
                    Expanded(child: _nameLine()),
                  ])
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Advanced sequences',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: heading(size: 16, colour: AppColors.text)),
                      _nameLine(),
                    ],
                  ),
          ),
          actions: wide
              ? [
                  _barButton('Load / Save', _ready ? _loadSave : null),
                  const SizedBox(width: 8),
                  _barButton('Send to props', _ready ? _send : null,
                      main: true),
                  const SizedBox(width: 12),
                ]
              : [
                  IconButton(
                      tooltip: 'Load / Save',
                      icon: const Icon(Icons.folder_open_rounded),
                      onPressed: _ready ? _loadSave : null),
                  IconButton(
                      tooltip: 'Send to props',
                      icon: const Icon(Icons.send_rounded),
                      onPressed: _ready ? _send : null),
                ],
        ),
        body: SafeArea(
          child: !_ready
              ? const Center(child: CircularProgressIndicator())
              : MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.15,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _timeline(wide ? 136 : 108)),
                      _bottom(wide),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _nameLine() => Text(
      '${_showName.isEmpty ? 'New show' : _showName}'
      '${_unsaved ? ' (not saved)' : ''} · '
      '${_props.length} ${_props.length == 1 ? 'prop' : 'props'}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(color: AppColors.subtitleText, fontSize: 12.5));

  Widget _barButton(String label, VoidCallback? onTap, {bool main = false}) =>
      Center(
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            backgroundColor: main ? AppColors.orange : AppColors.surfaceRaised,
            foregroundColor: main ? AppColors.onAccent : AppColors.orange,
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 13),
            textStyle: heading(size: 13),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: Text(label),
        ),
      );

  void _send() {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Not ready yet'),
        content: const Text(
            'Sending a show to several props needs new prop firmware, which '
            "hasn't been written yet. You can build, play and save shows here "
            'in the meantime.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(c).pop(), child: const Text('OK')),
        ],
      ),
    );
  }

  // The names on the left, and the time line that scrolls beside them.
  Widget _timeline(double labelW) => LayoutBuilder(builder: (context, box) {
        final double room = box.maxHeight - _rulerH;
        _musicH = room < 260 ? 46 : 58;
        _rowH = ((room - _musicH) / math.max(3, _props.length))
            .clamp(46, 66)
            .toDouble();
        return _timelineRow(labelW);
      });

  Widget _timelineRow(double labelW) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: labelW,
          decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(right: BorderSide(color: AppColors.border))),
          child: Column(children: [
            Container(
              height: _rulerH,
              decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.border))),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _zoomButton(Icons.remove_rounded, 'Zoom out',
                      () => _zoomTo(_pps / 1.5)),
                  _zoomButton(Icons.fit_screen_rounded, 'Show it all',
                      () => setState(() => _fit = true)),
                  _zoomButton(Icons.add_rounded, 'Zoom in',
                      () => _zoomTo(_pps * 1.5)),
                ],
              ),
            ),
            Expanded(
              child: GestureDetector(
                onVerticalDragUpdate: (d) {
                  if (_v.hasClients) {
                    _v.jumpTo((_v.offset - d.delta.dy)
                        .clamp(0, _v.position.maxScrollExtent)
                        .toDouble());
                  }
                },
                child: SingleChildScrollView(
                  controller: _vLabels,
                  physics: const NeverScrollableScrollPhysics(),
                  child: Column(children: [
                    for (int i = 0; i < _props.length; i++) _label(i),
                  ]),
                ),
              ),
            ),
            _musicLabel(),
          ]),
        ),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            _viewW = box.maxWidth;
            _fitNow();
            final double w = math.max(
                box.maxWidth,
                _x(_endMs) +
                    (_changing || _dragProp >= 0 ? box.maxWidth / 2 : _pad + 20));
            return Listener(
              onPointerDown: (e) {
                _fingers[e.pointer] = e.localPosition;
                if (_fingers.length == 2) {
                  final f = _fingers.values.toList();
                  _pinchFrom = math.max(20, (f[0].dx - f[1].dx).abs());
                  _pinchPps = _pps;
                  setState(() {}); // stop scrolling while zooming
                }
              },
              onPointerMove: (e) {
                if (!_fingers.containsKey(e.pointer)) return;
                _fingers[e.pointer] = e.localPosition;
                if (_fingers.length == 2 && _dragProp < 0 && !_changing) {
                  final f = _fingers.values.toList();
                  final double apart = (f[0].dx - f[1].dx).abs();
                  _zoomTo(_pinchPps * math.max(20, apart) / _pinchFrom,
                      atX: (f[0].dx + f[1].dx) / 2);
                }
              },
              onPointerUp: _fingerUp,
              onPointerCancel: _fingerUp,
              child: SingleChildScrollView(
                controller: _h,
                scrollDirection: Axis.horizontal,
                physics: _fingers.length > 1
                    ? const NeverScrollableScrollPhysics()
                    : const ClampingScrollPhysics(),
                child: SizedBox(
                  key: _lineKey,
                  width: w,
                  height: box.maxHeight,
                  child: Stack(clipBehavior: Clip.hardEdge, children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ruler(),
                        Expanded(
                          child: SingleChildScrollView(
                            controller: _v,
                            physics: const ClampingScrollPhysics(),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (int i = 0; i < _props.length; i++)
                                    _row(i),
                                ]),
                          ),
                        ),
                        _musicRow(),
                      ],
                    ),
                    ..._lines(),
                    if (_dragProp >= 0) _lifted(),
                  ]),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  void _fingerUp(PointerEvent e) {
    final bool two = _fingers.length == 2;
    _fingers.remove(e.pointer);
    if (two && mounted) setState(() {});
  }

  Widget _zoomButton(IconData icon, String tip, VoidCallback onTap) => Tooltip(
        message: tip,
        child: InkResponse(
          onTap: onTap,
          radius: 20,
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Icon(icon, size: 19, color: AppColors.mutedText),
          ),
        ),
      );

  Widget _plus(IconData icon, String tip, VoidCallback onTap) => Tooltip(
        message: tip,
        child: Material(
          color: AppColors.orangeLight,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: SizedBox(
                width: 34,
                height: 36,
                child: Icon(icon, size: 21, color: AppColors.orange)),
          ),
        ),
      );

  Widget _label(int i) {
    final bool lead = i == _lead;
    return Container(
      height: _rowH,
      padding: const EdgeInsets.only(right: 7),
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.border))),
      child: Row(children: [
        Expanded(
          child: InkWell(
            onTap: () => _propMenu(i),
            child: Padding(
              padding: const EdgeInsets.only(left: 10, right: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_props[i].name,
                      maxLines: _rowH < 60 ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: heading(size: 14, colour: AppColors.text)
                          .copyWith(height: 1.1)),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(children: [
                      if (lead)
                        const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child: Text('Lead',
                              style: TextStyle(
                                  color: AppColors.orange, fontSize: 11)),
                        ),
                      const Icon(Icons.edit_rounded,
                          size: 13, color: AppColors.mutedText),
                    ]),
                  ),
                ],
              ),
            ),
          ),
        ),
        _plus(Icons.add_rounded, 'Add patterns', () => _add(i)),
      ]),
    );
  }

  Widget _musicLabel() => Container(
        height: _musicH,
        padding: const EdgeInsets.only(left: 10, right: 7),
        decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.border))),
        child: Row(children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Music', style: heading(size: 14, colour: AppColors.text)),
                if (_musicName.isNotEmpty)
                  Text(_musicName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.mutedText, fontSize: 11)),
              ],
            ),
          ),
          _plus(Icons.music_note_rounded,
              _musicFile.isEmpty ? 'Add a song' : 'Song', _musicMenu),
        ]),
      );

  Widget _ruler() => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => _seek(_msAt(d.localPosition.dx)),
        child: Container(
          height: _rulerH,
          decoration: const BoxDecoration(
              color: Color(0xFF10141A),
              border: Border(bottom: BorderSide(color: AppColors.border))),
          child: CustomPaint(
              painter: _RulerPainter(
                  pps: _pps,
                  pad: _pad,
                  style: (Theme.of(context).textTheme.bodySmall ??
                          const TextStyle())
                      .copyWith(color: AppColors.text, fontSize: 11)),
              size: Size.infinite),
        ),
      );

  Widget _row(int i) {
    final ShowProp r = _props[i];
    final List<Widget> kids = [];
    int t = 0;
    for (int j = 0; j < r.items.length; j++) {
      final ShowItem it = r.items[j];
      final int index = j;
      kids.add(Positioned(
        key: ObjectKey(it),
        left: _x(t),
        top: _rowH < 56 ? 3 : 6,
        width: math.max(3, it.ms / 1000 * _pps - 2),
        height: _rowH - (_rowH < 56 ? 7 : 13),
        child: GestureDetector(
          onTap: () => setState(() {
            final bool same = _selProp == i && _selItem == index;
            _selProp = same ? -1 : i;
            _selItem = same ? -1 : index;
          }),
          onLongPressStart: (d) => _dragStart(i, index, d.globalPosition),
          onLongPressMoveUpdate: (d) => _dragTo(d.globalPosition),
          onLongPressEnd: (_) => _dragEnd(),
          child: Opacity(
            opacity: _dragProp == i && _dragItem == j ? 0.3 : 1,
            child: _block(it, selected: _selProp == i && _selItem == j),
          ),
        ),
      ));
      t += it.ms;
    }
    if (_selProp == i && _sel != null) {
      final int from = r.startOf(_selItem);
      if (_selItem > 0) kids.add(_handle(_x(from) - 1, true));
      kids.add(_handle(_x(from + _sel!.ms) - 1, false));
    }
    if (_dropProp == i && _dragProp >= 0) {
      kids.add(Positioned(
        left: _x(r.startOf(_dropAt)) - 2.5,
        top: 2,
        bottom: 3,
        width: 3,
        child: const DecoratedBox(
            decoration: BoxDecoration(
                color: AppColors.orange,
                borderRadius: BorderRadius.all(Radius.circular(2)))),
      ));
    }
    return Container(
      height: _rowH,
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.border))),
      child: r.items.isEmpty && _dragProp < 0
          ? Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: _pad + 6),
                child: Text('Tap + to add patterns for ${r.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.mutedText, fontSize: 12.5)),
              ),
            )
          : Stack(children: kids),
    );
  }

  Widget _handle(double x, bool left) => Positioned(
        left: x - 16,
        top: 0,
        bottom: 0,
        width: 32,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) => _handleStart(d, left),
          onHorizontalDragUpdate: (d) => _handleMove(d, left),
          onHorizontalDragEnd: (_) => _handleEnd(),
          onHorizontalDragCancel: () {
            if (_changing) _handleEnd();
          },
          child: Center(
            child: Container(
              width: 11,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.cyan,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.background, width: 2),
              ),
            ),
          ),
        ),
      );

  Widget _block(ShowItem it, {bool selected = false, bool lifted = false}) {
    final File? f = it.noLight ? null : _fileOf(it);
    final Color edge = lifted
        ? AppColors.orange
        : selected
            ? AppColors.cyan
            : AppColors.track;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: selected
            ? AppColors.cyanDim
            : it.noLight
                ? const Color(0xFF10141A)
                : AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(6),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: edge, width: selected || lifted ? 2 : 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: it.noLight
              ? const CustomPaint(painter: _DarkPainter())
              : ColoredBox(
                  color: Colors.black,
                  child: f == null
                      ? const Icon(Icons.image_not_supported_outlined,
                          size: 16, color: AppColors.mutedText)
                      : _PatternStrip(f),
                ),
        ),
        SizedBox(
          height: _rowH < 56 ? 16 : 19,
          child: LayoutBuilder(
            builder: (_, b) => b.maxWidth < 26
                ? const SizedBox()
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Row(children: [
                      Expanded(
                        child: b.maxWidth < 62
                            ? const SizedBox()
                            : Text(it.label,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 10.5,
                                    color: it.noLight
                                        ? AppColors.mutedText
                                        : AppColors.text)),
                      ),
                      Flexible(
                        flex: 0,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: b.maxWidth - 10),
                          child: Text('${secondsText(it.ms)}s',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.clip,
                              style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.subtitleText)),
                        ),
                      ),
                    ]),
                  ),
          ),
        ),
      ]),
    );
  }

  Widget _musicRow() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _musicFile.isEmpty || !_musicOk ? _musicMenu : null,
      child: Container(
        height: _musicH,
        decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.border))),
        child: Stack(children: [
          if (_musicMs > 0)
            Positioned(
              left: _x(0),
              top: 4,
              width: math.max(2, _musicMs / 1000 * _pps),
              height: _musicH - 9,
              child: Container(
                decoration: BoxDecoration(
                    color: const Color(0xFF17132A),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFF4B3C74))),
                child: CustomPaint(painter: _WavePainter(_peaks)),
              ),
            ),
          if (_musicFile.isEmpty || _musicNote.isNotEmpty)
            Positioned(
              left: _pad + 6,
              top: 0,
              bottom: 0,
              width: math.max(0, _viewW - _pad - 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                    _musicFile.isEmpty
                        ? 'Tap to add a song from your phone'
                        : _musicNote,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.mutedText, fontSize: 12.5)),
              ),
            ),
        ]),
      ),
    );
  }

  /// Start, end and playing lines, plus guides at the picked pattern's edges.
  List<Widget> _lines() {
    Widget line(double x, Color c, {double w = 2, double top = 0}) =>
        Positioned(
            left: x - w / 2,
            top: top,
            bottom: 0,
            width: w,
            child: IgnorePointer(child: ColoredBox(color: c)));
    Widget flag(double? left, double? right, String a, int ms, Color c) =>
        Positioned(
          left: left,
          right: right,
          top: 2,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                  color: c, borderRadius: BorderRadius.circular(3)),
              child: Text('$a ${clockText(ms)}',
                  style: const TextStyle(
                      color: AppColors.onAccent,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600)),
            ),
          ),
        );
    final ShowItem? s = _sel;
    final int from = s == null ? 0 : _props[_selProp].startOf(_selItem);
    final Color guide = AppColors.cyan.withValues(alpha: 0.45);
    return [
      if (s != null) line(_x(from) - 1, guide, w: 1, top: _rulerH),
      if (s != null) line(_x(from + s.ms) - 1, guide, w: 1, top: _rulerH),
      line(_x(0) - 2, _startColour),
      flag(_x(0), null, 'START', 0, _startColour),
      if (_endMs > 0) line(_x(_endMs), _endColour),
      if (_endMs > 0)
        _x(_endMs) > 170 // on the left of the line, unless START is there
            ? Positioned(
                left: 0,
                width: _x(_endMs),
                top: 0,
                height: _rulerH,
                child: Stack(children: [
                  flag(null, 0, 'END', _endMs, _endColour),
                ]))
            : flag(_x(_endMs) + 2, null, 'END', _endMs, _endColour),
      Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
                painter: _NowPainter(_now, (ms) => _x(ms), _rulerH)),
          ),
        ),
      ),
    ];
  }

  /// The pattern being moved, under the finger.
  Widget _lifted() {
    final ShowItem it = _props[_dragProp].items[_dragItem];
    final double w =
        (it.ms / 1000 * _pps - 2).clamp(60, 150).toDouble();
    return Positioned(
      left: _dragAt.dx - w / 2,
      top: _dragAt.dy - 58,
      width: w,
      height: _rowH - (_rowH < 56 ? 7 : 13),
      child: IgnorePointer(
        child: Transform.rotate(
          angle: -0.05,
          child: DecoratedBox(
            decoration: const BoxDecoration(boxShadow: [
              BoxShadow(color: Colors.black87, blurRadius: 16, spreadRadius: 2)
            ]),
            child: _block(it, lifted: true),
          ),
        ),
      ),
    );
  }

  // Play button, the picked pattern's details, and the add buttons.
  Widget _bottom(bool wide) {
    final Widget play = Row(mainAxisSize: MainAxisSize.min, children: [
      Tooltip(
        message: _playing ? 'Pause' : 'Play',
        child: Material(
          color: AppColors.orange,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _playPause,
            child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(
                    _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 32,
                    color: AppColors.onAccent)),
          ),
        ),
      ),
      IconButton(
          tooltip: 'Back to the start',
          icon: const Icon(Icons.skip_previous_rounded,
              color: AppColors.orange),
          onPressed: () => _seek(0)),
      SizedBox(
        width: 64,
        child: ValueListenableBuilder<int>(
          valueListenable: _now,
          builder: (_, ms, __) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(clockText(ms ~/ 1000 * 1000),
                  maxLines: 1,
                  softWrap: false,
                  style: heading(size: 18, colour: AppColors.text)),
              Text('of ${clockText(_endMs)}',
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                      color: AppColors.mutedText, fontSize: 11)),
            ],
          ),
        ),
      ),
    ]);
    final Widget adds = _barButton('+ Prop', _addProp);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: _short ? 3 : 8),
      decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border))),
      child: wide
          ? Row(children: [
              play,
              const SizedBox(width: 8),
              Expanded(child: _details()),
              const SizedBox(width: 10),
              adds,
            ])
          : Column(mainAxisSize: MainAxisSize.min, children: [
              _details(),
              const SizedBox(height: 8),
              Row(children: [play, const Spacer(), adds]),
            ]),
    );
  }

  Widget _details() {
    final ShowItem? it = _sel;
    if (it == null) {
      return SizedBox(
        height: _short ? 58 : 62,
        width: double.infinity,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
              _dragProp >= 0
                  ? 'Let go at the orange line to drop it there.'
                  : 'Tap a pattern to change it. Hold it, then drag, to move it.',
              style: const TextStyle(
                  color: AppColors.mutedText, fontSize: 12.5)),
        ),
      );
    }
    final ShowProp r = _props[_selProp];
    final int from = r.startOf(_selItem);
    Widget value(String label, String v, [VoidCallback? onTap]) => InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        color: AppColors.mutedText, fontSize: 10.5)),
                Text(v,
                    style: TextStyle(
                        color: onTap == null ? AppColors.text : AppColors.orange,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        );
    return Container(
      height: _short ? 58 : 62,
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(3, _short ? 2 : 4, 3, _short ? 0 : 2),
      decoration: BoxDecoration(
          color: AppColors.cyanDim.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: AppColors.cyan)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 7),
            child: Text('${r.name} · ${it.label}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: heading(size: 12, colour: AppColors.cyan)
                    .copyWith(height: 1.1)),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                value('Start', clockText(from)),
                value('Length', '${secondsText(it.ms)} s', _askLength),
                value('End', clockText(from + it.ms)),
                if (!it.noLight) ...[
                  value('Brightness', it.bright, () async {
                    final String? v = await _askChoice('Brightness', [
                      for (int b = 1; b <= Constants.maxBrightness(); b++) '$b'
                    ], it.bright);
                    if (v != null && mounted) setState(() => it.bright = v);
                  }),
                  value('Speed', it.speed, () async {
                    final String? v = await _askChoice(
                        'Speed',
                        [
                          '1%',
                          for (int s = 5; s <= 100; s += 5) '$s%',
                        ],
                        it.speed);
                    if (v != null && mounted) setState(() => it.speed = v);
                  }),
                ],
                IconButton(
                    tooltip: 'Copy',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.copy_rounded,
                        size: 19, color: AppColors.orange),
                    onPressed: () => setState(() {
                          r.items.insert(_selItem + 1, it.copy());
                          _selItem++;
                        })),
                IconButton(
                    tooltip: 'Remove',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.delete_outline_rounded,
                        size: 20, color: _endColour),
                    onPressed: () => setState(() {
                          r.items.removeAt(_selItem);
                          _selProp = _selItem = -1;
                          _now.value = math.min(_now.value, _endMs);
                        })),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------- pieces

/// Asks for a name (letters, numbers and spaces) or a number of seconds.
class _TextQuestion extends StatefulWidget {
  const _TextQuestion(
      {required this.title,
      required this.hint,
      required this.now,
      required this.offers,
      required this.number});
  final String title, hint, now;
  final List<String> offers;
  final bool number;

  @override
  State<_TextQuestion> createState() => _TextQuestionState();
}

class _TextQuestionState extends State<_TextQuestion> {
  late final TextEditingController _c = TextEditingController(text: widget.now);
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _ok() {
    final String s = _c.text.trim();
    if (widget.number) {
      final double? v = double.tryParse(s.replaceAll(',', '.'));
      if (v == null || v < 0.1 || v > 3600) {
        setState(() => _error = 'Enter 0.1 to 3600 seconds');
        return;
      }
      Navigator.of(context).pop('$v');
      return;
    }
    if (s.isEmpty || !RegExp(r'^[a-zA-Z0-9 _-]+$').hasMatch(s)) {
      setState(() => _error = 'Letters, numbers and spaces only');
      return;
    }
    Navigator.of(context).pop(s);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _c,
              autofocus: widget.offers.isEmpty,
              keyboardType: widget.number
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
              decoration:
                  fieldDecoration(hint: widget.hint).copyWith(errorText: _error),
              onSubmitted: (_) => _ok(),
            ),
            if (widget.offers.isNotEmpty) ...[
              const SizedBox(height: 12),
              const FieldLabel('PROPS SEEN OVER BLUETOOTH'),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final o in widget.offers)
                  choiceChip(
                      label: o,
                      selected: false,
                      onTap: () => Navigator.of(context).pop(o)),
              ]),
            ],
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel')),
          TextButton(onPressed: _ok, child: const Text('OK')),
        ],
      );
}

/// A pattern repeated along its block, the way it repeats on the prop. Turned
/// a quarter clockwise, like the pattern picker.
class _PatternStrip extends StatelessWidget {
  const _PatternStrip(this.file);
  final File file;

  static final Map<String, (DateTime, bool)> _animations = {};

  bool get _animation {
    try {
      final DateTime at = file.lastModifiedSync();
      final known = _animations[file.path];
      if (known != null && known.$1 == at) return known.$2;
      final raf = file.openSync();
      try {
        final bool a = dragonAnimFrameCount(raf.readSync(30)) != null;
        _animations[file.path] = (at, a);
        return a;
      } finally {
        raf.closeSync();
      }
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget broken(BuildContext _, Object __, StackTrace? ___) => const Icon(
        Icons.broken_image_outlined,
        size: 16,
        color: AppColors.mutedText);
    if (_animation) {
      return Align(
        alignment: Alignment.centerLeft,
        child: PatternThumb(file, quarterTurns: 1, errorBuilder: broken),
      );
    }
    return RotatedBox(
      quarterTurns: 1,
      child: Image.file(
        file,
        fit: BoxFit.fitWidth,
        repeat: ImageRepeat.repeatY,
        alignment: Alignment.bottomCenter,
        width: double.infinity,
        height: double.infinity,
        filterQuality: FilterQuality.low,
        errorBuilder: broken,
      ),
    );
  }
}

class _DarkPainter extends CustomPainter {
  const _DarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final Paint line = Paint()
      ..color = const Color(0xFF1E2530)
      ..strokeWidth = 5;
    for (double x = -size.height; x < size.width; x += 15) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), line);
    }
  }

  @override
  bool shouldRepaint(_DarkPainter old) => false;
}

class _RulerPainter extends CustomPainter {
  _RulerPainter({required this.pps, required this.pad, required this.style});
  final double pps, pad;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    // A time every 70 dots or so, with smaller marks between
    const steps = [1, 2, 5, 10, 15, 30, 60, 120, 300, 600];
    final int big =
        steps.firstWhere((s) => s * pps >= 70, orElse: () => 1200);
    final int parts = big == 1 || big == 2 || big == 10
        ? 5
        : big == 5
            ? 5
            : big == 15
                ? 3
                : 6;
    final Paint small = Paint()..color = AppColors.track;
    final Paint large = Paint()..color = AppColors.mutedText;
    final Rect clip = canvas.getLocalClipBounds();
    final int first =
        math.max(0, ((clip.left - pad) / (big * pps)).floor() - 1);
    for (int n = first;; n++) {
      final double x = pad + n * big * pps;
      if (x > math.min(size.width, clip.right + 40)) break;
      canvas.drawRect(
          Rect.fromLTWH(x, size.height - 11, 1, 11), n == 0 ? small : large);
      for (int k = 1; k < parts; k++) {
        canvas.drawRect(
            Rect.fromLTWH(
                x + k * big * pps / parts, size.height - 6, 1, 6),
            small);
      }
      final TextPainter t = TextPainter(
          text: TextSpan(
              text: clockText(n * big * 1000),
              style: style),
          textDirection: TextDirection.ltr)
        ..layout();
      if (n > 0) {
        // 0:00 is on the START flag
        t.paint(canvas, Offset(x - t.width / 2, size.height - 12 - t.height));
      }
      t.dispose();
    }
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.pps != pps || old.style != style || old.pad != pad;
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.peaks);
  final List<double> peaks;

  @override
  void paint(Canvas canvas, Size size) {
    if (peaks.isEmpty) return;
    final Paint bar = Paint()..color = _musicColour;
    final double mid = size.height / 2;
    final Rect clip = canvas.getLocalClipBounds();
    final double first = math.max(0, (clip.left / 3).floor() * 3);
    final double last = math.min(size.width - 2, clip.right);
    for (double x = first; x < last; x += 3) {
      final int a = (x / size.width * peaks.length)
          .floor()
          .clamp(0, peaks.length - 1)
          .toInt();
      final int b = math.max(a + 1,
          math.min(peaks.length, ((x + 3) / size.width * peaks.length).ceil()));
      double v = 0;
      for (int i = a; i < b; i++) {
        if (peaks[i] > v) v = peaks[i];
      }
      final double h = math.max(1, v * (mid - 3));
      canvas.drawRect(Rect.fromLTRB(x, mid - h, x + 2, mid + h), bar);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.peaks != peaks;
}

/// The white line that shows where the show is.
class _NowPainter extends CustomPainter {
  _NowPainter(this.now, this.xOf, this.rulerH) : super(repaint: now);
  final ValueNotifier<int> now;
  final double Function(int ms) xOf;
  final double rulerH;

  @override
  void paint(Canvas canvas, Size size) {
    final double x = xOf(now.value);
    final Paint white = Paint()..color = Colors.white;
    canvas.drawRect(
        Rect.fromLTRB(x - 1, rulerH - 14, x + 1, size.height), white);
    canvas.drawPath(
        Path()
          ..moveTo(x - 7, rulerH - 15)
          ..lineTo(x + 7, rulerH - 15)
          ..lineTo(x, rulerH - 5)
          ..close(),
        white);
  }

  @override
  bool shouldRepaint(_NowPainter old) => true;
}
