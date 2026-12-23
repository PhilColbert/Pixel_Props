// Image editor, opened from the Image editor card on the Custom tab.
//
// Draw a pattern for the prop: LEDs top to bottom (LED 1 at the top), and
// columns left to right, one column per step as the prop spins. The view
// loops round, so the end of the pattern runs into the start like it does
// on the prop.
//
// Saving writes a BMP to My Patterns (proppatterns/My Patterns/<name>.bmp),
// so it shows in the My Patterns card on the Patterns tab. Sending uses the
// Patterns tab's own upload, passed in as [ImageEditorPage.onSend].

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;  // 2.7

import 'package:flutter/material.dart';
import 'package:back_button_interceptor/back_button_interceptor.dart';
import 'package:file_picker/file_picker.dart';  // 2.7
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/ui_kit.dart';
import 'package:PixelProps/prop_finder.dart';
import 'package:PixelProps/constants.dart' as Constants;
import 'package:PixelProps/pattern_bmp.dart';
import 'package:PixelProps/pixel_text.dart';
import 'package:PixelProps/pattern_ideas.dart';
import 'package:PixelProps/preview_cache.dart';

const String _untitled = 'Untitled pattern';
const int _maxNameLength = 20;
const int _viewColumns = 38; // columns on screen at once
const int _defaultColumns = 96;
const int _dragonSize = dragonSize; // dragon images are always 71 x 71 (new hardware, 30 LEDs per spoke; was 64 for the old hardware)
// The hub in the middle has no LEDs: the inner 18.61 mm of the 225.00 mm radius
// (image edge = outer edge of the last LED), so 18.61 / 225 x 35.5 = 2.94 pixels. Was 6 (old 40 mm hub).
double get _dragonHubRadius => Constants.dragonHubPart() * (dragonSize / 2); // 2.7 from the prop's own size; was always 18.61 / 225.0
const Color _gridLines = Color(0xFF4A5568);
const Color _danger = Color(0xFFFF6B6B);

