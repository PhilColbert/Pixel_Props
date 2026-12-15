// Pattern previews that update when the pattern file is replaced.
//
// Flutter keeps pictures it has loaded in memory, keyed by the file's path,
// so a pattern saved over (same name) kept showing its old preview. This
// widget notices when the file has changed since it was last shown, drops
// the old picture from memory and loads the new one.

import 'dart:async';  // 2.7
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:PixelProps/pattern_bmp.dart';  // 2.7

final Map<String, DateTime> _lastSeen = {};
final Map<String, int?> _animFrames = {}; // path -> frames (null: not an animation), for the time in _lastSeen  // 2.7
final Map<String, int> _animMs = {}; // path -> time per frame in ms, for animations  // 2.7

/// Frames in a dragon animation file, or null (reads only the header).  // 2.7
int? _framesOf(File file) {  // 2.7
  try {  // 2.7
    final raf = file.openSync();  // 2.7
    try {  // 2.7
      final header = raf.readSync(30);  // 2.7
      final n = dragonAnimFrameCount(header);  // 2.7
      if (n != null) {  // 2.7
        final ms = dragonAnimFrameMs(header);  // 2.7
        _animMs[file.path] = ms < 20 ? 100 : ms;  // 2.7
      }  // 2.7
      return n;  // 2.7
    } finally {  // 2.7
      raf.closeSync();  // 2.7
    }  // 2.7
  } catch (_) {  // 2.7
    return null;  // 2.7
  }  // 2.7
}  // 2.7

class PatternThumb extends StatelessWidget {
  const PatternThumb(
    this.file, {
    super.key,
    this.width,
    this.height,
    this.fit,
    this.filterQuality = FilterQuality.low,
    this.cacheWidth,
    this.errorBuilder,
    this.quarterTurns = 0, // 2.7
  });

  /// 2.7 Turns the picture clockwise, in quarter turns. Pattern files are stored
  /// a quarter turn anticlockwise, so 1 shows them the right way up.
  final int quarterTurns; // 2.7
  final File file;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final FilterQuality filterQuality;
  final int? cacheWidth;
  final ImageErrorWidgetBuilder? errorBuilder;

  @override
  Widget build(BuildContext context) {
    DateTime? modified;
    try {
      modified = file.lastModifiedSync();
    } catch (_) {
      modified = null; // missing file: the errorBuilder shows instead
    }
    if (modified != null) {
      final before = _lastSeen[file.path];
      if (before != null && before != modified) {
        // Replaced since last shown: forget the old picture
        final cache = PaintingBinding.instance.imageCache;
        cache.clear();
        cache.clearLiveImages();
      }
      _lastSeen[file.path] = modified;
      if (before != modified || !_animFrames.containsKey(file.path)) {  // 2.7
        _animFrames[file.path] = _framesOf(file);  // 2.7
      }  // 2.7
    }  // 2.7
    // Dragon animation: plays its frames, one 64 x 64 square at a time  // 2.7
    // (was: frame 0 only)  // 2.7
    if (modified != null && _animFrames[file.path] != null) {  // 2.7
      final Widget frame0 = _AnimThumb(  // 2.7
        key: ValueKey('${file.path}|${modified.microsecondsSinceEpoch}'),  // 2.7
        file: file,  // 2.7
        frames: _animFrames[file.path]!,  // 2.7
        frameMs: _animMs[file.path] ?? 100,  // 2.7
        filterQuality: filterQuality,  // 2.7
        cacheWidth: cacheWidth,  // 2.7
        errorBuilder: errorBuilder,  // 2.7
      );  // 2.7
      final Widget badged = Stack(  // 2.7
        fit: StackFit.expand,  // 2.7
        children: [  // 2.7
          _turned(frame0),  // 2.7 was: frame0
          const Align(  // 2.7
            alignment: Alignment.bottomRight,  // 2.7
            child: Icon(Icons.play_circle_fill_rounded,  // 2.7
                size: 12, color: Color(0xFFFF8A3D)),  // 2.7
          ),  // 2.7
        ],  // 2.7
      );  // 2.7
      if (width != null || height != null) {  // 2.7
        return SizedBox(  // 2.7
            width: width ?? height, height: height ?? width, child: badged);  // 2.7
      }  // 2.7
      return AspectRatio(aspectRatio: 1, child: badged);  // 2.7
    }  // 2.7
    return _turned(Image.file( // 2.7 was: return Image.file(
      file,
      // A new key when the file changes, so the picture is loaded again
      key: ValueKey('${file.path}|${modified?.microsecondsSinceEpoch}'),
      width: width,
      height: height,
      fit: fit,
      filterQuality: filterQuality,
      cacheWidth: cacheWidth,
      errorBuilder: errorBuilder,
    )); // 2.7
  }

