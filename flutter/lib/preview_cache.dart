// Pattern previews that update when the pattern file is replaced.
//
// Flutter keeps pictures it has loaded in memory, keyed by the file's path,
// so a pattern saved over (same name) kept showing its old preview. This
// widget notices when the file has changed since it was last shown, drops
// the old picture from memory and loads the new one.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:PixelProps/pattern_bmp.dart';  // 2.7

final Map<String, DateTime> _lastSeen = {};
final Map<String, int?> _animFrames = {}; // path -> frames (null: not an animation), for the time in _lastSeen  // 2.7

/// Frames in a dragon animation file, or null (reads only the header).  // 2.7
int? _framesOf(File file) {  // 2.7
  try {  // 2.7
    final raf = file.openSync();  // 2.7
    try {  // 2.7
      return dragonAnimFrameCount(raf.readSync(30));  // 2.7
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
  });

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
    // Dragon animation: show frame 0 only (the bottom 64 x 64 of the picture)  // 2.7
    if (modified != null && _animFrames[file.path] != null) {  // 2.7
      final Widget frame0 = ClipRect(  // 2.7
        child: Image.file(  // 2.7
          file,  // 2.7
          key: ValueKey('${file.path}|${modified.microsecondsSinceEpoch}'),  // 2.7
          fit: BoxFit.fitWidth,  // 2.7
          alignment: Alignment.bottomCenter,  // 2.7
          filterQuality: filterQuality,  // 2.7
          cacheWidth: cacheWidth,  // 2.7
          errorBuilder: errorBuilder,  // 2.7
        ),  // 2.7
      );  // 2.7
      final Widget badged = Stack(  // 2.7
        fit: StackFit.expand,  // 2.7
        children: [  // 2.7
          frame0,  // 2.7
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
    return Image.file(
      file,
      // A new key when the file changes, so the picture is loaded again
      key: ValueKey('${file.path}|${modified?.microsecondsSinceEpoch}'),
      width: width,
      height: height,
      fit: fit,
      filterQuality: filterQuality,
      cacheWidth: cacheWidth,
      errorBuilder: errorBuilder,
    );
  }
}