int _clampInt(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

enum _Tool { pencil, fill, line, eraser, picker, text }

const Map<_Tool, String> _toolNames = {
  _Tool.pencil: 'Pencil',
  _Tool.fill: 'Fill',
  _Tool.line: 'Line',
  _Tool.eraser: 'Eraser',
  _Tool.picker: 'Picker',
  _Tool.text: 'Text',
};

const Map<_Tool, IconData> _toolIcons = {
  _Tool.pencil: Icons.edit_rounded,
  _Tool.fill: Icons.format_color_fill_rounded,
  _Tool.line: Icons.horizontal_rule_rounded,
  _Tool.eraser: Icons.layers_clear_rounded,
  _Tool.picker: Icons.colorize_rounded,
  _Tool.text: Icons.text_fields_rounded,
};

const List<(String, int)> _quickColours = [
  ('Red', 0xFFFF0000),
  ('Orange', 0xFFFF8A00),
  ('Yellow', 0xFFFFFF00),
  ('Green', 0xFF00FF00),
  ('Cyan', 0xFF40E0FF),
  ('Blue', 0xFF0000FF),
  ('Purple', 0xFF8000FF),
  ('Pink', 0xFFFF00FF),
  ('White', 0xFFFFFFFF),
  ('Off (black)', 0xFF000000),
];

/// The 72 colours behind the + button: 12 hues in 5 brightnesses, then greys.
final List<int> _paletteColours = [
  for (final l in [0.80, 0.65, 0.50, 0.35, 0.20])
    for (int h = 0; h < 12; h++)
      HSLColor.fromAHSL(1, h * 30.0, 1, l).toColor().toARGB32(),
  for (int i = 0; i < 12; i++) _grey((255 * (11 - i) / 11).round()),
];

int _grey(int v) => 0xFF000000 | (v << 16) | (v << 8) | v;

/// My Patterns folder, created if needed.
Future<Directory> myPatternsDir() async {
  final docs = await getApplicationDocumentsDirectory();
  final dir = Directory(
      '${docs.path}/${Constants.PATTERN_DIRECTORY}/${Constants.MY_PATTERNS}');
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

Future<List<String>> _myPatternNames() async {
  final dir = await myPatternsDir();
  final names = <String>[];
  await for (final e in dir.list()) {
    if (e is File && e.path.toLowerCase().endsWith('.bmp')) {
      final base = e.uri.pathSegments.last;
      names.add(Uri.decodeComponent(base.substring(0, base.length - 4)));
    }
  }
  names.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return names;
}

/// 2.7 A pattern name guessed from a picture's file name: no folder or ending,
/// only letters, numbers and single spaces, at most _maxNameLength long.
/// Null if nothing useful is left, or the phone made the name up itself.
String? _nameFromFile(String? file) { // 2.7
  if (file == null) return null; // 2.7
  String n = file.split(RegExp(r'[/\\]')).last; // 2.7
  final int dot = n.lastIndexOf('.'); // 2.7
  if (dot > 0) n = n.substring(0, dot); // 2.7
  n = n.replaceFirst(RegExp(r'^scaled_'), ''); // 2.7 added when the picker shrinks a photo
  if (n.startsWith('image_picker')) return null; // 2.7 a temporary name, not the real one
  n = n.replaceAll(RegExp(r'[^a-zA-Z0-9]+'), ' ').trim(); // 2.7
  if (n.length > _maxNameLength) n = n.substring(0, _maxNameLength).trim(); // 2.7
  return n.isEmpty ? null : n; // 2.7
} // 2.7

class ImageEditorPage extends StatefulWidget {
  const ImageEditorPage({super.key, this.onSend, this.isConnected});

  /// Sends a pattern file to the prop (the Patterns tab's upload).
  /// Returns true when it worked. Null: sending isn't available from here.
  final Future<bool> Function(File pattern)? onSend;

  /// Whether a prop is connected right now.
  final bool Function()? isConnected;

  @override
  State<ImageEditorPage> createState() => _ImageEditorPageState();
}

class _ImageEditorPageState extends State<ImageEditorPage> {
  PixelGrid g = PixelGrid(36, _defaultColumns);
  String propLabel = 'Prop';
  int off = 0; // first column on screen
  int col = 11; // selected column (triangles, LED strip)
  _Tool tool = _Tool.pencil;
  int _eraserSize = 1; // eraser square: 1, 3 or 10 pixels across
  int colour = 0xFF40E0FF;
  String name = _untitled;
  bool saved = false, sent = false, edited = false;
  String? _ownFile; // the My Patterns file this image was saved as
  String? _srcName; // 2.7 name guessed from the file this image came from; null: none
  final List<PixelGrid> _undo = [], _redo = [];
  // Dragon animation: every frame (g is the one being edited); null = one image  // 2.7
  List<PixelGrid>? _frames;  // 2.7
  int _frameIdx = 0;  // 2.7
  int _frameMs = 100;  // 2.7
  Timer? _frameTimer;  // 2.7
  // Sharpen (or Rotate) on an animation changes every frame; Undo straight after puts them all back  // 2.7
  List<PixelGrid>? _framesBeforeSharpen;  // 2.7
  int _sharpenUndoAt = -1; // undo-list length just after that Sharpen  // 2.7
  bool _framesPlaying = false;  // 2.7
  (int, int)? lineStart; // (led, column)

  bool playing = false;
  int speed = 4; // 1-10 = 6-60 columns a second
  Timer? _playTimer;

  // Text tool settings, kept between uses
  String textDraft = '';
  int textSize = 14;
  String textFamily = 'Pixel';
  String textStyle = 'Normal';
  bool textReady = false; // waiting for a tap to place the text

  // Drawing with a finger
  int? _pointer;
  Offset? _downAt;
  bool _stroking = false;
  (int, int)? _lastView; // (led, view index) of the last stroke point
  bool _lockScroll = false;
  final Set<int> _fingers = {}; // fingers on the grid
  bool _twoFinger = false; // two fingers: scroll the page instead of drawing
  final ScrollController _scroll = ScrollController();

  // Play runs from the clock, so the chosen speed holds even if the phone
  // can't draw every step
  final Stopwatch _playClock = Stopwatch();
  int _stepsDone = 0;

  @override
  void initState() {
    super.initState();
    _loadProp();
    // The phone's Back button: ask about unsaved changes before leaving.
    // Runs before the main page's own Back handler (higher zIndex).
    BackButtonInterceptor.add(_backPressed, zIndex: 10, name: 'imageEditor');
  }
  bool get _isDragon => Constants.prop_type == 'd'; // 2.7 dragon: fixed square images

  /// Bytes sent to the prop for this image, the way upload_pattern sends it:
  /// dragon animation: the animation file; dragon and Poi 128 (type '1'):
  /// 8-bit BMP (1,078-byte header and colour table); other props: the
  /// 24-bit BMP as saved. File rows are columns, each row is the LEDs.
  int get _uploadBytes {
    if (_animating) return _animHeaderBytes + _animFrameBytes * _frames!.length;
    if (_isDragon || Constants.prop_type == '1') {
      return 1078 + ((g.leds + 3) & ~3) * g.cols;
    }
    return 54 + ((g.leds * 3 + 3) & ~3) * g.cols;
  }

  String get _uploadKb => '${(_uploadBytes / 1024).toStringAsFixed(1)} KB';

  Future<void> _loadProp() async {
    // The prop sends its LED count when it connects; the app keeps it.
    final prefs = await SharedPreferences.getInstance();
    final n = Constants.offlineLeds ?? // picked under "Use without a prop"
        int.tryParse(prefs.getString('number_leds') ?? '');
    final kind = PropKind.byLetter[Constants.prop_type];
    if (!mounted) return;
    setState(() {
      if (_isDragon) {                                                  // 2.7
        g = PixelGrid(_dragonSize, _dragonSize);                        // 2.7 dragon: always the fixed square
      } else if (n != null && n > 0 && n <= 999) {                      // 2.7 was: if (...) g = ...
        g = PixelGrid(n, _defaultColumns);                              // 2.7
      }                                                                 // 2.7
      propLabel = kind?.label ?? 'Prop';
    });
  }

  @override
  void dispose() {
    BackButtonInterceptor.remove(_backPressed);
    _playTimer?.cancel();
    _frameTimer?.cancel();  // 2.7
    _scroll.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- helpers

  // Zoom: 1x shows the image as before; higher levels show fewer columns,
  // with every pixel bigger in both directions (taller grid, scroll with two fingers)
  static const List<double> _zoomLevels = [0, 0.5, 1, 1.5, 2, 3, 4, 6, 8]; // 2.7 0 = Fit (every column); 0.5: twice as many columns
  int _zoomIx = 0; // 2.7 starts at Fit (was 1x)
  double get _zoom => _zoomLevels[_zoomIx];
  int get _baseViewCols => math.min(g.cols, _viewColumns); // columns on screen at 1x
  int get viewCols => _viewColsAt(_zoomIx); // 2.7
  int _viewColsAt(int ix) { // 2.7
    final double z = _zoomLevels[ix]; // 2.7
    if (z == 0) return g.cols; // 2.7 Fit
    return math.min(g.cols, math.max(1, (_baseViewCols / z).round())); // was: math.min(g.cols, _viewColumns)
  } // 2.7

  /// 2.7 The zoom buttons: [d] is 1 (in) or -1 (out). Skips levels that would
  /// show the same columns as now (e.g. Fit and 0.5x on the dragon).
  void _zoomBy(int d) { // 2.7
    int ix = _zoomIx + d; // 2.7
    while (ix >= 0 && ix < _zoomLevels.length && _viewColsAt(ix) == viewCols) { // 2.7
      ix += d; // 2.7
    } // 2.7
    _setZoom(ix); // 2.7
  } // 2.7

  /// Changes the zoom, keeping the column in the middle of the view in the middle.
  void _setZoom(int ix) {
    if (ix < 0 || ix >= _zoomLevels.length || ix == _zoomIx) return;
    final mid = (off + centre) % g.cols;
    setState(() {
      _zoomIx = ix;
      off = g.cols <= viewCols ? 0 : (mid - centre + g.cols) % g.cols;
    });
  }

  String get _zoomLabel {
    final z = _zoom;
    if (z == 0) return 'Fit'; // 2.7
    return z == z.roundToDouble() ? '${z.toInt()}x' : '${z}x';
  }
  int get centre => viewCols ~/ 2;
  int viewToCol(int i) => (off + i) % g.cols;

  // ---------------------------------------------------- dragon animation frames  // 2.7

  bool get _animating => _isDragon && _frames != null && _frames!.length >= 2;  // 2.7

  /// Keeps the frame being edited in the list.  // 2.7
  void _storeFrame() {  // 2.7
    if (_frames != null) _frames![_frameIdx] = g;  // 2.7
  }  // 2.7

  /// Shows frame [i] for editing (call inside setState).  // 2.7
  void _showFrame(int i) {  // 2.7
    if (_frames == null) return;  // 2.7
    _storeFrame();  // 2.7
    final int n = _frames!.length;  // 2.7
    _frameIdx = ((i % n) + n) % n;  // 2.7
    g = _frames![_frameIdx];  // 2.7
    _undo.clear(); // undo is for the frame being edited  // 2.7
    _redo.clear();  // 2.7
    _forgetSharpenUndo();  // 2.7
    lineStart = null;  // 2.7
  }  // 2.7

  void _selectFrame(int i) {  // 2.7
    _stopFrames();  // 2.7
    setState(() => _showFrame(i));  // 2.7
  }  // 2.7

  void _stopFrames() {  // 2.7
    _frameTimer?.cancel();  // 2.7
    _frameTimer = null;  // 2.7
    _framesPlaying = false;  // 2.7
  }  // 2.7

  /// Play / pause: steps through the frames at the frame time, looping.  // 2.7
  void _toggleFrames() {  // 2.7
    if (_framesPlaying) {  // 2.7
      setState(_stopFrames);  // 2.7
      return;  // 2.7
    }  // 2.7
    if (!_animating) return;  // 2.7
    _framesPlaying = true;  // 2.7
    _frameTimer = Timer.periodic(Duration(milliseconds: _frameMs), (_) {  // 2.7
      if (mounted) setState(() => _showFrame(_frameIdx + 1));  // 2.7
    });  // 2.7
    setState(() {});  // 2.7
  }  // 2.7

  /// Adds a frame after this one: a copy of it, or blank.  // 2.7
  void _addFrame({required bool blank}) {  // 2.7
    _stopFrames();  // 2.7
    setState(() {  // 2.7
      _frames ??= [g];  // 2.7
      _storeFrame();  // 2.7
      _frames!.insert(_frameIdx + 1, blank ? PixelGrid(g.leds, g.cols) : g.copy());  // 2.7
      _showFrame(_frameIdx + 1);  // 2.7
      _changed();  // 2.7
    });  // 2.7
  }  // 2.7

  /// Deletes this frame. Down to one frame: a normal image again.  // 2.7
  void _deleteFrame() {  // 2.7
    if (_frames == null) return;  // 2.7
    _stopFrames();  // 2.7
    setState(() {  // 2.7
      _frames!.removeAt(_frameIdx);  // 2.7
      if (_frames!.length <= 1) {  // 2.7
        g = _frames!.first;  // 2.7
        _frames = null;  // 2.7
        _frameIdx = 0;  // 2.7
      } else {  // 2.7
        if (_frameIdx >= _frames!.length) _frameIdx = _frames!.length - 1;  // 2.7
        g = _frames![_frameIdx];  // 2.7
      }  // 2.7
      _undo.clear();  // 2.7
      _redo.clear();  // 2.7
      _forgetSharpenUndo();  // 2.7
      lineStart = null;  // 2.7
      _changed();  // 2.7
    });  // 2.7
  }  // 2.7

  void _setFrameMs(int ms) {  // 2.7
    final bool wasPlaying = _framesPlaying;  // 2.7
    _stopFrames();  // 2.7
    setState(() {  // 2.7
      _frameMs = ms.clamp(20, 1000);  // 2.7
      _changed();  // 2.7
    });  // 2.7
    if (wasPlaying) _toggleFrames();  // 2.7
  }  // 2.7

  /// The file to save or send: a dragon animation if there are frames,  // 2.7
  /// otherwise the normal pattern BMP.  // 2.7
  Uint8List _imageBytes() {  // 2.7
    if (_animating) {  // 2.7
      _storeFrame();  // 2.7
      return dragonAnimBmp8(_frames!, _frameMs);  // 2.7
    }  // 2.7
    return encodePatternBmp(g);  // 2.7
  }  // 2.7

  void _record() {
    _undo.add(g.copy());
    if (_undo.length > 50) {  // 2.7
      _undo.removeAt(0);  // 2.7
      if (_sharpenUndoAt > 0) _sharpenUndoAt--; // the list moved down one  // 2.7
    }  // 2.7
    _redo.clear();
  }

  void _forgetSharpenUndo() {  // 2.7
    _framesBeforeSharpen = null;  // 2.7
    _sharpenUndoAt = -1;  // 2.7
  }  // 2.7

  void _changed() {
    saved = false;
    sent = false;
    edited = true;
  }

  void _fixView() {
    if (g.cols <= viewCols) off = 0;
    off %= g.cols;
    col = _clampInt(col, 0, g.cols - 1);
  }

  /// Every pixel on a straight line between two points.
  void _line(int r0, int c0, int r1, int c1, void Function(int r, int c) put) {
    int dx = (c1 - c0).abs(), dy = -(r1 - r0).abs();
    final sx = c0 < c1 ? 1 : -1, sy = r0 < r1 ? 1 : -1;
    int err = dx + dy;
    while (true) {
      put(r0, c0);
      if (r0 == r1 && c0 == c1) break;
      final e2 = 2 * err;
      if (e2 >= dy) {
        err += dy;
        c0 += sx;
      }
      if (e2 <= dx) {
        err += dx;
        r0 += sy;
      }
    }
  }

  int get _paint => tool == _Tool.eraser ? PixelGrid.off : colour;

  /// Pencil: one pixel. Eraser: a square [_eraserSize] pixels across, centred
  /// on the pixel. Rows stop at the image edges. Columns wrap round like the
  /// strip view, except on the dragon (a square image), where they stop too.
  void _put(int r, int c, int argb) {
    if (tool != _Tool.eraser || _eraserSize <= 1) {
      g.set(r, c, argb);
      return;
    }
    final lo = -((_eraserSize - 1) ~/ 2), hi = _eraserSize ~/ 2;
    for (int dy = lo; dy <= hi; dy++) {
      final y = r + dy;
      if (y < 0 || y >= g.leds) continue;
      for (int dx = lo; dx <= hi; dx++) {
        int x = c + dx;
        if (_isDragon) {
          if (x < 0 || x >= g.cols) continue;
        } else {
          x %= g.cols;
        }
        g.set(y, x, argb);
      }
    }
  }

  // ---------------------------------------------------------- tools on taps

  void _tap(int r, int c) {
    switch (tool) {
      case _Tool.picker:
        setState(() {
          colour = g.at(r, c);
          col = c;
        });
      case _Tool.line: {
        if (lineStart == null) {
          setState(() {
            lineStart = (r, c);
            col = c;
          });
        } else {
          final s = lineStart!;
          setState(() {
            _record();
            _line(s.$1, s.$2, r, c, (y, x) => g.set(y, x, colour));
            lineStart = null;
            col = c;
            _changed();
          });
        }
      }
      case _Tool.text:
        if (textReady) {
          _stampText(r, c);
        } else {
          _openText(at: (r, c));
        }
      case _Tool.fill: {
        final from = g.at(r, c);
        if (from == colour) return;
        setState(() {
          _record();
          final stack = <(int, int)>[(r, c)];
          while (stack.isNotEmpty) {
            final p = stack.removeLast();
            final y = p.$1, x = p.$2;
            if (y < 0 || y >= g.leds || x < 0 || x >= g.cols) continue;
            if (g.at(y, x) != from) continue;
            g.set(y, x, colour);
            stack.addAll([(y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)]);
          }
          col = c;
          _changed();
        });
      }
      case _Tool.pencil:
      case _Tool.eraser:
        setState(() {
          _record();
          _put(r, c, _paint);
          col = c;
          _changed();
        });
    }
  }

  // -------------------------------------------------- drawing with a finger

  (int, int) _cellAt(Offset p, _GridGeom geo) {
    final r = ((p.dy - _GridGeom.rulerH) / (geo.cellH + geo.gap)).floor(); // 2.7 gap was always 1
    final i = (p.dx / (geo.cellW + geo.gap)).floor(); // 2.7
    return (_clampInt(r, 0, g.leds - 1), _clampInt(i, 0, viewCols - 1));
  }

  void _strokeTo((int, int) cell) {
    final last = _lastView ?? cell;
    final paint = _paint;
    _line(last.$1, last.$2, cell.$1, cell.$2,
        (r, i) => _put(r, viewToCol(i), paint));
    _lastView = cell;
    col = viewToCol(cell.$2);
  }

  bool get _drawsOnDrag => tool == _Tool.pencil || tool == _Tool.eraser;

  void _down(PointerDownEvent e, _GridGeom geo) {
    _fingers.add(e.pointer);
    if (_fingers.length == 2) {
      // Second finger: scroll the page, and take back the stroke just started
      setState(() {
        if (_stroking && _undo.isNotEmpty) g = _undo.removeLast();
        _stroking = false;
        _lastView = null;
        _twoFinger = true;
        _lockScroll = true; // the page is moved by hand below
      });
      return;
    }
    if (_fingers.length > 2 || _pointer != null) return;
    _pointer = e.pointer;
    _downAt = e.localPosition;
    if (!_drawsOnDrag) return; // other tools: a tap; a slide scrolls the page
    setState(() {
      _lockScroll = true; // the page must not scroll while drawing
      _record();
      _stroking = true;
      _lastView = null;
      _strokeTo(_cellAt(e.localPosition, geo));
      _changed();
    });
  }

  void _move(PointerMoveEvent e, _GridGeom geo) {
    if (_twoFinger) {
      // Each finger reports its own move, so half of each
      _scrollBy(-e.delta.dy / 2);
      return;
    }
    if (e.pointer != _pointer || !_stroking) return;
    final cell = _cellAt(e.localPosition, geo);
    if (cell == _lastView) return;
    setState(() => _strokeTo(cell));
  }

  void _scrollBy(double d) {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    _scroll.jumpTo(math.max(p.minScrollExtent, math.min(p.maxScrollExtent, p.pixels + d)));
  }

  void _up(PointerEvent e, _GridGeom geo, {required bool cancelled}) {
    _fingers.remove(e.pointer);
    if (_twoFinger) {
      if (_fingers.isEmpty) {
        _pointer = null;
        setState(() {
          _twoFinger = false;
          _lockScroll = false;
        });
      }
      return;
    }
    if (e.pointer != _pointer) return;
    final wasStroke = _stroking;
    final start = _downAt;
    _pointer = null;
    _stroking = false;
    _lastView = null;
    if (_lockScroll) setState(() => _lockScroll = false);
    // Other tools act on a tap, not a slide
    if (!wasStroke &&
        !cancelled &&
        start != null &&
        (e.localPosition - start).distance < 12) {
      final cell = _cellAt(start, geo);
      _tap(cell.$1, viewToCol(cell.$2));
    }
  }

  // ------------------------------------------------------- moving the view

  void _moveView(int d) {
    if (g.cols <= viewCols) return;
    setState(() {
      off = (off + d + g.cols) % g.cols;
      if (playing) col = (off + centre) % g.cols;
    });
  }

  double _barGrab = 0; // 2.7 where on the scroll bar's thumb the finger is

  /// 2.7 Scroll bar under the image: drag it to move along the pattern. Only
  /// there when some columns are off the screen.
  Widget _scrollBar() { // 2.7
    final int maxOff = g.cols - viewCols; // 2.7
    if (maxOff <= 0) return const SizedBox.shrink(); // 2.7
    return LayoutBuilder(builder: (context, box) { // 2.7
      final double thumbW = math.max(40.0, box.maxWidth * viewCols / g.cols); // 2.7
      final double travel = math.max(1.0, box.maxWidth - thumbW); // 2.7
      // 2.7 The view can wrap past the last column: the thumb then stays at the end
      final double left = travel * math.min(off, maxOff) / maxOff; // 2.7
      void moveTo(double x) => setState(() { // 2.7
            off = _clampInt(((x - _barGrab) / travel * maxOff).round(), 0, maxOff); // 2.7
            if (playing) col = (off + centre) % g.cols; // 2.7 same as the arrows
          }); // 2.7
      return GestureDetector( // 2.7
        behavior: HitTestBehavior.opaque, // 2.7
        onHorizontalDragDown: (d) { // 2.7
          final double x = d.localPosition.dx; // 2.7
          final bool onThumb = x >= left && x <= left + thumbW; // 2.7
          _barGrab = onThumb ? x - left : thumbW / 2; // 2.7
        }, // 2.7
        onHorizontalDragUpdate: (d) => moveTo(d.localPosition.dx), // 2.7
        onTapUp: (d) => moveTo(d.localPosition.dx), // 2.7 tap beside the thumb: go there
        child: SizedBox( // 2.7
          height: 28, // 2.7 easy to touch; the bar itself is 8 high
          child: Stack(alignment: Alignment.centerLeft, children: [ // 2.7
            Container( // 2.7
              height: 8, // 2.7
              decoration: BoxDecoration( // 2.7
                  color: AppColors.surfaceRaised, // 2.7
                  borderRadius: BorderRadius.circular(4)), // 2.7
            ), // 2.7
            Positioned( // 2.7
              left: left, // 2.7
              top: 10, // 2.7
              width: thumbW, // 2.7
              height: 8, // 2.7
              child: DecoratedBox( // 2.7
                decoration: BoxDecoration( // 2.7
                    color: AppColors.orange, // 2.7
                    borderRadius: BorderRadius.circular(4)), // 2.7
              ), // 2.7
            ), // 2.7
          ]), // 2.7
        ), // 2.7
      ); // 2.7
    }); // 2.7
  } // 2.7

  void _addColumn() {
    if (_isDragon) {                                                    // 2.7
      _snack('Dragon images are always $_dragonSize x $_dragonSize, so columns can\'t be added.'); // 2.7
      return;                                                           // 2.7
    }                                                                   // 2.7
    setState(() {
      _record();
      g = g.withColumns(g.cols + 1);
      off = g.cols > viewCols ? g.cols - viewCols : 0;
      col = g.cols - 1;
      _changed();
    });
  }

  void _togglePlay() {
    setState(() {
      if (playing) {
        _playTimer?.cancel();
        _playClock.stop();
        playing = false;
        if (g.cols <= viewCols) off = 0; // 2.7 all on screen: column 1 back on the left
      } else {
        off = (col - centre + g.cols) % g.cols; // 2.7 was only when wider than the screen
        playing = true;
        _startTimer();
      }
    });
  }

  void _startTimer() {
    _playTimer?.cancel();
    _playClock
      ..reset()
      ..start();
    _stepsDone = 0;
    _playTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!mounted) return;
      // How many columns should have gone by at this speed
      final due = (_playClock.elapsedMicroseconds * speed * 6) ~/ 1000000;
      final steps = due - _stepsDone;
      if (steps <= 0) return;
      _stepsDone = due;
      setState(() {
        // 2.7 Always scroll the image, even when it is narrower than the
        // screen (it wraps round). Was: narrow images only moved the column.
        off = (off + steps) % g.cols; // 2.7
        col = (off + centre) % g.cols; // 2.7
      });
    });
  }

  // ------------------------------------------------------------ undo, redo

  void _undoLast() {
    if (_undo.isEmpty) return;
    if (_framesBeforeSharpen != null && _frames != null &&  // 2.7
        _undo.length == _sharpenUndoAt &&  // 2.7
        _framesBeforeSharpen!.length == _frames!.length) {  // 2.7
      _stopFrames();  // 2.7
      setState(() {  // 2.7 undo a Sharpen of every frame: put them all back
        _undo.removeLast();  // 2.7
        _frames = _framesBeforeSharpen;  // 2.7
        g = _frames![_frameIdx];  // 2.7
        _redo.clear(); // redo works on one frame, so not offered here  // 2.7
        _forgetSharpenUndo();  // 2.7
        lineStart = null;  // 2.7
        _fixView();  // 2.7
        _changed();  // 2.7
      });  // 2.7
      return;  // 2.7
    }  // 2.7
    setState(() {
      _redo.add(g);
      g = _undo.removeLast();
      lineStart = null;
      _fixView();
      _changed();
    });
  }

  void _redoLast() {
    if (_redo.isEmpty) return;
    setState(() {
      _undo.add(g);
      g = _redo.removeLast();
      lineStart = null;
      _fixView();
      _changed();
    });
  }

  // ------------------------------------------------------------------ text

  Future<void> _openText({(int, int)? at}) async {
    final result = await showDialog<_TextChoice>(
      context: context,
      builder: (_) => _TextDialog(
        text: textDraft,
        size: textSize,
        family: textFamily,
        style: textStyle,
        colour: colour,
        maxRows: g.leds,
        cols: g.cols,
        row: at?.$1,
      ),
    );
    if (result == null) {
      setState(() => textReady = false);
      return;
    }
    setState(() {
      textDraft = result.text;
      textSize = result.size;
      textFamily = result.family;
      textStyle = result.style;
    });
    if (result.text.trim().isEmpty) return;
    if (at != null) {
      await _stampText(at.$1, at.$2);
    } else {
      setState(() => textReady = true);
    }
  }

  Future<void> _stampText(int r0, int c0) async {
    final mask = await buildTextMask(textDraft, textFamily, textStyle, textSize);
    if (!mounted) return;
    final shadow = dimColour(colour);
    setState(() {
      _record();
      for (int y = 0; y < mask.h && r0 + y < g.leds; y++) {
        for (int x = 0; x < mask.w; x++) {
          final v = mask.grid[y][x];
          if (v != 0) g.set(r0 + y, (c0 + x) % g.cols, v == 1 ? colour : shadow);
        }
      }
      textReady = false;
      col = c0;
      _changed();
    });
  }

  // ------------------------------------------------------ names and saving

  /// Asks for a pattern name. Null if cancelled.
  Future<String?> _askName(
      {required String title,
      required String message,
      required String ok,
      String initial = ''}) {
    final ctl = TextEditingController(text: initial);
    String? error;
    return showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) {
          void submit() {
            final n = ctl.text.trim();
            if (n.isEmpty) {
              setLocal(() => error = 'Please type a name.');
            } else if (!Constants.alphanumericspace.hasMatch(n)) {
              setLocal(() => error = 'Use letters, numbers and spaces only.');
            } else {
              Navigator.of(context).pop(n);
            }
          }

          return AlertDialog(
            title: Text(title),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(message),
                const SizedBox(height: 14),
                const FieldLabel('Name'),
                TextField(
                  controller: ctl,
                  autofocus: true,
                  maxLength: _maxNameLength,
                  decoration: fieldDecoration(hint: 'e.g. Rainbow wave'),
                  onChanged: (_) {
                    if (error != null) setLocal(() => error = null);
                  },
                  onSubmitted: (_) => submit(),
                ),
                if (error != null)
                  Text(error!, style: const TextStyle(color: _danger, fontSize: 13)),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel')),
              TextButton(onPressed: submit, child: Text(ok)),
            ],
          );
        },
      ),
    );
  }

  Future<bool> _confirmReplace(String n) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Replace pattern?'),
        content: Text('"$n" is already in My Patterns. Replace it with this image?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel')),
          TextButton(
              style: TextButton.styleFrom(foregroundColor: _danger),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Replace')),
        ],
      ),
    );
    return yes == true;
  }

  Future<File> _fileFor(String n) async =>
      File('${(await myPatternsDir()).path}/$n.bmp');

  /// Saves to My Patterns, asking for a name first if it has none.
  Future<bool> _save() async {
    String n = name;
    if (n == _untitled) {
      final asked = await _askName(
          title: 'Name this pattern',
          message: 'It will be saved in My Patterns.',
          ok: 'Save');
      if (asked == null) return false;
      n = asked;
    }
    // Saving over a pattern that isn't this one: ask first
    if (n != _ownFile &&
        (await _myPatternNames()).contains(n) &&
        !await _confirmReplace(n)) {
      return false;
    }
    try {
      await (await _fileFor(n)).writeAsBytes(_imageBytes(), flush: true); // was: encodePatternBmp(g)  // 2.7
    } catch (e) {
      _snack('Could not save: $e');
      return false;
    }
    if (!mounted) return false;
    setState(() {
      name = n;
      _ownFile = n;
      saved = true;
    });
    return true;
  }

  Future<void> _rename() async {
    final n = await _askName(
        title: 'Rename pattern',
        message: 'If it is saved, the copy in My Patterns is renamed too.',
        ok: 'Rename',
        initial: name == _untitled ? '' : name);
    if (n == null || n == name) return;
    final names = await _myPatternNames();
    final oldFile = _ownFile == null ? null : await _fileFor(_ownFile!);
    final hasFile = oldFile != null && await oldFile.exists();
    if (names.contains(n) && !await _confirmReplace(n)) return;
    try {
      if (hasFile) {
        final target = await _fileFor(n);
        if (await target.exists()) await target.delete();
        await oldFile!.rename(target.path);
      }
    } catch (e) {
      _snack('Could not rename: $e');
      return;
    }
    if (!mounted) return;
    setState(() {
      name = n;
      if (hasFile) _ownFile = n;
    });
  }

  // ------------------------------------------------------------- sending

  /// 2.7 The name guessed from the file, with a number added ("cat 2") if a
  /// pattern with that name is in My Patterns or already on this prop, so
  /// nothing is replaced without asking. Null: no file name to go by.
  Future<String?> _guessName() async { // 2.7
    final String? base = _srcName; // 2.7
    if (base == null) return null; // 2.7
    final used = {for (final n in await _myPatternNames()) n.toLowerCase()}; // 2.7
    if (Constants.chipid_patterns_directory.isNotEmpty) { // 2.7
      final docs = await getApplicationDocumentsDirectory(); // 2.7
      final onProp = Directory('${docs.path}/${Constants.chipid_patterns_directory}'); // 2.7
      if (await onProp.exists()) { // 2.7
        await for (final e in onProp.list()) { // 2.7
          if (e is File) used.add(e.path.split('/').last.split('.').first.toLowerCase()); // 2.7
        } // 2.7
      } // 2.7
    } // 2.7
    String n = base; // 2.7
    for (int i = 2; used.contains(n.toLowerCase()); i++) { // 2.7
      final String end = ' $i'; // 2.7
      final int room = _maxNameLength - end.length; // 2.7
      n = (base.length > room ? base.substring(0, room).trim() : base) + end; // 2.7
    } // 2.7
    return n; // 2.7
  } // 2.7

  Future<void> _send() async {
    final connected = widget.isConnected?.call() ?? false;
    if (widget.onSend == null || !connected) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('No prop connected'),
          content: const Text(
              'Please return to the main page and connect to your prop, then try again.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK')),
          ],
        ),
      );
      return;
    }
    String n = name;
    if (n == _untitled) {
      final asked = await _guessName() ?? await _askName( // 2.7 from the file name; asks only if there isn't one
          title: 'Name this pattern',
          message: 'It is sent to the prop with this name.',
          ok: 'Send');
      if (asked == null || !mounted) return; // 2.7 was: if (asked == null) return;
      n = asked;
      setState(() => name = asked);
    }
    final tmp = await getTemporaryDirectory();
    final f = File('${tmp.path}/$n.bmp');
    await f.writeAsBytes(_imageBytes(), flush: true); // was: encodePatternBmp(g)  // 2.7
    final ok = await widget.onSend!(f);
    if (!mounted) return;
    setState(() => sent = ok);
  }

  // ------------------------------------------------ leaving the editor

  /// The phone's Back button while the editor is showing.
  bool _backPressed(bool stopDefaultButtonEvent, RouteInfo info) {
    if (stopDefaultButtonEvent) return false;
    // A pop-up or page on top of the editor: leave that to the normal handling
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return false;
    _leave();
    return true;
  }

  /// Leaves the editor, first asking to save if there are unsaved changes.
  Future<void> _leave() async {
    if (edited && !saved) {
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Save this image first?'),
          content: Text(
              '"$name" has changes that are not saved in My Patterns. If you leave without saving, they will be lost.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(context).pop('cancel'),
                child: const Text('Cancel')),
            TextButton(
                style: TextButton.styleFrom(foregroundColor: _danger),
                onPressed: () => Navigator.of(context).pop('discard'),
                child: const Text("Don't save")),
            TextButton(
                onPressed: () => Navigator.of(context).pop('save'),
                child: const Text('Save')),
          ],
        ),
      );
      if (choice == null || choice == 'cancel') return;
      if (choice == 'save' && !await _save()) return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  // --------------------------------------------------- new image and resize

  Future<void> _newImage() async {
    if (edited && !saved) {
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Save this image first?'),
          content: Text(
              '"$name" has changes that are not saved in My Patterns. If you start a new image without saving, they will be lost.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(context).pop('cancel'),
                child: const Text('Cancel')),
            TextButton(
                style: TextButton.styleFrom(foregroundColor: _danger),
                onPressed: () => Navigator.of(context).pop('discard'),
                child: const Text("Don't save")),
            TextButton(
                onPressed: () => Navigator.of(context).pop('save'),
                child: const Text('Save')),
          ],
        ),
      );
      if (choice == null || choice == 'cancel') return;
      if (choice == 'save' && !await _save()) return;
    }
    if (!mounted) return;
    final result = await Navigator.of(context).push<_NewImageResult>(
      MaterialPageRoute(
          builder: (_) => NewImagePage(leds: g.leds, propLabel: propLabel, dragon: _isDragon)), // 2.7 dragon flag
    );
    if (result == null || !mounted) return;
    _stopFrames();  // 2.7
    if (result.anim != null) { // dragon animation: opened here, one frame at a time  // 2.7
      _playTimer?.cancel();  // 2.7
      setState(() {  // 2.7
        _frames = List.of(result.anim!.frames);  // 2.7
        _frameIdx = 0;  // 2.7
        _frameMs = result.anim!.frameMs;  // 2.7
        g = _frames![0];  // 2.7
        playing = false;  // 2.7
        off = 0;  // 2.7
        col = 0;  // 2.7
        _undo.clear();  // 2.7
        _redo.clear();  // 2.7
        _forgetSharpenUndo();  // 2.7
        name = _untitled;  // 2.7
        _srcName = result.srcName; // 2.7
        _zoomIx = 0; // 2.7 show the whole new image
        _ownFile = null;  // 2.7
        saved = false;  // 2.7
        sent = false;  // 2.7
        edited = true;  // 2.7
        lineStart = null;  // 2.7
        textReady = false;  // 2.7
      });  // 2.7
      return;  // 2.7
    }  // 2.7
    _playTimer?.cancel();
    setState(() {
      g = result.grid;
      _frames = null; // a single image  // 2.7
      _frameIdx = 0;  // 2.7
      playing = false;
      off = 0;
      col = 0;
      _undo.clear();
      _redo.clear();
      _forgetSharpenUndo();  // 2.7
      name = _untitled;
      _srcName = result.srcName; // 2.7
      _zoomIx = 0; // 2.7 show the whole new image
      _ownFile = null;
      saved = false;
      sent = false;
      edited = result.fromFile; // a photo or copied pattern counts as unsaved work
      lineStart = null;
      textReady = false;
    });
  }

  Future<void> _resize() async {
    if (_isDragon) {                                                    // 2.7
      _snack('Dragon images are always $_dragonSize x $_dragonSize, so they can\'t be resized.'); // 2.7
      return;                                                           // 2.7
    }                                                                   // 2.7
    final ctl = TextEditingController(text: '${g.cols}');
    final n = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Resize'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Height stays at ${g.leds} LEDs, the number on your prop.'),
            const SizedBox(height: 14),
            const FieldLabel('Width (columns)'),
            TextField(
              controller: ctl,
              keyboardType: TextInputType.number,
              decoration: fieldDecoration(),
            ),
            const SizedBox(height: 8),
            const Text('Making it narrower cuts columns off the right.',
                style: TextStyle(color: AppColors.subtitleText, fontSize: 13)),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () {
                final v = int.tryParse(ctl.text.trim());
                if (v != null && v >= 1 && v <= 5000) Navigator.of(context).pop(v);
              },
              child: const Text('Resize')),
        ],
      ),
    );
    if (n == null || n == g.cols) return;
    setState(() {
      _record();
      g = g.withColumns(n);
      _fixView();
      _changed();
    });
  }

  Future<void> _openPalette() async {
    final picked = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Expanded(child: Text('Pick a colour')),
            Text('Now ', style: TextStyle(fontSize: 12, color: AppColors.mutedText)),
            _Swatch(argb: colour, size: 36, selected: false),
          ],
        ),
        content: SizedBox(
          width: 320,
          child: GridView.count(
            crossAxisCount: 12,
            shrinkWrap: true,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            children: [
              for (final c in _paletteColours)
                _Swatch(
                  argb: c,
                  selected: c == colour,
                  onTap: () => Navigator.of(context).pop(c),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel')),
        ],
      ),
    );
    if (picked != null) _pickColour(picked);
  }

  /// Sharpen: colours brighter than the cut-off become solid, full-brightness  // 2.7
  /// colours; the rest become black (off). You choose the cut-off.  // 2.7
  /// (Was: reduce to the picture's own 8, 12 or 16 main colours.)  // 2.7
  Future<void> _sharpen() async {
    int cut = 50;  // 2.7 percent of full brightness
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Sharpen colours'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(  // 2.7
                  'Colours brighter than the cut-off become solid, bright colours '  // 2.7
                  '(a dim yellow becomes bright yellow). Darker ones become black (off). '  // 2.7
                  'Undo puts it back.'),  // 2.7
              const SizedBox(height: 14),
              const FieldLabel('Cut-off'),  // 2.7
              Wrap(
                spacing: 6,
                children: [
                  for (final n in [30, 40, 50, 60, 70])  // 2.7
                    choiceChip(
                      label: '$n%',  // 2.7
                      selected: cut == n,  // 2.7
                      onTap: () => setLocal(() => cut = n),  // 2.7
                    ),
                ],
              ),
              const SizedBox(height: 6),
              const HintText('Lower keeps more of the picture; higher keeps only the brightest parts.'),  // 2.7
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel')),
            TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Sharpen')),
          ],
        ),
      ),
    );
    if (go != true || !mounted) return;
    if (_animating) {  // 2.7 an animation: sharpen every frame
      _stopFrames();  // 2.7
      _storeFrame();  // 2.7
      final before = List<PixelGrid>.of(_frames!);  // 2.7
      final outs = [for (final f in before) sharpenSolid(f, cut / 100)];  // 2.7
      int changedAll = 0;  // 2.7
      for (int k = 0; k < outs.length; k++) {  // 2.7
        for (int i = 0; i < outs[k].px.length; i++) {  // 2.7
          if (outs[k].px[i] != before[k].px[i]) changedAll++;  // 2.7
        }  // 2.7
      }  // 2.7
      if (changedAll == 0) {  // 2.7
        _snack('Nothing to change: the colours are already solid.');  // 2.7
        return;  // 2.7
      }  // 2.7
      setState(() {  // 2.7
        _record();  // 2.7
        _framesBeforeSharpen = before;  // 2.7
        _sharpenUndoAt = _undo.length;  // 2.7
        _frames = outs;  // 2.7
        g = _frames![_frameIdx];  // 2.7
        _changed();  // 2.7
      });  // 2.7
      _snack('Sharpened all ${outs.length} frames: solid colours above $cut%. Undo puts them back.');  // 2.7
      return;  // 2.7
    }  // 2.7
    final out = sharpenSolid(g, cut / 100);  // 2.7 was: sharpenToOwnColours(g, k)
    int changed = 0;
    for (int i = 0; i < out.px.length; i++) {
      if (out.px[i] != g.px[i]) changed++;
    }
    if (changed == 0) {
      _snack('Nothing to change: the colours are already solid.');
      return;
    }
    setState(() {
      _record();
      g = out;
      _changed();
    });
    _snack('Sharpened: solid colours above $cut%. Undo puts the original back.');  // 2.7
  }

  /// Rotate or flip the image. Square images (the dragon) can also turn a  // 2.7
  /// quarter; other props get a half turn and flips, so the size never  // 2.7
  /// changes. On an animation it asks: every frame or just this one.  // 2.7
  Future<void> _rotate() async {  // 2.7
    final bool square = g.leds == g.cols;  // 2.7
    final bool anim = _animating;  // 2.7
    bool allFrames = true;  // 2.7
    Widget option(BuildContext c, GridTurn how, IconData icon, String label) =>  // 2.7
        ListTile(  // 2.7
          dense: true,  // 2.7
          contentPadding: EdgeInsets.zero,  // 2.7
          leading: Icon(icon, color: AppColors.orange),  // 2.7
          title: Text(label),  // 2.7
          onTap: () => Navigator.of(c).pop(how),  // 2.7
        );  // 2.7
    final how = await showDialog<GridTurn>(  // 2.7
      context: context,  // 2.7
      builder: (context) => StatefulBuilder(  // 2.7
        builder: (context, setLocal) => AlertDialog(  // 2.7
          title: const Text('Rotate or flip'),  // 2.7
          content: SingleChildScrollView(  // 2.7
            child: Column(  // 2.7
              mainAxisSize: MainAxisSize.min,  // 2.7
              crossAxisAlignment: CrossAxisAlignment.stretch,  // 2.7
              children: [  // 2.7
                if (anim) ...[  // 2.7
                  const FieldLabel('Which frames'),  // 2.7
                  Wrap(spacing: 6, children: [  // 2.7
                    choiceChip(  // 2.7
                      label: 'All ${_frames!.length} frames',  // 2.7
                      selected: allFrames,  // 2.7
                      onTap: () => setLocal(() => allFrames = true),  // 2.7
                    ),  // 2.7
                    choiceChip(  // 2.7
                      label: 'This frame only',  // 2.7
                      selected: !allFrames,  // 2.7
                      onTap: () => setLocal(() => allFrames = false),  // 2.7
                    ),  // 2.7
                  ]),  // 2.7
                  const SizedBox(height: 10),  // 2.7
                ],  // 2.7
                if (square) ...[  // 2.7
                  option(context, GridTurn.right, Icons.rotate_right_rounded, 'Turn right (a quarter)'),  // 2.7
                  option(context, GridTurn.left, Icons.rotate_left_rounded, 'Turn left (a quarter)'),  // 2.7
                ],  // 2.7
                option(context, GridTurn.half, Icons.sync_rounded, 'Turn upside down (half turn)'),  // 2.7
                option(context, GridTurn.flipAcross, Icons.flip_rounded, 'Flip left to right'),  // 2.7
                option(context, GridTurn.flipUpDown, Icons.flip_rounded, 'Flip top to bottom'),  // 2.7
              ],  // 2.7
            ),  // 2.7
          ),  // 2.7
          actions: [  // 2.7
            TextButton(  // 2.7
                onPressed: () => Navigator.of(context).pop(),  // 2.7
                child: const Text('Cancel')),  // 2.7
          ],  // 2.7
        ),  // 2.7
      ),  // 2.7
    );  // 2.7
    if (how == null || !mounted) return;  // 2.7
    if (anim && allFrames) {  // 2.7
      _stopFrames();  // 2.7
      _storeFrame();  // 2.7
      final before = List<PixelGrid>.of(_frames!);  // 2.7
      setState(() {  // 2.7
        _record();  // 2.7
        _framesBeforeSharpen = before; // same all-frames Undo as Sharpen  // 2.7
        _sharpenUndoAt = _undo.length;  // 2.7
        _frames = [for (final f in before) turnGrid(f, how)];  // 2.7
        g = _frames![_frameIdx];  // 2.7
        lineStart = null;  // 2.7
        _fixView();  // 2.7
        _changed();  // 2.7
      });  // 2.7
      _snack('Turned all ${_frames!.length} frames. Undo puts them back.');  // 2.7
      return;  // 2.7
    }  // 2.7
    if (anim) _stopFrames();  // 2.7
    setState(() {  // 2.7
      _record();  // 2.7
      g = turnGrid(g, how);  // 2.7
      lineStart = null;  // 2.7
      _fixView();  // 2.7
      _changed();  // 2.7
    });  // 2.7
  }  // 2.7

  /// Clear dark pixels: pixels close to black become black (LED off), for a  // 2.7
  /// cleaner image. You choose how dark counts as "close to black".            // 2.7
  Future<void> _clearDark() async {                                            // 2.7
    int limit = 40;                                                            // 2.7 brightest channel at or below this -> black
    final go = await showDialog<bool>(                                         // 2.7
      context: context,                                                        // 2.7
      builder: (context) => StatefulBuilder(                                   // 2.7
        builder: (context, setLocal) => AlertDialog(                           // 2.7
          title: const Text('Reduce black noise'),                             // 2.7
          content: Column(                                                     // 2.7
            mainAxisSize: MainAxisSize.min,                                    // 2.7
            crossAxisAlignment: CrossAxisAlignment.stretch,                    // 2.7
            children: [                                                        // 2.7
              const Text(                                                      // 2.7
                  'Turns pixels that are nearly black into black (LED off), for a cleaner image. ' // 2.7
                  'Other colours are not changed. Undo puts it back.'),        // 2.7
              const SizedBox(height: 14),                                      // 2.7
              const FieldLabel('How dark'),                                    // 2.7
              Wrap(                                                            // 2.7
                spacing: 6,                                                    // 2.7
                children: [                                                    // 2.7
                  for (final o in const [(20, 'A little'), (40, 'Medium'), (70, 'A lot'), (200, 'Extreme')]) // 2.7 Extreme: under about 80% of full brightness
                    choiceChip(                                                // 2.7
                      label: o.$2,                                             // 2.7
                      selected: limit == o.$1,                                 // 2.7
                      onTap: () => setLocal(() => limit = o.$1),               // 2.7
                    ),                                                         // 2.7
                ],                                                             // 2.7
              ),                                                               // 2.7
              const SizedBox(height: 6),                                       // 2.7
              HintText(limit == 200 // 2.7
                  ? '"Extreme" clears every dim or half-bright pixel, so only full, bright colours are left.' // 2.7
                  : '"A lot" also clears dim colours, not just near-black.'), // 2.7
            ],                                                                 // 2.7
          ),                                                                   // 2.7
          actions: [                                                           // 2.7
            TextButton(                                                        // 2.7
                onPressed: () => Navigator.of(context).pop(false),             // 2.7
                child: const Text('Cancel')),                                  // 2.7
            TextButton(                                                        // 2.7
                onPressed: () => Navigator.of(context).pop(true),              // 2.7
                child: const Text('Clear')),                                   // 2.7
          ],                                                                   // 2.7
        ),                                                                     // 2.7
      ),                                                                       // 2.7
    );                                                                         // 2.7
    if (go != true || !mounted) return;                                        // 2.7
    final out = darkToBlack(g, limit);                                         // 2.7
    int changed = 0;                                                           // 2.7
    for (int i = 0; i < out.px.length; i++) {                                  // 2.7
      if (out.px[i] != g.px[i]) changed++;                                     // 2.7
    }                                                                          // 2.7
    if (changed == 0) {                                                        // 2.7
      _snack('Nothing to change: no pixels that dark.');                       // 2.7
      return;                                                                  // 2.7
    }                                                                          // 2.7
    setState(() {                                                              // 2.7
      _record();                                                               // 2.7
      g = out;                                                                 // 2.7
      _changed();                                                              // 2.7
    });                                                                        // 2.7
    _snack('$changed dark pixels cleared. Undo puts them back.');              // 2.7
  }                                                                            // 2.7
  void _pickColour(int c) {
    setState(() {
      colour = c;
      if (tool == _Tool.eraser || tool == _Tool.picker) tool = _Tool.pencil;
    });
  }

  Future<void> _pickTool(_Tool t) async {
    if (t == _Tool.eraser) {
      // Each press of Eraser asks for the size. Closing the pop-up keeps the current tool.
      final size = await showDialog<int>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Eraser size'),
          children: [
            for (final n in const [1, 3, 10])
              SimpleDialogOption(
                onPressed: () => Navigator.of(context).pop(n),
                child: Row(
                  children: [
                    Expanded(child: Text(n == 1 ? '1 pixel' : '$n x $n pixels')),
                    if (n == _eraserSize) Icon(Icons.check_rounded, color: AppColors.cyan),
                  ],
                ),
              ),
          ],
        ),
      );
      if (size == null || !mounted) return;
      _eraserSize = size;
    }
    setState(() {
      tool = t;
      lineStart = null;
      if (t != _Tool.text) textReady = false;
    });
    if (t == _Tool.text) _openText();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // ------------------------------------------------------------------ build

  String get _hint {
    if (tool == _Tool.line) {
      return lineStart == null ? 'Line: tap the start point' : 'Line: tap the end point';
    }
    if (tool == _Tool.text) {
      return textReady ? 'Text: tap where the text starts' : 'Text: tap the image or the Text tool';
    }
    if (tool == _Tool.eraser) {
      final size = _eraserSize == 1 ? '1 pixel' : '$_eraserSize x $_eraserSize';
      return 'Eraser: $size · LED 1 at the top · two fingers to scroll';
    }
    return _drawsOnDrag ? 'LED 1 at the top · two fingers to scroll' : 'LED 1 at the top';
  }

  /// Dragon only: the frames, play/pause, frame time, add and delete.  // 2.7
  Widget _framesCard() {  // 2.7
    final int n = _frames?.length ?? 1;  // 2.7
    final int maxF = maxDragonAnimFrames();  // 2.7
    final int bytes = _animHeaderBytes + _animFrameBytes * n;  // was 1078 + 4096 * n (64 x 64)
    return Card(  // 2.7
      margin: EdgeInsets.zero,  // 2.7
      child: Padding(  // 2.7
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),  // 2.7
        child: Column(  // 2.7
          crossAxisAlignment: CrossAxisAlignment.stretch,  // 2.7
          children: [  // 2.7
            Row(  // 2.7
              children: [  // 2.7
                const Icon(Icons.animation_rounded, color: AppColors.orange, size: 20),  // 2.7
                const SizedBox(width: 8),  // 2.7
                Expanded(  // 2.7
                  child: Text(  // 2.7
                      _animating ? 'Animation · frame ${_frameIdx + 1} of $n' : 'Frames',  // 2.7
                      style: heading(size: 15, colour: AppColors.text)),  // 2.7
                ),  // 2.7
                if (_animating) ...[  // 2.7
                  IconButton(  // 2.7
                    tooltip: 'Previous frame',  // 2.7
                    color: AppColors.cyan,  // 2.7
                    onPressed: () => _selectFrame(_frameIdx - 1),  // 2.7
                    icon: const Icon(Icons.skip_previous_rounded),  // 2.7
                  ),  // 2.7
                  SizedBox(  // 2.7
                    width: 40,  // 2.7
                    height: 40,  // 2.7
                    child: IconButton.filled(  // 2.7
                      tooltip: _framesPlaying ? 'Pause' : 'Play the frames',  // 2.7
                      onPressed: _toggleFrames,  // 2.7
                      style: IconButton.styleFrom(  // 2.7
                        minimumSize: const Size(40, 40),  // 2.7
                        padding: EdgeInsets.zero,  // 2.7
                        backgroundColor: AppColors.orange,  // 2.7
                        foregroundColor: AppColors.onAccent,  // 2.7
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),  // 2.7
                      ),  // 2.7
                      icon: Icon(_framesPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),  // 2.7
                    ),  // 2.7
                  ),  // 2.7
                  IconButton(  // 2.7
                    tooltip: 'Next frame',  // 2.7
                    color: AppColors.cyan,  // 2.7
                    onPressed: () => _selectFrame(_frameIdx + 1),  // 2.7
                    icon: const Icon(Icons.skip_next_rounded),  // 2.7
                  ),  // 2.7
                ],  // 2.7
              ],  // 2.7
            ),  // 2.7
            if (!_animating)  // 2.7
              const Text('One frame. Add a frame to make an animation for the dragon.',  // 2.7
                  style: TextStyle(color: AppColors.mutedText, fontSize: 12.5)),  // 2.7
            if (_animating) ...[  // 2.7
              const SizedBox(height: 4),  // 2.7
              SizedBox(  // 2.7
                height: 56,  // 2.7
                child: ListView.separated(  // 2.7
                  scrollDirection: Axis.horizontal,  // 2.7
                  itemCount: n,  // 2.7
                  separatorBuilder: (_, __) => const SizedBox(width: 6),  // 2.7
                  itemBuilder: (context, i) => GestureDetector(  // 2.7
                    onTap: () => _selectFrame(i),  // 2.7
                    child: Column(  // 2.7
                      children: [  // 2.7
                        Container(  // 2.7
                          width: 40,  // 2.7
                          height: 40,  // 2.7
                          decoration: BoxDecoration(  // 2.7
                            shape: BoxShape.circle,  // 2.7
                            border: Border.all(  // 2.7
                                color: i == _frameIdx ? AppColors.orange : AppColors.border,  // 2.7
                                width: 2),  // 2.7
                          ),  // 2.7
                          child: ClipOval(  // 2.7
                            child: CustomPaint(  // 2.7
                              size: const Size(36, 36),  // 2.7
                              painter: _PreviewPainter(i == _frameIdx ? g : _frames![i]),  // 2.7
                            ),  // 2.7
                          ),  // 2.7
                        ),  // 2.7
                        Text('${i + 1}',  // 2.7
                            style: TextStyle(  // 2.7
                                fontSize: 10.5,  // 2.7
                                color: i == _frameIdx ? AppColors.orange : AppColors.mutedText)),  // 2.7
                      ],  // 2.7
                    ),  // 2.7
                  ),  // 2.7
                ),  // 2.7
              ),  // 2.7
              Row(  // 2.7
                children: [  // 2.7
                  const Expanded(child: FieldLabel('Frame time')),  // 2.7
                  IconButton(  // 2.7
                    tooltip: '10 ms shorter',  // 2.7
                    color: AppColors.orange,  // 2.7
                    onPressed: _frameMs <= 20 ? null : () => _setFrameMs(_frameMs - 10),  // 2.7
                    icon: const Icon(Icons.remove_rounded),  // 2.7
                  ),  // 2.7
                  SizedBox(  // 2.7
                    width: 70,  // 2.7
                    child: Text('$_frameMs ms',  // 2.7
                        textAlign: TextAlign.center,  // 2.7
                        style: heading(size: 15, colour: AppColors.text)),  // 2.7
                  ),  // 2.7
                  IconButton(  // 2.7
                    tooltip: '10 ms longer',  // 2.7
                    color: AppColors.orange,  // 2.7
                    onPressed: _frameMs >= 1000 ? null : () => _setFrameMs(_frameMs + 10),  // 2.7
                    icon: const Icon(Icons.add_rounded),  // 2.7
                  ),  // 2.7
                ],  // 2.7
              ),  // 2.7
              Text(  // 2.7
                n <= maxF  // 2.7
                    ? '$n frames · $bytes bytes · fits'  // 2.7
                    : '$n frames · $bytes bytes · too many frames - will keep $maxF when sent',  // 2.7 was: too big for this prop - will keep N frames when sent
                style: TextStyle(  // 2.7
                    color: n <= maxF ? AppColors.subtitleText : AppColors.orange,  // 2.7
                    fontSize: 12.5),  // 2.7
              ),  // 2.7
            ],  // 2.7
            const SizedBox(height: 8),  // 2.7
            Row(  // 2.7
              children: [  // 2.7
                Expanded(  // 2.7
                  child: SecondaryButton(  // 2.7
                    label: 'Copy frame',  // 2.7
                    icon: Icons.copy_all_rounded,  // 2.7
                    onPressed: () => _addFrame(blank: false),  // 2.7
                  ),  // 2.7
                ),  // 2.7
                const SizedBox(width: 8),  // 2.7
                Expanded(  // 2.7
                  child: SecondaryButton(  // 2.7
                    label: 'Blank frame',  // 2.7
                    icon: Icons.add_box_outlined,  // 2.7
                    onPressed: () => _addFrame(blank: true),  // 2.7
                  ),  // 2.7
                ),  // 2.7
                if (_animating) ...[  // 2.7
                  const SizedBox(width: 8),  // 2.7
                  Expanded(  // 2.7
                    child: SecondaryButton(  // 2.7
                      label: 'Delete',  // 2.7
                      icon: Icons.delete_outline_rounded,  // 2.7
                      danger: true,  // 2.7
                      onPressed: _deleteFrame,  // 2.7
                    ),  // 2.7
                  ),  // 2.7
                ],  // 2.7
              ],  // 2.7
            ),  // 2.7
          ],  // 2.7
        ),  // 2.7
      ),  // 2.7
    );  // 2.7
  }  // 2.7

  String get _status {
    if (sent && saved) return 'Sent to the prop and saved in My Patterns';
    if (sent) return 'Sent to the prop. Not saved in My Patterns.';
    if (saved) return 'Find it in Patterns › My Patterns';
    if (name == _untitled) return 'You will be asked for a name. Saves in Patterns › My Patterns';
    return 'Saves as $name.bmp in Patterns › My Patterns';
  }

  @override
  Widget build(BuildContext context) {
    final viewTo = (off + viewCols - 1) % g.cols + 1;
    // The back arrow: ask about unsaved changes first (see _leave)
    return PopScope(
      canPop: !(edited && !saved),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
      appBar: PagesAppBar(doleading: true, ptitle: 'Image editor'),
      body: SafeArea(
        child: ListView(
          controller: _scroll,
          physics: _lockScroll
              ? const NeverScrollableScrollPhysics()
              : const ClampingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          children: [
            // Name, size, and the image's own buttons
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: heading(size: 16, colour: AppColors.text)),
                      Text('$propLabel · ${g.leds} × ${g.cols} · upload $_uploadKb', // was without the upload size
                          style: const TextStyle(
                              color: AppColors.subtitleText, fontSize: 12.5)),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More',
                  icon: const Icon(Icons.more_vert_rounded, color: AppColors.orange),
                  color: AppColors.surface,
                  onSelected: (v) {
                    if (v == 'rename') _rename();
                    if (v == 'sharpen') _sharpen();
                    if (v == 'cleardark') _clearDark(); // 2.7
                    if (v == 'rotate') _rotate(); // 2.7
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'rename',
                      child: Row(children: [
                        Icon(Icons.edit_rounded, color: AppColors.orange, size: 20),
                        SizedBox(width: 12),
                        Text('Rename'),
                      ]),
                    ),
                    PopupMenuItem(
                      value: 'sharpen',
                      child: Row(children: [
                        Icon(Icons.auto_fix_high_rounded, color: AppColors.orange, size: 20),
                        SizedBox(width: 12),
                        Text('Sharpen colours'),
                      ]),
                    ),
                    PopupMenuItem( // 2.7
                      value: 'cleardark', // 2.7
                      child: Row(children: [ // 2.7
                        Icon(Icons.dark_mode_outlined, color: AppColors.orange, size: 20), // 2.7
                        SizedBox(width: 12), // 2.7
                        Text('Reduce black noise'), // 2.7
                      ]), // 2.7
                    ), // 2.7
                    PopupMenuItem( // 2.7
                      value: 'rotate', // 2.7
                      child: Row(children: [ // 2.7
                        Icon(Icons.rotate_right_rounded, color: AppColors.orange, size: 20), // 2.7
                        SizedBox(width: 12), // 2.7
                        Text('Rotate or flip'), // 2.7
                      ]), // 2.7
                    ), // 2.7
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                IconButton(
                  tooltip: 'Undo',
                  onPressed: _undo.isEmpty ? null : _undoLast,
                  color: AppColors.orange,
                  disabledColor: _gridLines,
                  icon: const Icon(Icons.undo_rounded),
                ),
                IconButton(
                  tooltip: 'Redo',
                  onPressed: _redo.isEmpty ? null : _redoLast,
                  color: AppColors.orange,
                  disabledColor: _gridLines,
                  icon: const Icon(Icons.redo_rounded),
                ),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: _newImage,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('New image'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.orange,
                    backgroundColor: AppColors.orangeLight,
                    side: const BorderSide(color: AppColors.orange),
                    textStyle: heading(size: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _resize,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.text,
                    backgroundColor: AppColors.surfaceRaised,
                    side: const BorderSide(color: AppColors.border),
                    textStyle: heading(size: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Resize'),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // The image
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(_hint,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: tool == _Tool.line || tool == _Tool.text
                                    ? AppColors.cyan
                                    : AppColors.mutedText,
                                fontWeight: tool == _Tool.line || tool == _Tool.text
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              )),
                        ),
                        _HoldButton(
                            icon: Icons.chevron_left_rounded,
                            tooltip: 'Move left',
                            onStep: () => _moveView(-1)),
                        SizedBox(
                          width: 70,
                          child: Text('${off + 1}–$viewTo of ${g.cols}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 11.5, color: AppColors.subtitleText)),
                        ),
                        _HoldButton(
                            icon: Icons.chevron_right_rounded,
                            tooltip: 'Move right',
                            onStep: () => _moveView(1)),
                        const SizedBox(width: 6),
                        _SmallButton(
                          icon: Icons.add_rounded,
                          tooltip: 'Add a column at the end',
                          orange: true,
                          onTap: _addColumn,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(  // zoom
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const Text('Zoom',
                            style: TextStyle(
                                fontSize: 11.5, color: AppColors.subtitleText)),
                        const SizedBox(width: 8),
                        _SmallButton(
                            icon: Icons.zoom_out_rounded,
                            tooltip: 'Zoom out',
                            onTap: () => _zoomBy(-1)),
                        SizedBox(
                          width: 44,
                          child: Text(_zoomLabel,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 12.5, color: AppColors.text)),
                        ),
                        _SmallButton(
                            icon: Icons.zoom_in_rounded,
                            tooltip: 'Zoom in',
                            onTap: () => _zoomBy(1)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    LayoutBuilder(builder: (context, box) {
                      final geo = _GridGeom.fit(
                          box.maxWidth, viewCols, g.leds, _baseViewCols); // was: fit(box.maxWidth, viewCols, g.leds)
                      return Listener(
                        onPointerDown: (e) => _down(e, geo),
                        onPointerMove: (e) => _move(e, geo),
                        onPointerUp: (e) => _up(e, geo, cancelled: false),
                        onPointerCancel: (e) => _up(e, geo, cancelled: true),
                        child: CustomPaint(
                          size: Size(box.maxWidth, geo.height(g.leds)),
                          painter: _GridPainter(
                            grid: g,
                            off: off,
                            viewCols: viewCols,
                            col: col,
                            lineStart: lineStart,
                            geo: geo,
                          ),
                        ),
                      );
                    }),
                    _scrollBar(), // 2.7
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (_isDragon) ...[ // dragon: frames for an animation  // 2.7
              _framesCard(),  // 2.7
              const SizedBox(height: 10),  // 2.7
            ],  // 2.7

            // The LED strip at the selected column, and Play
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('Strip at column ${col + 1} of ${g.cols}',
                              style: const TextStyle(
                                  color: AppColors.subtitleText, fontSize: 12.5)),
                        ),
                        SizedBox(
                          width: 40,
                          height: 40,
                          child: IconButton.filled(
                            tooltip: playing ? 'Pause' : 'Play: step through the columns',
                            onPressed: _togglePlay,
                            style: IconButton.styleFrom(
                              minimumSize: const Size(40, 40),
                              padding: EdgeInsets.zero,
                              backgroundColor: AppColors.orange,
                              foregroundColor: AppColors.onAccent,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text('Speed',
                            style: TextStyle(fontSize: 12, color: AppColors.mutedText)),
                        SizedBox(
                          width: 110,
                          child: Slider(
                            min: 1,
                            max: 10,
                            divisions: 9,
                            value: speed.toDouble(),
                            label: '${speed * 6} columns a second',
                            onChanged: (v) {
                              setState(() => speed = v.round());
                              if (playing) _startTimer();
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 12,
                      child: CustomPaint(
                        painter: _StripPainter([for (int r = 0; r < g.leds; r++) g.at(r, col)]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Tools
            Row(
              children: [
                for (final t in _Tool.values) ...[
                  if (t != _Tool.pencil) const SizedBox(width: 6),
                  Expanded(
                    child: _ToolButton(
                      icon: _toolIcons[t]!,
                      label: _toolNames[t]!,
                      selected: tool == t,
                      onTap: () => _pickTool(t),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),

            // Colours
            Row(
              children: [
                _Swatch(argb: colour, size: 44, selected: false),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    children: [
                      for (int row = 0; row < 2; row++) ...[
                        if (row == 1) const SizedBox(height: 5),
                        Row(
                          children: [
                            for (int i = row * 5; i < row * 5 + 5; i++) ...[
                              if (i != row * 5) const SizedBox(width: 5),
                              Expanded(
                                child: Tooltip(
                                  message: _quickColours[i].$1,
                                  child: _Swatch(
                                    argb: _quickColours[i].$2,
                                    height: 20,
                                    selected: colour == _quickColours[i].$2,
                                    onTap: () => _pickColour(_quickColours[i].$2),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                _SmallButton(
                  icon: Icons.add_rounded,
                  tooltip: 'More colours',
                  size: 44,
                  onTap: _openPalette,
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Send and save
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _send,
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: const Text('Send to prop'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.orange,
                    side: const BorderSide(color: AppColors.orange),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                    textStyle: heading(size: 14.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: saved
                      ? OutlinedButton.icon(
                          onPressed: _save,
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('Saved to My Patterns'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.cyan,
                            backgroundColor: AppColors.cyanDim,
                            side: const BorderSide(color: AppColors.cyan),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            textStyle: heading(size: 15),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        )
                      : ElevatedButton.icon(
                          onPressed: _save,
                          icon: const Icon(Icons.star_rounded, size: 18),
                          label: const Text('Save to My Patterns'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            textStyle: heading(size: 15),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(_status,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.subtitleText, fontSize: 12.5)),
          ],
        ),
      ),
      ), // Scaffold
    ); // PopScope
  }
}

// --------------------------------------------------------------- the grid

/// Sizes for drawing the image: a ruler on top, the pixels, triangles below.
class _GridGeom {
  _GridGeom(this.cellW, this.cellH, [this.gap = 1]); // 2.7 gap added
  final double cellW, cellH;
  final double gap; // 2.7 line between pixels: 1, or 0 when the pixels are too small for lines
  static const double rulerH = 16, marksH = 10;

  /// Cells fill the width; very tall strips get shorter cells so the image
  /// stays under about 380 pixels high.
  /// Zoomed in ([viewCols] fewer than [baseCols], the columns shown at 1x):
  /// the 1x cell is scaled up by the same amount both ways, so the picture
  /// keeps its shape and just gets bigger. At 1x this is exactly as before.
  /// Zoomed out (Fit, 0.5x): square pixels, unless that is taller than at 1x;  // 2.7
  /// very wide images are drawn at least about 120 high so they can be seen.  // 2.7
  factory _GridGeom.fit(double width, int viewCols, int leds, int baseCols) {
    final wBase = (width - (baseCols + 1)) / baseCols;
    final hBase = math.max(1.5, math.min(wBase, (380 - (leds + 1)) / leds));
    final w = (width - (viewCols + 1)) / viewCols;
    if (viewCols > baseCols) { // 2.7 zoomed out
      final double pitch = (width - 1) / viewCols; // 2.7 one pixel and its line
      final double gap = pitch < 3 ? 0 : 1; // 2.7
      final double hMax = hBase + 1; // 2.7 the height at 1x
      final double ph = math.max(math.min(hMax, pitch), math.min(hMax, 120 / leds)); // 2.7
      return _GridGeom(pitch - gap, ph - gap, gap); // 2.7
    } // 2.7
    return _GridGeom(w, hBase * w / wBase); // was: _GridGeom(w, h) with w for baseCols
  }

  double height(int leds) => rulerH + leds * (cellH + gap) + 1 + marksH;
}

class _GridPainter extends CustomPainter {
  _GridPainter({
    required this.grid,
    required this.off,
    required this.viewCols,
    required this.col,
    required this.lineStart,
    required this.geo,
  });

  final PixelGrid grid;
  final int off, viewCols, col;
  final (int, int)? lineStart;
  final _GridGeom geo;

  @override
  void paint(Canvas canvas, Size size) {
    final cw = geo.cellW, ch = geo.cellH, top = _GridGeom.rulerH;
    final double gap = geo.gap; // 2.7 was always 1
    final double pw = cw + gap, ph = ch + gap; // 2.7 one pixel and its line
    final gridH = grid.leds * ph + 1; // 2.7
    final width = viewCols * pw + 1; // 2.7
    // 2.7 Ruler numbers: every 10 columns, or fewer when they would overlap
    final int every = [10, 20, 50, 100, 200, 500, 1000] // 2.7
        .firstWhere((n) => n * pw >= 28, orElse: () => 2000); // 2.7
    final fill = Paint();

    // Lines between the pixels. Zoomed out (small cells) they are black, like
    // LEDs that are off, so pictures don't look washed out; zoomed in they stay
    // grey so each pixel can be seen.  // 2.7 was always _gridLines
    final Color lines = (cw < 8 || ch < 8) ? Colors.black : _gridLines; // 2.7
    canvas.drawRect(Rect.fromLTWH(0, top, width, gridH), fill..color = lines); // 2.7

    int selIdx = -1;
    for (int i = 0; i < viewCols; i++) {
      final c = (off + i) % grid.cols;
      if (c == col) selIdx = i;
      final x = 1 + i * pw; // 2.7
      for (int r = 0; r < grid.leds; r++) {
        final int argb = grid.at(r, c); // 2.7
        if (argb == PixelGrid.off && lines == Colors.black) continue; // 2.7 already black behind: quicker
        fill.color = Color(argb); // 2.7
        if (gap == 0) { // 2.7 no lines: same-coloured neighbours in one go, and no thin seams
          int end = r + 1; // 2.7
          while (end < grid.leds && grid.at(end, c) == argb) { // 2.7
            end++; // 2.7
          } // 2.7
          canvas.drawRect(Rect.fromLTRB(x, top + 1 + r * ph, // 2.7
              math.min(x + pw + 0.5, width), math.min(top + 1 + end * ph + 0.5, top + gridH)), fill); // 2.7
          r = end - 1; // 2.7
          continue; // 2.7
        } // 2.7
        canvas.drawRect(Rect.fromLTWH(x, top + 1 + r * ph, cw, ch), fill); // 2.7
      }

      // Ruler: "Start" at column 1, a number every 10 columns (more when tiny)
      if (c == 0) {
        final orange = Paint()
          ..color = AppColors.orange
          ..strokeWidth = 2;
        canvas.drawLine(Offset(x - 0.5, 0), Offset(x - 0.5, top), orange);
        if (i > 0) {
          canvas.drawLine(Offset(x - 0.5, top), Offset(x - 0.5, top + gridH),
              orange..strokeWidth = 1);
        }
        _label(canvas, 'Start', Offset(x + 2, 1), AppColors.orange, bold: true);
      } else if ((c + 1) % every == 0) {
        canvas.drawLine(Offset(x - 0.5, 0), Offset(x - 0.5, top - 2),
            Paint()..color = AppColors.mutedText);
        _label(canvas, '${c + 1}', Offset(x + 2, 1), AppColors.mutedText);
      }
      final ls = lineStart;
      if (ls != null && ls.$2 == c) {
        canvas.drawRect(
            Rect.fromLTWH(x - 1, top + ls.$1 * ph, cw + 2, ch + 2),
            Paint()
              ..color = AppColors.cyan
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2);
      }
    }

    // Triangles above and below the selected column
    if (selIdx >= 0) {
      final cx = 1 + selIdx * pw + cw / 2; // 2.7
      final cyan = Paint()..color = AppColors.cyan;
      canvas.drawPath(
          Path()
            ..moveTo(cx - 4, top - 6)
            ..lineTo(cx + 4, top - 6)
            ..lineTo(cx, top)
            ..close(),
          cyan);
      final b = top + gridH + 2;
      canvas.drawPath(
          Path()
            ..moveTo(cx, b)
            ..lineTo(cx + 4, b + 6)
            ..lineTo(cx - 4, b + 6)
            ..close(),
          cyan);
    }
  }

  void _label(Canvas canvas, String text, Offset at, Color colour, {bool bold = false}) {
    final tp = TextPainter(
      text: TextSpan(
          text: text,
          style: TextStyle(
              fontSize: 9,
              color: colour,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at);
    tp.dispose();
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) => true;
}

/// The LEDs of one column, as round lights.
class _StripPainter extends CustomPainter {
  _StripPainter(this.colours);
  final List<int> colours;

  @override
  void paint(Canvas canvas, Size size) {
    final n = colours.length;
    if (n == 0) return;
    final step = size.width / n;
    final d = math.min(size.height, step * 0.8);
    for (int i = 0; i < n; i++) {
      final lit = colours[i] != PixelGrid.off;
      final c = Offset(step * i + step / 2, size.height / 2);
      if (lit && d > 3) {
        canvas.drawCircle(
            c,
            d * 0.75,
            Paint()
              ..color = Color(colours[i]).withValues(alpha: 0.35)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
      }
      canvas.drawCircle(c, d / 2,
          Paint()..color = lit ? Color(colours[i]) : AppColors.surfaceRaised);
    }
  }

  @override
  bool shouldRepaint(covariant _StripPainter old) => true;
}

// ------------------------------------------------------------ small parts

class _Swatch extends StatelessWidget {
  const _Swatch(
      {required this.argb, required this.selected, this.size, this.height, this.onTap});
  final int argb;
  final bool selected;
  final double? size, height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: size,
      height: size ?? height,
      decoration: BoxDecoration(
        color: Color(argb),
        borderRadius: BorderRadius.circular(size != null && size! > 30 ? 10 : 6),
        border: Border.all(color: Colors.white, width: selected || (size ?? 0) > 30 ? 2 : 1),
        boxShadow: selected
            ? const [BoxShadow(color: AppColors.cyan, spreadRadius: 2)]
            : null,
      ),
    );
    if (onTap == null) return box;
    return GestureDetector(onTap: onTap, child: box);
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton(
      {required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.cyan : AppColors.text;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? AppColors.cyanDim : AppColors.surfaceRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: selected ? AppColors.cyan : AppColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: fg),
                const SizedBox(height: 3),
                Text(label,
                    maxLines: 1,
                    style: TextStyle(fontSize: 10.5, color: fg, height: 1)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton(
      {required this.icon,
      required this.tooltip,
      required this.onTap,
      this.orange = false,
      this.size});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool orange;
  final double? size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: orange ? AppColors.orangeLight : AppColors.surfaceRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(size != null ? 10 : 8),
          side: BorderSide(color: orange ? AppColors.orange : AppColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(size != null ? 10 : 8),
          onTap: onTap,
          child: SizedBox(
            width: size ?? 36,
            height: size ?? 32,
            child: Icon(icon, size: 18, color: AppColors.orange),
          ),
        ),
      ),
    );
  }
}

/// An arrow button: one step per tap, and keeps going while held.
class _HoldButton extends StatefulWidget {
  const _HoldButton({required this.icon, required this.tooltip, required this.onStep});
  final IconData icon;
  final String tooltip;
  final VoidCallback onStep;

  @override
  State<_HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<_HoldButton> {
  Timer? _wait, _repeat;

  void _stop() {
    _wait?.cancel();
    _repeat?.cancel();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: GestureDetector(
        onTapDown: (_) {
          _stop();
          _wait = Timer(const Duration(milliseconds: 400), () {
            _repeat = Timer.periodic(
                const Duration(milliseconds: 70), (_) => widget.onStep());
          });
        },
        onTapUp: (_) => _stop(),
        onTapCancel: _stop,
        onTap: widget.onStep,
        child: Container(
          width: 36,
          height: 32,
          decoration: BoxDecoration(
            color: AppColors.surfaceRaised,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Icon(widget.icon, size: 20, color: AppColors.orange),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ text dialog

class _TextChoice {
  _TextChoice(this.text, this.size, this.family, this.style);
  final String text;
  final int size;
  final String family, style;
}

class _TextDialog extends StatefulWidget {
  const _TextDialog({
    required this.text,
    required this.size,
    required this.family,
    required this.style,
    required this.colour,
    required this.maxRows,
    required this.cols,
    this.row,
  });
  final String text, family, style;
  final int size, colour, maxRows, cols;
  final int? row; // where it will go, if already tapped

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final TextEditingController _ctl = TextEditingController(text: widget.text);
  late int size = widget.size;
  late String family = widget.family, style = widget.style;
  TextMask mask = TextMask.empty;
  int _ask = 0;

  @override
  void initState() {
    super.initState();
    _update();
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _update() async {
    final n = ++_ask;
    final m = await buildTextMask(_ctl.text, family, style, size);
    if (mounted && n == _ask) setState(() => mask = m);
  }

  @override
  Widget build(BuildContext context) {
    final space = widget.row == null ? widget.maxRows : widget.maxRows - widget.row!;
    return AlertDialog(
      title: const Text('Add text'),
      scrollable: true,
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FieldLabel('Text'),
            TextField(
              controller: _ctl,
              autofocus: true,
              decoration: fieldDecoration(hint: 'e.g. HELLO'),
              onChanged: (_) => _update(),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(child: FieldLabel('Size')),
                Text('$size LEDs high',
                    style: const TextStyle(fontSize: 13, color: AppColors.text)),
              ],
            ),
            Slider(
              min: 1,
              max: 128,
              divisions: 127,
              value: size.toDouble(),
              label: '$size',
              onChanged: (v) {
                setState(() => size = v.round());
                _update();
              },
            ),
            const FieldLabel('Font'),
            Container(
              height: 140,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: ListView(
                children: [
                  for (final f in kTextFonts)
                    InkWell(
                      onTap: () {
                        setState(() => family = f.$1);
                        _update();
                      },
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        color: family == f.$1 ? AppColors.cyanDim : null,
                        child: Text(
                          f.$2,
                          style: _fontSample(f.$1).copyWith(
                              color: family == f.$1 ? AppColors.cyan : AppColors.text),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const FieldLabel('Style'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in kTextStyles)
                  choiceChip(
                    label: s,
                    selected: style == s,
                    onTap: () {
                      setState(() => style = s);
                      _update();
                    },
                  ),
              ],
            ),
            if (mask.w > 0) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SizedBox(
                  height: math.min(mask.h, 36) * 3.0,
                  child: CustomPaint(
                    painter: _MaskPainter(mask, widget.colour),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text('${mask.h == 0 ? size : mask.h} LEDs high · uses ${mask.w} of ${widget.cols} columns',
                style: const TextStyle(color: AppColors.subtitleText, fontSize: 13)),
            if (size < 7)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('Under 7 LEDs some letters lose detail.',
                    style: TextStyle(color: AppColors.orange, fontSize: 13)),
              ),
            if (mask.h > space)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                    'Taller than the space below: the bottom will be cut off (the image is ${widget.maxRows} LEDs high).',
                    style: const TextStyle(color: _danger, fontSize: 13)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel')),
        TextButton(
            onPressed: () =>
                Navigator.of(context).pop(_TextChoice(_ctl.text, size, family, style)),
            child: const Text('Add')),
      ],
    );
  }

  TextStyle _fontSample(String family) {
    if (family == 'Pixel') {
      return GoogleFonts.getFont('Press Start 2P', fontSize: 11);
    }
    return GoogleFonts.getFont(family, fontSize: 17);
  }
}

/// The text preview: the first 36 rows and 90 columns, 2-pixel dots.
class _MaskPainter extends CustomPainter {
  _MaskPainter(this.mask, this.colour);
  final TextMask mask;
  final int colour;

  @override
  void paint(Canvas canvas, Size size) {
    final rows = math.min(mask.h, 36), cols = math.min(mask.w, 90);
    final on = Paint()..color = Color(colour);
    final shadow = Paint()..color = Color(dimColour(colour));
    final dark = Paint()..color = AppColors.surfaceRaised;
    for (int y = 0; y < rows; y++) {
      for (int x = 0; x < cols; x++) {
        final v = mask.grid[y][x];
        canvas.drawRect(Rect.fromLTWH(x * 3.0, y * 3.0, 2, 2),
            v == 1 ? on : (v == 2 ? shadow : dark));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MaskPainter old) => true;
}

// ------------------------------------------------------- New image screen

/// Dragon only. Asks how to fit a pattern that isn't the dragon size.          // 2.7
/// true: fit the LEDs side and cut off the rest; false: stretch to fit;        // 2.7
/// null: cancelled.                                                            // 2.7
Future<bool?> askDragonFit(BuildContext context, String name, int w, int h) {  // 2.7
  return showDialog<bool>(                                                      // 2.7
    context: context,                                                           // 2.7
    builder: (context) => AlertDialog(                                          // 2.7
      title: const Text('Fit to the dragon'),                                   // 2.7
      content: Text('"$name" is $w x $h. Dragon images are $_dragonSize x $_dragonSize. How should it fit?'), // 2.7
      actions: [                                                                // 2.7
        TextButton(                                                             // 2.7
            onPressed: () => Navigator.of(context).pop(),                       // 2.7
            child: const Text('Cancel')),                                       // 2.7
        TextButton(                                                             // 2.7
            onPressed: () => Navigator.of(context).pop(true),                   // 2.7
            child: const Text('Fit height, cut the rest')),                     // 2.7
        TextButton(                                                             // 2.7
            onPressed: () => Navigator.of(context).pop(false),                  // 2.7
            child: const Text('Stretch to fit')),                               // 2.7
      ],                                                                        // 2.7
    ),                                                                          // 2.7
  );                                                                            // 2.7
}                                                                               // 2.7
/// Dragon only. The bytes to send for [pattern]: fitted to the dragon size the // 2.7
/// way the user picks if it isn't already, then always sent as a 71 x 71       // 2.7
/// 8-bit BMP (dragonBmp8). The file on the phone is not changed. null:         // 2.7
/// cancelled or the file could not be read.                                    // 2.7
Future<Uint8List?> dragonPatternBytes(BuildContext context, File pattern) async { // 2.7
  final bytes = await pattern.readAsBytes();                                    // 2.7
  final int? animN = dragonAnimFrameCount(bytes); // animation: sent unchanged  // 2.7
  if (animN != null) {  // 2.7
    final int maxFrames = maxDragonAnimFrames();  // 2.7
    if (animN <= maxFrames) return bytes;  // 2.7
    if (!context.mounted) return null;  // 2.7
    if (maxFrames < 2) {  // 2.7
      await showDialog<void>(  // 2.7
        context: context,  // 2.7
        builder: (context) => AlertDialog(  // 2.7
          title: const Text('No room for the animation'),  // 2.7
          content: const Text('This prop has no room for an animation right now. Delete some patterns and try again.'),  // 2.7
          actions: [  // 2.7
            TextButton(  // 2.7
                onPressed: () => Navigator.of(context).pop(),  // 2.7
                child: const Text('OK')),  // 2.7
          ],  // 2.7
        ),  // 2.7
      );  // 2.7
      return null;  // 2.7
    }  // 2.7
    final keep = await showDialog<bool>(  // 2.7
      context: context,  // 2.7
      builder: (context) => AlertDialog(  // 2.7
        title: const Text('Too many frames'),  // 2.7
        content: Text('This animation has $animN frames, but up to $maxFrames can be sent to this prop. '  // 2.7 was: this prop takes up to (the limit can be the app's)
            'Keep $maxFrames evenly spread frames? Each frame is shown longer, so it runs for about the same time.'),  // 2.7
        actions: [  // 2.7
          TextButton(  // 2.7
              onPressed: () => Navigator.of(context).pop(false),  // 2.7
              child: const Text('Cancel')),  // 2.7
          TextButton(  // 2.7
              onPressed: () => Navigator.of(context).pop(true),  // 2.7
              child: Text('Keep $maxFrames frames')),  // 2.7
        ],  // 2.7
      ),  // 2.7
    );  // 2.7
    if (keep != true) return null;  // 2.7
    return dragonAnimKeepFrames(bytes, maxFrames);  // 2.7
  }  // 2.7
  final dims = await pictureSize(bytes);                                        // 2.7
  if (dims == null) return bytes;                                               // 2.7 not a picture: send as it is
  if (dims.$1 == _dragonSize && dims.$2 == _dragonSize) return dragonBmp8(bytes); // 2.7 already dragon size: 8-bit, pixels as they are (was: return bytes)
  if (!context.mounted) return null;                                            // 2.7
  final chop = await askDragonFit(context, pattern.path.split('/').last, dims.$1, dims.$2); // 2.7
  if (chop == null) return null;                                                // 2.7
  final g = await gridFromPatternFileDragon(bytes, _dragonSize, chop: chop);    // 2.7
  if (g == null) return null;                                                   // 2.7
  return dragonBmp8(encodePatternBmp(g));                                       // 2.7 8-bit (was: return encodePatternBmp(g))
}                                                                               // 2.7
// ---- Dragon animation from a GIF (prop type 'd' only) ----  // 2.7

const int _defaultUploadLimit = 30000; // bytes per upload for a prop that hasn't sent {-u (old firmware): 5 frames at 71 x 71 (was 7 at 64 x 64)
const int _maxAnimFrames = 50; // 2.7 the app's own limit for a dragon animation
const int _animHeaderBytes = 1078; // file and info headers + 256-entry colour table  // 2.7
const int _animFrameBytes = dragonAnimFrameBytes; // one 71 x 71 frame at 8 bits, rows padded to 72: 5,112 (was 4096 for 64 x 64)

/// Most animation frames this prop takes: (limit - 1078) / 5112, from the  // 2.7
/// {-u reply this connection, or 30,000 bytes (5 frames) if it hasn't sent one.  // 2.7
/// Never more than _maxAnimFrames, however much room the prop has.  // 2.7
int maxDragonAnimFrames() {  // 2.7
  final int limit = Constants.propUploadLimit ?? _defaultUploadLimit;  // 2.7
  final int fits = math.max(0, (limit - _animHeaderBytes) ~/ _animFrameBytes);  // 2.7
  return math.min(fits, _maxAnimFrames);  // 2.7 was just what fits
}  // 2.7

/// A GIF turned into dragon frames (each 71 x 71).  // 2.7
class _DragonAnim {  // 2.7
  _DragonAnim(this.frames, this.frameMs);  // 2.7
  final List<PixelGrid> frames;  // 2.7
  int frameMs;  // 2.7
}  // 2.7

/// What the "Animated GIF" start gives back: an animation, or (a GIF with  // 2.7
/// one frame) a still dragon image.  // 2.7
class _GifResult {  // 2.7
  _GifResult({this.anim, this.still, this.srcName});  // 2.7
  final String? srcName; // 2.7 name guessed from the GIF's file name
  final _DragonAnim? anim;  // 2.7
  final PixelGrid? still;  // 2.7
}  // 2.7

/// 2.7 Dragon: makes everything outside the chosen circle black (the corners of  // 2.7
/// the square). Pixels the circle's edge passes through are kept, so the tip  // 2.7
/// LEDs lose nothing.  // 2.7
PixelGrid _onlyCircle(PixelGrid g) {  // 2.7
  final double cx = g.cols / 2, cy = g.leds / 2, rad = math.min(cx, cy);  // 2.7
  for (int r = 0; r < g.leds; r++) {  // 2.7
    for (int c = 0; c < g.cols; c++) {  // 2.7
      // The part of the pixel nearest the middle  // 2.7
      final double dx = math.max(0.0, (c + 0.5 - cx).abs() - 0.5);  // 2.7
      final double dy = math.max(0.0, (r + 0.5 - cy).abs() - 0.5);  // 2.7
      if (dx * dx + dy * dy >= rad * rad) g.set(r, c, 0xFF000000);  // 2.7
    }  // 2.7
  }  // 2.7
  return g;  // 2.7
}  // 2.7

/// Picks a GIF, has the user place the dragon circle once on frame 1 (the  // 2.7
/// dragon photo page), then decodes every frame with Flutter's own codec and  // 2.7
/// fits each to 71 x 71 with that same circle. One frame: a still image.  // 2.7
/// null: cancelled or unreadable.  // 2.7
Future<_GifResult?> _loadGifAnimation(BuildContext context) async {  // 2.7
  void say(String text) {  // 2.7
    if (context.mounted) {  // 2.7
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));  // 2.7
    }  // 2.7
  }  // 2.7
  final picked = await FilePicker.platform.pickFiles(  // 2.7
      type: FileType.custom, allowedExtensions: ['gif'], withData: true);  // 2.7
  if (picked == null || picked.files.isEmpty) return null;  // 2.7
  Uint8List? bytes = picked.files.first.bytes;  // 2.7
  final String? path = picked.files.first.path;  // 2.7
  if (bytes == null && path != null) bytes = await File(path).readAsBytes();  // 2.7
  if (bytes == null) {  // 2.7
    say('Could not read that GIF.');  // 2.7
    return null;  // 2.7
  }  // 2.7
  final Uint8List gif = bytes;  // 2.7
  final String? srcName = _nameFromFile(picked.files.first.name); // 2.7
  // Decode no bigger than needed for 71 x 71 (saves memory on big GIFs)  // 2.7
  final dims = await pictureSize(gif);  // 2.7
  int? tw, th;  // 2.7
  if (dims != null && math.max(dims.$1, dims.$2) > 480) {  // 2.7
    final double s = 480 / math.max(dims.$1, dims.$2);  // 2.7
    tw = math.max(1, (dims.$1 * s).round());  // 2.7
    th = math.max(1, (dims.$2 * s).round());  // 2.7
  }  // 2.7
  ui.Codec codec;  // 2.7
  try {  // 2.7
    codec = await ui.instantiateImageCodec(gif, targetWidth: tw, targetHeight: th);  // 2.7
  } catch (_) {  // 2.7
    say('Could not read that GIF.');  // 2.7
    return null;  // 2.7
  }  // 2.7
  final int n = codec.frameCount;  // 2.7
  codec.dispose();  // 2.7
  // Place the circle once, on frame 1 (a one-frame GIF: the normal still page)  // 2.7
  if (!context.mounted) return null;  // 2.7
  if (n < 2) {  // 2.7
    final still = await Navigator.of(context).push<PixelGrid>(MaterialPageRoute(  // 2.7
        builder: (_) => _PhotoSizePage(bytes: gif, leds: _dragonSize, dragon: true)));  // 2.7
    return still == null ? null : _GifResult(still: still, srcName: srcName);  // 2.7
  }  // 2.7
  final crop = await Navigator.of(context).push<Object?>(MaterialPageRoute(  // 2.7
      builder: (_) => _PhotoSizePage(  // 2.7
          bytes: gif, leds: _dragonSize, dragon: true, cropOnly: true)));  // 2.7
  if (crop is! (double, double, double, double)) return null;  // 2.7
  final (x0, y0, x1, y1) = crop;  // 2.7
  // Every frame, fitted with the same circle as it is decoded  // 2.7
  final frames = <PixelGrid>[];  // 2.7
  final durations = <int>[];  // 2.7
  try {  // 2.7
    codec = await ui.instantiateImageCodec(gif, targetWidth: tw, targetHeight: th);  // 2.7
    try {  // 2.7
      for (int i = 0; i < n; i++) {  // 2.7
        final fi = await codec.getNextFrame();  // 2.7
        durations.add(fi.duration.inMilliseconds);  // 2.7
        final data = await fi.image.toByteData(format: ui.ImageByteFormat.rawRgba);  // 2.7
        if (data != null) {  // 2.7
          final pic = RgbaPicture(fi.image.width, fi.image.height, data);  // 2.7
          frames.add(_onlyCircle(gridFromCrop(pic, _dragonSize, _dragonSize, x0, y0, x1, y1,  // 2.7 _onlyCircle: no corners
              blackOutside: true)));  // 2.7
        }  // 2.7
        fi.image.dispose();  // 2.7
      }  // 2.7
    } finally {  // 2.7
      codec.dispose();  // 2.7
    }  // 2.7
  } catch (_) {  // 2.7
    say('Could not read all of that GIF.');  // 2.7
    if (frames.length < 2) return null;  // 2.7
  }  // 2.7
  if (frames.length < 2) {  // 2.7
    say('Could not read that GIF.');  // 2.7
    return null;  // 2.7
  }  // 2.7
  // Frame time: the most common GIF frame duration (0 or under 20: 100 ms)  // 2.7
  final counts = <int, int>{};  // 2.7
  for (final d in durations) {  // 2.7
    counts[d] = (counts[d] ?? 0) + 1;  // 2.7
  }  // 2.7
  int ms = counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;  // 2.7
  if (ms < 20) ms = 100;  // 2.7
  return _GifResult(anim: _DragonAnim(frames, ms.clamp(20, 1000)), srcName: srcName);  // 2.7
}  // 2.7

class _NewImageResult {
  _NewImageResult(this.grid, this.fromFile, {this.anim, this.srcName}); // was: (this.grid, this.fromFile)  // 2.7
  final PixelGrid grid;
  final bool fromFile;
  final String? srcName; // 2.7 name guessed from the file; null: blank, camera or ideas
  final _DragonAnim? anim; // dragon animation from a GIF (not opened in the editor)  // 2.7
}

class NewImagePage extends StatefulWidget {
  const NewImagePage({super.key, required this.leds, required this.propLabel, this.dragon = false}); // 2.7 dragon added
  final int leds;
  final String propLabel;
  final bool dragon; // 2.7 dragon: size fixed, photos fitted whole into the square

  @override
  State<NewImagePage> createState() => _NewImagePageState();
}

class _NewImagePageState extends State<NewImagePage> {
  late final TextEditingController _h = TextEditingController(text: widget.dragon ? '$_dragonSize' : '${widget.leds}'); // 2.7 dragon: fixed
  late final TextEditingController _w = TextEditingController(text: widget.dragon ? '$_dragonSize' : '$_defaultColumns'); // 2.7 dragon: fixed (was final, not late)
  int start = 0; // 0 blank, 1 take a photo, 2 photo or picture, 3 copy of a pattern, 4 ideas, 5 animated GIF (dragon)  // 2.7
  bool busy = false;

  static const _starts = [
    ('Blank', 'All LEDs off (black)'),
    ('Take a photo', 'Use the camera, then choose the size'),
    ('Photo or picture', 'From your phone, then choose the size'),
    ('Copy of a pattern', 'Any pattern on your phone, to change'),
    ('Ideas', 'Made-up patterns from words, shapes and colours'),
    ('Animated GIF', 'An animation for the dragon, from a GIF'),  // 2.7
  ];

  @override
  void dispose() {
    _h.dispose();
    _w.dispose();
    super.dispose();
  }

  void _error(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _create() async {
    final h = widget.dragon ? _dragonSize : int.tryParse(_h.text.trim()); // 2.7 dragon: fixed size
    final w = widget.dragon ? _dragonSize : int.tryParse(_w.text.trim()); // 2.7
    if (h == null || h < 1 || h > 999) {
      _error('Height must be between 1 and 999 LEDs.');
      return;
    }
    if (w == null || w < 1 || w > 5000) {
      _error('Width must be between 1 and 5000 columns.');
      return;
    }
    setState(() => busy = true);
    try {
      PixelGrid? grid;
      String? srcName; // 2.7
      if (start == 0) {
        grid = PixelGrid(h, w);
      } else if (start == 1 || start == 2) {
        // The picker shrinks big photos and turns them the right way up
        final picked = await ImagePicker().pickImage(
          source: start == 1 ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 90,
        );
        if (picked == null || !mounted) return;
        if (start == 2) srcName = _nameFromFile(picked.name); // 2.7 not the camera: its file names mean nothing
        final bytes = await picked.readAsBytes();
        if (!mounted) return;
        grid = await Navigator.of(context).push<PixelGrid>(MaterialPageRoute(
            builder: (_) => _PhotoSizePage(bytes: bytes, leds: h, dragon: widget.dragon))); // 2.7 dragon flag
        if (grid == null) return;
      } else if (start == 5) { // dragon animation from a GIF  // 2.7
        final r = await _loadGifAnimation(context);  // 2.7
        if (r == null || !mounted) return;  // 2.7
        if (r.anim != null) {  // 2.7
          Navigator.of(context).pop(_NewImageResult(r.anim!.frames.first, true, anim: r.anim, srcName: r.srcName));  // 2.7
          return;  // 2.7
        }  // 2.7
        grid = r.still; // one-frame GIF: a normal still dragon image  // 2.7
        srcName = r.srcName; // 2.7
      } else if (start == 4) {
        // The app makes up a few patterns to choose from
        grid = await Navigator.of(context).push<PixelGrid>(MaterialPageRoute(
            builder: (_) => PatternIdeasPage(
                leds: h, cols: w, dragon: widget.dragon, hubRadius: _dragonHubRadius)));
        if (grid == null) return;
      } else {
        final file = await Navigator.of(context).push<File>(
            MaterialPageRoute(builder: (_) => const _PatternPickerPage()));
        if (file == null) return;
        srcName = _nameFromFile(file.path); // 2.7
        if (widget.dragon) {                                            // 2.7 dragon: fitted into the square
          final bytes = await file.readAsBytes();                       // 2.7
          final animFile = dragonAnimFramesFromBytes(bytes); // an animation: all its frames  // 2.7
          if (animFile != null) {  // 2.7
            if (!mounted) return;  // 2.7
            // An old 64 x 64 animation: each frame stretched to the new 71 x 71
            final frames = [for (final f in animFile.$1) gridToDragonSquare(f, _dragonSize)];
            Navigator.of(context).pop(_NewImageResult(frames.first, true,  // 2.7
                anim: _DragonAnim(frames, animFile.$2), srcName: srcName));  // 2.7
            return;  // 2.7
          }  // 2.7
          final dims = await pictureSize(bytes);                        // 2.7
          bool chop = false;                                            // 2.7
          if (dims != null && (dims.$1 != _dragonSize || dims.$2 != _dragonSize)) { // 2.7 not dragon size: ask
            if (!mounted) return;                                       // 2.7
            final c = await askDragonFit(context, file.path.split('/').last, dims.$1, dims.$2); // 2.7
            if (c == null) return;                                      // 2.7 cancelled
            chop = c;                                                   // 2.7
          }                                                             // 2.7
          grid = await gridFromPatternFileDragon(bytes, _dragonSize, chop: chop); // 2.7
        } else {                                                        // 2.7
        grid = await gridFromPatternFile(await file.readAsBytes(), h);
        }                                                               // 2.7
        if (grid == null) _error('Could not read that pattern.');
      }
      if (grid != null && mounted) {
        Navigator.of(context).pop(_NewImageResult(grid, start != 0, srcName: srcName));
      }
    } catch (e) {
      _error('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: 'New image',
      appBar: PagesAppBar(doleading: true, ptitle: 'New image'),
      children: [
        SectionCard(
          title: 'Size',
          icon: Icons.grid_on_rounded,
          subtitle: widget.dragon                                       // 2.7
              ? 'Dragon images are always $_dragonSize x $_dragonSize, the whole spinning circle. The part of a photo you choose is stretched or shrunk to fit.' // 2.7
              : 'Height is how many LEDs your prop has (${widget.propLabel}: ${widget.leds}). Each column is one step of the spin.', // 2.7 was the only text
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const FieldLabel('Height (LEDs)'),
                      TextField(
                        controller: _h,
                        readOnly: widget.dragon, // 2.7 dragon: can't be changed
                        keyboardType: TextInputType.number,
                        decoration: fieldDecoration(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const FieldLabel('Width (columns)'),
                      TextField(
                        controller: _w,
                        readOnly: widget.dragon, // 2.7 dragon: can't be changed
                        keyboardType: TextInputType.number,
                        decoration: fieldDecoration(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (!widget.dragon) // 2.7 not true for the dragon
            const HintText('Wide images loop round in the editor. A copied pattern keeps its own width.'),
          ],
        ),
        SectionCard(
          title: 'Start from',
          icon: Icons.brush_rounded,
          children: [
            for (int i = 0; i < _starts.length; i++)
              if (i != 5 || widget.dragon) // animated GIF: dragon only  // 2.7
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  start == i
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: start == i ? AppColors.cyan : AppColors.mutedText,
                ),
                title: Text(_starts[i].$1),
                subtitle: Text(widget.dragon && i > 0 && i < 4           // 2.7 (4 = ideas: same text)
                    ? (i == 3 ? 'Any pattern on your phone, fitted into the square' : 'Choose the part, it is fitted into the square') // 2.7
                    : _starts[i].$2),                                   // 2.7 was the only text
                onTap: () => setState(() => start = i),
              ),
          ],
        ),
        PrimaryButton(
          label: busy ? 'Working…' : 'Create image',
          icon: Icons.check_rounded,
          onPressed: busy ? null : () => _create(),
        ),
      ],
    );
  }
}


// ------------------------------------------------- choosing a pattern to copy

/// Every pattern folder on the phone, with a preview of each pattern.
/// Opens the pattern picker (every pattern folder, with previews) and returns
/// the pattern tapped, or null. Also used by the sequence editor.
Future<File?> pickPatternFile(BuildContext context, {String title = 'Copy a pattern'}) =>
    Navigator.of(context).push<File>(
        MaterialPageRoute(builder: (_) => _PatternPickerPage(title: title)));

/// The same picker, but several patterns can be ticked (from any folders) and  // 2.7
/// added together with the Add button. Returns them in the order they were  // 2.7
/// ticked, or null if nothing was added. Used by the sequence editor.  // 2.7
Future<List<File>?> pickPatternFiles(BuildContext context, {String title = 'Add patterns'}) =>  // 2.7
    Navigator.of(context).push<List<File>>(  // 2.7
        MaterialPageRoute(builder: (_) => _PatternPickerPage(title: title, multi: true)));  // 2.7

class _PatternPickerPage extends StatefulWidget {
  const _PatternPickerPage({this.title = 'Copy a pattern', this.multi = false}); // 2.7 multi added
  final String title;
  final bool multi; // 2.7 true: tick several, then Add

  @override
  State<_PatternPickerPage> createState() => _PatternPickerPageState();
}

class _PatternPickerPageState extends State<_PatternPickerPage> {
  final List<(String, Directory)> folders = [];
  int sel = 0;
  List<File> files = [];
  bool loading = true;
  final List<File> picked = []; // 2.7 multi: ticked patterns, in the order ticked

  int _pickedAt(File f) => picked.indexWhere((x) => x.path == f.path); // 2.7

  @override
  void initState() {
    super.initState();
    _loadFolders();
  }

  Future<void> _loadFolders() async {
    final docs = await getApplicationDocumentsDirectory();
    final found = <(String, Directory)>[];
    // The same folders as the Patterns tab (everything but sequences)
    final base = Directory('${docs.path}/${Constants.PATTERN_DIRECTORY}');
    if (await base.exists()) {
      await for (final e in base.list()) {
        if (e is Directory) {
          final n = e.uri.pathSegments.where((x) => x.isNotEmpty).last;
          final label = Uri.decodeComponent(n);
          if (label == Constants.SEQUENCE_DIRECTORY) continue;
          // The Patterns tab reads Patterns on Prop from the prop's own folder (added below)
          if (label == Constants.PATTERNS_ON_HOOP) continue;
          found.add((label, e));
        }
      }
    }
    int rank(String n) => n == Constants.MY_PATTERNS
        ? 0
        : n == Constants.RECENTLY_DOWNLOADED
            ? 1
            : 2;
    found.sort((a, b) {
      final r = rank(a.$1) - rank(b.$1);
      return r != 0 ? r : a.$1.toLowerCase().compareTo(b.$1.toLowerCase());
    });
    // Patterns already on the connected prop
    if (Constants.chipid_patterns_directory.isNotEmpty) {
      final onProp = Directory('${docs.path}/${Constants.chipid_patterns_directory}');
      if (await onProp.exists()) found.insert(found.isEmpty ? 0 : 1, (Constants.PATTERNS_ON_HOOP, onProp));
    }
    if (!mounted) return;
    setState(() => folders
      ..clear()
      ..addAll(found));
    await _loadFiles(0);
  }

  Future<void> _loadFiles(int i) async {
    setState(() {
      sel = i;
      loading = true;
    });
    final list = <File>[];
    if (i < folders.length) {
      await for (final e in folders[i].$2.list()) {
        if (e is File && e.path.toLowerCase().endsWith('.bmp')) list.add(e);
      }
    }
    list.sort((a, b) => _nameOf(a).toLowerCase().compareTo(_nameOf(b).toLowerCase()));
    if (!mounted) return;
    setState(() {
      files = list;
      loading = false;
    });
  }

  String _nameOf(File f) {
    final base = Uri.decodeComponent(f.uri.pathSegments.last);
    return base.substring(0, base.length - 4);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PagesAppBar(doleading: true, ptitle: widget.title),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                children: [
                  for (int i = 0; i < folders.length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    choiceChip(
                      label: folders[i].$1.replaceAll('_', ' '),
                      selected: sel == i,
                      onTap: () => _loadFiles(i),
                    ),
                  ],
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 2, 14, 8),
              child: Text('Shown the way the editor shows them: LEDs top to bottom, the spin left to right.',
                  style: TextStyle(color: AppColors.subtitleText, fontSize: 12.5)),
            ),
            if (widget.multi) // 2.7
              const Padding( // 2.7
                padding: EdgeInsets.fromLTRB(14, 0, 14, 8), // 2.7
                child: Text('Tap patterns to tick them (from any folders), then Add. They go in the order you tick them.', // 2.7
                    style: TextStyle(color: AppColors.subtitleText, fontSize: 12.5)), // 2.7
              ), // 2.7
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : files.isEmpty
                      ? const Center(
                          child: Text('No patterns in this folder.',
                              style: TextStyle(color: AppColors.mutedText)))
                      : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 120,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 0.8,
                          ),
                          itemCount: files.length,
                          itemBuilder: (context, i) {
                            final f = files[i];
                            final int at = widget.multi ? _pickedAt(f) : -1; // 2.7
                            return InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () { // 2.7 multi: tick / untick
                                if (!widget.multi) {
                                  Navigator.of(context).pop(f);
                                  return;
                                }
                                setState(() {
                                  if (at >= 0) {
                                    picked.removeAt(at);
                                  } else {
                                    picked.add(f);
                                  }
                                });
                              },
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: Stack(fit: StackFit.expand, children: [ // 2.7 room for the tick number
                                    Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: Colors.black,
                                        borderRadius: BorderRadius.circular(8),
                                        border: at >= 0 // 2.7 ticked: orange border
                                            ? Border.all(color: AppColors.orange, width: 2.5)
                                            : Border.all(color: AppColors.border),
                                      ),
                                      // Turned a quarter clockwise: the file's first row
                                      // (played first) ends up on the left
                                      child: RotatedBox(
                                        quarterTurns: 1,
                                        child: PatternThumb(
                                          f,
                                          fit: BoxFit.contain,
                                          filterQuality: FilterQuality.none,
                                          cacheWidth: 256,
                                          errorBuilder: (_, __, ___) => const Icon(
                                              Icons.broken_image_outlined,
                                              color: AppColors.mutedText),
                                        ),
                                      ),
                                    ),
                                    if (at >= 0) // 2.7 its place in the order
                                      Positioned(
                                        top: 4,
                                        right: 4,
                                        child: CircleAvatar(
                                          radius: 11,
                                          backgroundColor: AppColors.orange,
                                          child: Text('${at + 1}',
                                              style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.black)),
                                        ),
                                      ),
                                    ]), // 2.7
                                  ),
                                  const SizedBox(height: 4),
                                  Text(_nameOf(f),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontSize: 12, color: AppColors.text)),
                                ],
                              ),
                            );
                          },
                        ),
            ),
            if (widget.multi) // 2.7 how many are ticked, Clear and Add
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                child: Row(children: [
                  Expanded(
                      child: Text(
                          picked.isEmpty
                              ? 'None ticked'
                              : '${picked.length} ticked',
                          style: const TextStyle(color: AppColors.text))),
                  TextButton(
                      onPressed: picked.isEmpty
                          ? null
                          : () => setState(() => picked.clear()),
                      child: const Text('Clear')),
                  const SizedBox(width: 6),
                  FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: AppColors.orange,
                          foregroundColor: Colors.black),
                      onPressed: picked.isEmpty
                          ? null
                          : () => Navigator.of(context)
                              .pop(List<File>.from(picked)),
                      child: Text(picked.isEmpty
                          ? 'Add'
                          : 'Add ${picked.length}')),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------- choosing the part and size of a photo

/// After taking or picking a photo: choose the part of it to use (drag the
/// frame, or its corners), and how many columns wide it becomes. The height
/// is the number of LEDs on the prop.
class _PhotoSizePage extends StatefulWidget {
  const _PhotoSizePage({required this.bytes, required this.leds, this.dragon = false, this.cropOnly = false}); // 2.7 dragon added; cropOnly added
  final Uint8List bytes;
  final int leds;
  final bool dragon; // 2.7 dragon: always leds x leds, width can't be chosen
  final bool cropOnly; // GIF animation: return the chosen frame/circle (x0, y0, x1, y1), not the image  // 2.7

  @override
  State<_PhotoSizePage> createState() => _PhotoSizePageState();
}

enum _CropDrag { none, move, topLeft, topRight, bottomRight, bottomLeft }

class _PhotoSizePageState extends State<_PhotoSizePage> {
  static const int _minCols = 8, _maxCols = 600;
  static const double _minCrop = 0.05; // smallest frame, as part of the photo
  RgbaPicture? pic;
  bool failed = false;
  // The frame, as parts of the photo's width and height (0 to 1)
  double cx0 = 0, cy0 = 0, cx1 = 1, cy1 = 1;
  int cols = _defaultColumns;
  bool followShape = true; // width follows the frame's shape
  PixelGrid? preview;
  bool _lockScroll = false;
  _CropDrag _drag = _CropDrag.none;
  int? _pointer;
  Rect _view = Rect.zero; // 2.7 dragon: the part shown on screen, in photo pixels (see _fitView)
  Timer? _holdTimer; // 2.7 repeats a small step while its button is held

  @override
  void dispose() { // 2.7
    _holdTimer?.cancel(); // 2.7
    super.dispose(); // 2.7
  } // 2.7

  @override
  void initState() {
    super.initState();
    if (widget.dragon) {                                                // 2.7
      cols = widget.leds;                                               // 2.7 square: as wide as it is high
      followShape = false;                                              // 2.7 frame shape doesn't change the width
    }                                                                   // 2.7
    _load();
  }

  Future<void> _load() async {
    final p = await decodePicture(widget.bytes);
    if (!mounted) return;
    setState(() {
      pic = p;
      failed = p == null;
      if (p != null && !widget.dragon) cols = _matching; // 2.7 dragon: width stays fixed
      if (p != null && widget.dragon) _biggestCircle(); // dragon: circular frame
    });
    _update();
  }

  // --- Dragon: the frame is a circle (a square in the photo's pixels), which
  // is moved by dragging inside it and resized by dragging its edge. It can
  // go past the photo's edges, into a black border; that part comes out black.

  /// Black border round the photo (photo pixels) the circle can go into.
  double get _margin =>
      widget.dragon && pic != null ? math.max(pic!.w, pic!.h) * 0.5 : 0.0;

  /// 2.7 Shows the photo as big as it can be: the whole photo, plus only as much
  /// black border as the circle needs. (Was always half a photo of border on
  /// every side, which made the photo small.) Not called while dragging, so the
  /// picture doesn't move under the finger.
  void _fitView() { // 2.7
    final p = pic!; // 2.7
    final Rect photo = Rect.fromLTWH(0, 0, p.w.toDouble(), p.h.toDouble()); // 2.7
    final Rect circle = Rect.fromCircle(center: _circleCentre, radius: _circleR); // 2.7
    _view = photo.expandToInclude(circle).inflate(math.max(p.w, p.h) * 0.04); // 2.7 a little room for the handle
  } // 2.7

  /// 2.7 One small step: half a pixel of the finished 71 x 71 image (at least one
  /// photo pixel). [dx], [dy]: move the centre; [grow]: make the circle bigger (1)
  /// or smaller (-1).
  void _step({int dx = 0, int dy = 0, int grow = 0}) { // 2.7
    if (pic == null || _pointer != null) return; // 2.7
    final double s = math.max(1.0, _circleR / widget.leds); // 2.7
    _setCircle(_circleCentre + Offset(dx * s, dy * s), _circleR + grow * s); // 2.7
    _fitView(); // 2.7
    _update(); // 2.7
  } // 2.7

  /// 2.7 A button that makes one small step when tapped, and keeps going while held.
  Widget _stepButton(IconData icon, String label, VoidCallback step) { // 2.7
    void stop([PointerEvent? _]) { // 2.7
      _holdTimer?.cancel(); // 2.7
      _holdTimer = null; // 2.7
    } // 2.7

    return Listener( // 2.7
      onPointerUp: stop, // 2.7
      onPointerCancel: stop, // 2.7
      child: GestureDetector( // 2.7
        onLongPress: () { // 2.7
          stop(); // 2.7
          _holdTimer = Timer.periodic(const Duration(milliseconds: 80), (_) => step()); // 2.7
        }, // 2.7
        child: IconButton( // 2.7
          color: AppColors.orange, // 2.7
          visualDensity: VisualDensity.compact, // 2.7
          onPressed: step, // 2.7
          icon: Icon(icon, semanticLabel: label), // 2.7
        ), // 2.7
      ), // 2.7
    ); // 2.7
  } // 2.7

  /// 2.7 Dragon: move the circle's centre and change its size in small steps.
  Widget _stepControls() { // 2.7
    const TextStyle small = TextStyle(color: AppColors.subtitleText, fontSize: 12.5); // 2.7
    return Row( // 2.7
      mainAxisAlignment: MainAxisAlignment.spaceBetween, // 2.7
      children: [ // 2.7
        Column(children: [ // 2.7
          const Text('Move', style: small), // 2.7
          Row(mainAxisSize: MainAxisSize.min, children: [ // 2.7
            _stepButton(Icons.arrow_back_rounded, 'Move left', () => _step(dx: -1)), // 2.7
            _stepButton(Icons.arrow_upward_rounded, 'Move up', () => _step(dy: -1)), // 2.7
            _stepButton(Icons.arrow_downward_rounded, 'Move down', () => _step(dy: 1)), // 2.7
            _stepButton(Icons.arrow_forward_rounded, 'Move right', () => _step(dx: 1)), // 2.7
          ]), // 2.7
        ]), // 2.7
        Column(children: [ // 2.7
          const Text('Circle size', style: small), // 2.7
          Row(mainAxisSize: MainAxisSize.min, children: [ // 2.7
            _stepButton(Icons.remove_rounded, 'Smaller circle', () => _step(grow: -1)), // 2.7
            _stepButton(Icons.add_rounded, 'Bigger circle', () => _step(grow: 1)), // 2.7
          ]), // 2.7
        ]), // 2.7
      ], // 2.7
    ); // 2.7
  } // 2.7

  double get _circleR => (cx1 - cx0) * pic!.w / 2;
  Offset get _circleCentre =>
      Offset((cx0 + cx1) / 2 * pic!.w, (cy0 + cy1) / 2 * pic!.h);

  /// Sets the circle (photo pixels). It stays within the black border, and
  /// its centre stays on the photo.
  void _setCircle(Offset centre, double r) {
    final p = pic!;
    final double m = _margin;
    final double maxR = math.min(p.w, p.h) / 2 + m;
    final double minR = math.max(4.0, math.min(p.w, p.h) * _minCrop);
    r = r.clamp(minR, maxR).toDouble();
    final double fx = centre.dx
        .clamp(math.max(r - m, 0.0), math.min(p.w + m - r, p.w.toDouble()))
        .toDouble();
    final double fy = centre.dy
        .clamp(math.max(r - m, 0.0), math.min(p.h + m - r, p.h.toDouble()))
        .toDouble();
    cx0 = (fx - r) / p.w;
    cx1 = (fx + r) / p.w;
    cy0 = (fy - r) / p.h;
    cy1 = (fy + r) / p.h;
  }

  /// The largest circle that fits, in the middle of the photo.
  void _biggestCircle() {
    final p = pic!;
    _setCircle(Offset(p.w / 2, p.h / 2), math.min(p.w, p.h) / 2);
    _fitView(); // 2.7
  }

  void _downCircle(PointerDownEvent e, Size box) {
    final double scale = box.width / _view.width; // 2.7 was: pic!.w + 2 * _margin
    final Offset c = (_circleCentre - _view.topLeft) * scale; // 2.7 was: + Offset(m, m)
    final double r = _circleR * scale;
    final double d = (e.localPosition - c).distance;
    _CropDrag drag = _CropDrag.none;
    if ((d - r).abs() < 28) {
      drag = _CropDrag.bottomRight; // on the edge: resize
    } else if (d < r) {
      drag = _CropDrag.move;
    }
    if (drag == _CropDrag.none) return; // outside the circle: the page scrolls
    _pointer = e.pointer;
    setState(() {
      _drag = drag;
      _lockScroll = true;
    });
  }

  void _moveCircle(PointerMoveEvent e, Size box) {
    if (e.pointer != _pointer) return;
    final double scale = box.width / _view.width; // 2.7 was: pic!.w + 2 * _margin
    setState(() {
      if (_drag == _CropDrag.move) {
        _setCircle(_circleCentre + e.delta / scale, _circleR);
      } else if (_drag == _CropDrag.bottomRight) {
        final Offset c = _circleCentre;
        _setCircle(c, (e.localPosition / scale + _view.topLeft - c).distance); // 2.7 was: - Offset(m, m)
      }
    });
  }

  /// Columns that keep the framed part's own shape
  int get _matching {
    final p = pic;
    if (p == null) return _defaultColumns;
    final w = (cx1 - cx0) * p.w, h = (cy1 - cy0) * p.h;
    if (h <= 0) return _defaultColumns;
    return _clampInt((widget.leds * w / h).round(), _minCols, _maxCols);
  }

  void _update() {
    final p = pic;
    if (p == null) return;
    setState(() {
      if (followShape) cols = _matching;
      final g = gridFromCrop(p, widget.leds, cols, cx0, cy0, cx1, cy1, // 2.7 was: preview =
          blackOutside: widget.dragon); // dragon: beyond the photo is black
      preview = widget.dragon ? _onlyCircle(g) : g; // 2.7 dragon: the corners too
    });
  }

  void _setCols(int v, {bool follow = false}) {
    followShape = follow;
    cols = _clampInt(v, _minCols, _maxCols);
    _update();
  }

  // --- dragging the frame (positions are in the displayed photo's pixels)

  void _down(PointerDownEvent e, Size box) {
    if (_pointer != null) return;
    if (widget.dragon) {
      _downCircle(e, box);
      return;
    }
    final x = e.localPosition.dx, y = e.localPosition.dy;
    final l = cx0 * box.width, t = cy0 * box.height, r = cx1 * box.width, b = cy1 * box.height;
    bool near(double px, double py) => (Offset(px, py) - Offset(x, y)).distance < 32;
    _CropDrag d = _CropDrag.none;
    if (near(l, t)) {
      d = _CropDrag.topLeft;
    } else if (near(r, t)) {
      d = _CropDrag.topRight;
    } else if (near(r, b)) {
      d = _CropDrag.bottomRight;
    } else if (near(l, b)) {
      d = _CropDrag.bottomLeft;
    } else if (x > l && x < r && y > t && y < b) {
      d = _CropDrag.move;
    }
    if (d == _CropDrag.none) return; // outside the frame: the page scrolls
    _pointer = e.pointer;
    setState(() {
      _drag = d;
      _lockScroll = true;
    });
  }

  void _move(PointerMoveEvent e, Size box) {
    if (widget.dragon) {
      _moveCircle(e, box);
      return;
    }
    if (e.pointer != _pointer) return;
    final dx = e.delta.dx / box.width, dy = e.delta.dy / box.height;
    setState(() {
      switch (_drag) {
        case _CropDrag.move:
          final w = cx1 - cx0, h = cy1 - cy0;
          cx0 = (cx0 + dx).clamp(0.0, 1.0 - w);
          cy0 = (cy0 + dy).clamp(0.0, 1.0 - h);
          cx1 = cx0 + w;
          cy1 = cy0 + h;
        case _CropDrag.topLeft:
          cx0 = (cx0 + dx).clamp(0.0, cx1 - _minCrop);
          cy0 = (cy0 + dy).clamp(0.0, cy1 - _minCrop);
        case _CropDrag.topRight:
          cx1 = (cx1 + dx).clamp(cx0 + _minCrop, 1.0);
          cy0 = (cy0 + dy).clamp(0.0, cy1 - _minCrop);
        case _CropDrag.bottomRight:
          cx1 = (cx1 + dx).clamp(cx0 + _minCrop, 1.0);
          cy1 = (cy1 + dy).clamp(cy0 + _minCrop, 1.0);
        case _CropDrag.bottomLeft:
          cx0 = (cx0 + dx).clamp(0.0, cx1 - _minCrop);
          cy1 = (cy1 + dy).clamp(cy0 + _minCrop, 1.0);
        case _CropDrag.none:
          break;
      }
    });
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    _drag = _CropDrag.none;
    setState(() => _lockScroll = false);
    if (widget.dragon) _fitView(); // 2.7
    _update();
  }

  void _wholePhoto() {
    if (widget.dragon) {
      _biggestCircle();
      _update();
      return;
    }
    cx0 = 0;
    cy0 = 0;
    cx1 = 1;
    cy1 = 1;
    _update();
  }

  Widget _cropArea() {
    final p = pic!;
    return LayoutBuilder(builder: (context, box) {
      // The whole photo (plus, for the dragon, any black border the circle is
      // in), no taller than 340 (dragon: 460)
      final Rect v = widget.dragon // 2.7
          ? _view // 2.7
          : Rect.fromLTWH(0, 0, p.w.toDouble(), p.h.toDouble()); // 2.7
      final double sw = v.width, sh = v.height; // 2.7 was: p.w + 2 * m, p.h + 2 * m
      final double maxH = widget.dragon ? 460 : 340; // 2.7 was 340 for all
      double w = box.maxWidth, h = w * sh / sw;
      if (h > maxH) {
        h = maxH;
        w = h * sw / sh;
      }
      final size = Size(w, h);
      final double scale = w / sw;
      return Center(
        child: Listener(
          onPointerDown: (e) => _down(e, size),
          onPointerMove: (e) => _move(e, size),
          onPointerUp: _up,
          onPointerCancel: _up,
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(
              children: [
                if (widget.dragon)
                  const Positioned.fill(child: ColoredBox(color: Colors.black)),
                Positioned(
                  left: -v.left * scale, // 2.7 was: m * scale
                  top: -v.top * scale, // 2.7
                  width: p.w * scale,
                  height: p.h * scale,
                  child: Image.memory(widget.bytes, fit: BoxFit.fill, gaplessPlayback: true),
                ),
                Positioned.fill(
                  child: CustomPaint(
                      painter: widget.dragon
                          ? _CircleCropPainter(
                              (cx0 * p.w - v.left) / sw, // 2.7 was: (m + cx0 * p.w) / sw
                              (cy0 * p.h - v.top) / sh, // 2.7
                              (cx1 * p.w - v.left) / sw, // 2.7
                              (cy1 * p.h - v.top) / sh) // 2.7
                          : _CropPainter(cx0, cy0, cx1, cy1)),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = pic, g = preview;
    return Scaffold(
      appBar: PagesAppBar(doleading: true, ptitle: 'Photo size'),
      body: SafeArea(
        child: ListView(
          physics: _lockScroll
              ? const NeverScrollableScrollPhysics()
              : const ClampingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          children: [
            SectionCard(
              title: 'Choose the part to use',
              icon: Icons.crop_rounded,
              subtitle: widget.dragon
                  ? 'Drag inside the circle to move it, or drag its edge to change its size. Use the buttons for small steps, and hold one to keep going. Only the part inside the circle is used.' // 2.7 buttons added
                  : 'Drag inside the frame to move it, or drag a corner to change its size. Only the part inside the frame is used.',
              children: [
                if (failed)
                  const Text('Could not read that photo.',
                      style: TextStyle(color: _danger))
                else if (p == null)
                  const SizedBox(
                      height: 160, child: Center(child: CircularProgressIndicator()))
                else ...[
                  _cropArea(),
                  const SizedBox(height: 8),
                  if (widget.dragon) _stepControls(), // 2.7
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Frame: ${((cx1 - cx0) * p.w).round()} × ${((cy1 - cy0) * p.h).round()} of ${p.w} × ${p.h} pixels',
                          style: const TextStyle(color: AppColors.subtitleText, fontSize: 12.5),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _wholePhoto,
                        icon: const Icon(Icons.fullscreen_rounded, size: 18),
                        label: Text(widget.dragon ? 'Largest circle' : 'Whole photo'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
            SectionCard(
              title: 'How it will look',
              icon: Icons.photo_size_select_large_rounded,
              subtitle: widget.dragon                                   // 2.7
                  ? 'The ${widget.leds} x ${widget.leds} square. The frame is stretched or shrunk to fill it.' // 2.7
                  : 'As the editor shows it: LEDs top to bottom, the spin left to right.', // 2.7 was the only text
              children: [
                // The black background is exactly the image's size (a circle
                // for the dragon), so you see just what goes on the prop.
                g == null
                    ? const SizedBox(height: 80)
                    : LayoutBuilder(builder: (context, box) {
                        // Square pixels, no taller than 220
                        final cell = math.min(box.maxWidth / g.cols, 220 / g.leds);
                        final Widget image = CustomPaint(
                          size: Size(cell * g.cols, cell * g.leds),
                          painter: _PreviewPainter(g),
                        );
                        if (!widget.dragon) {
                          return Center(
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.black,
                                border: Border.all(color: AppColors.border),
                              ),
                              child: image,
                            ),
                          );
                        }
                        // Dragon: the spinning circle, with the hub (no LEDs)
                        // blanked out
                        final double hub = cell * _dragonHubRadius * 2;
                        return Center(
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: ClipOval(child: image),
                              ),
                              Container(
                                width: hub,
                                height: hub,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.black,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
              ],
            ),
            if (!widget.dragon) // 2.7 dragon: size is fixed
            SectionCard(
              title: 'Size',
              icon: Icons.straighten_rounded,
              subtitle:
                  'Height is ${widget.leds} LEDs, the number on your prop. Choose how many columns wide it becomes: fewer squashes it, more stretches it.',
              children: [
                Row(
                  children: [
                    const Expanded(child: FieldLabel('Width (columns)')),
                    Text('$cols', style: heading(size: 16, colour: AppColors.text)),
                  ],
                ),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'One fewer column',
                      color: AppColors.orange,
                      onPressed: () => _setCols(cols - 1),
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    Expanded(
                      child: Slider(
                        min: _minCols.toDouble(),
                        max: _maxCols.toDouble(),
                        value: cols.toDouble(),
                        label: '$cols',
                        onChanged: (v) => setState(() {
                          followShape = false;
                          cols = v.round();
                        }),
                        onChangeEnd: (v) => _setCols(v.round()),
                      ),
                    ),
                    IconButton(
                      tooltip: 'One more column',
                      color: AppColors.orange,
                      onPressed: () => _setCols(cols + 1),
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    choiceChip(
                      label: 'Frame shape ($_matching)',
                      selected: followShape,
                      onTap: () => _setCols(_matching, follow: true),
                    ),
                    for (final n in [48, 96, 192])
                      choiceChip(
                        label: '$n',
                        selected: !followShape && cols == n,
                        onTap: () => _setCols(n),
                      ),
                  ],
                ),
              ],
            ),
            PrimaryButton(
              label: 'Use this',
              icon: Icons.check_rounded,
              onPressed: g == null || g.cols != cols
                  ? null
                  : () => Navigator.of(context).pop(widget.cropOnly ? (cx0, cy0, cx1, cy1) : g), // was: pop(g)  // 2.7
            ),
          ],
        ),
      ),
    );
  }
}

/// The frame over the photo: the rest dimmed, a white border, corner handles.
class _CropPainter extends CustomPainter {
  _CropPainter(this.x0, this.y0, this.x1, this.y1);
  final double x0, y0, x1, y1;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTRB(x0 * size.width, y0 * size.height, x1 * size.width, y1 * size.height);
    final dim = Paint()..color = Colors.black.withValues(alpha: 0.6);
    canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addRect(r),
        dim);
    canvas.drawRect(
        r,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    final handle = Paint()..color = AppColors.orange;
    for (final c in [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft]) {
      canvas.drawCircle(c, 9, handle);
      canvas.drawCircle(
          c,
          9,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
  }

  @override
  bool shouldRepaint(covariant _CropPainter old) =>
      old.x0 != x0 || old.y0 != y0 || old.x1 != x1 || old.y1 != y1;
}

/// Dragon: a circular frame, with a handle on its right-hand edge.
class _CircleCropPainter extends CustomPainter {
  _CircleCropPainter(this.x0, this.y0, this.x1, this.y1);
  final double x0, y0, x1, y1;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size); // 2.7 a circle dragged past the edge doesn't draw over the page
    final r = Rect.fromLTRB(x0 * size.width, y0 * size.height, x1 * size.width, y1 * size.height);
    canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addOval(r),
        Paint()..color = Colors.black.withValues(alpha: 0.6));
    canvas.drawOval(
        r,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    final Offset h = r.centerRight;
    canvas.drawCircle(h, 9, Paint()..color = AppColors.orange);
    canvas.drawCircle(
        h,
        9,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant _CircleCropPainter old) =>
      old.x0 != x0 || old.y0 != y0 || old.x1 != x1 || old.y1 != y1;
}

class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.grid);
  final PixelGrid grid;

  @override
  void paint(Canvas canvas, Size size) {
    final cw = size.width / grid.cols, ch = size.height / grid.leds;
    final p = Paint();
    for (int r = 0; r < grid.leds; r++) {
      for (int c = 0; c < grid.cols; c++) {
        p.color = Color(grid.at(r, c));
        canvas.drawRect(Rect.fromLTWH(c * cw, r * ch, cw + 0.5, ch + 0.5), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PreviewPainter old) => old.grid != grid;
}