  Widget _turned(Widget picture) => quarterTurns == 0 // 2.7 not turned: exactly as before
      ? picture // 2.7
      : RotatedBox(quarterTurns: quarterTurns, child: picture); // 2.7
}

/// A dragon animation preview: the file is all the frames stacked (frame 0  // 2.7
/// at the bottom), so this shows one frame's square and moves up a frame  // 2.7
/// each [frameMs], round and round.  // 2.7
class _AnimThumb extends StatefulWidget {  // 2.7
  const _AnimThumb({  // 2.7
    super.key,  // 2.7
    required this.file,  // 2.7
    required this.frames,  // 2.7
    required this.frameMs,  // 2.7
    required this.filterQuality,  // 2.7
    this.cacheWidth,  // 2.7
    this.errorBuilder,  // 2.7
  });  // 2.7

  final File file;  // 2.7
  final int frames;  // 2.7
  final int frameMs;  // 2.7
  final FilterQuality filterQuality;  // 2.7
  final int? cacheWidth;  // 2.7
  final ImageErrorWidgetBuilder? errorBuilder;  // 2.7

  @override  // 2.7
  State<_AnimThumb> createState() => _AnimThumbState();  // 2.7
}  // 2.7

class _AnimThumbState extends State<_AnimThumb> {  // 2.7
  int _frame = 0;  // 2.7
  Timer? _timer;  // 2.7

  @override  // 2.7
  void initState() {  // 2.7
    super.initState();  // 2.7
    if (widget.frames > 1) {  // 2.7
      _timer = Timer.periodic(Duration(milliseconds: widget.frameMs), (_) {  // 2.7
        if (mounted) setState(() => _frame = (_frame + 1) % widget.frames);  // 2.7
      });  // 2.7
    }  // 2.7
  }  // 2.7

  @override  // 2.7
  void dispose() {  // 2.7
    _timer?.cancel();  // 2.7
    super.dispose();  // 2.7
  }  // 2.7

  @override  // 2.7
  Widget build(BuildContext context) {  // 2.7
    final int n = widget.frames;  // 2.7
    // 1 = bottom of the picture (frame 0), -1 = top (the last frame)  // 2.7
    final double y = n > 1 ? 1 - 2 * _frame / (n - 1) : 1;  // 2.7
    // The frame steps only line up in a square box: in a box that isn't  // 2.7
    // square (e.g. 64 x 50 in My Patterns) each step moved by less than a  // 2.7
    // frame, so the picture jumped about. Draw in the largest centred square.  // 2.7
    return LayoutBuilder(builder: (context, box) {  // 2.7
      final double w = box.maxWidth, h = box.maxHeight;  // 2.7
      final double side = w.isFinite && h.isFinite ? (w < h ? w : h) : (w.isFinite ? w : h); // 2.7
      return Center(  // 2.7
        child: SizedBox(  // 2.7
          width: side,  // 2.7
          height: side,  // 2.7
          child: ClipRect(  // 2.7
      child: Image.file(  // 2.7
        widget.file,  // 2.7
        fit: BoxFit.fitWidth,  // 2.7
        alignment: Alignment(0, y),  // 2.7
        filterQuality: widget.filterQuality,  // 2.7
        cacheWidth: widget.cacheWidth,  // 2.7
        gaplessPlayback: true,  // 2.7
        errorBuilder: widget.errorBuilder,  // 2.7
      ),  // 2.7
          ),  // 2.7
        ),  // 2.7
      );  // 2.7
    });  // 2.7
  }  // 2.7
}  // 2.7
