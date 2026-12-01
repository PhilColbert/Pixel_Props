// Pattern previews that update when the pattern file is replaced.
//
// Flutter keeps pictures it has loaded in memory, keyed by the file's path,
// so a pattern saved over (same name) kept showing its old preview. This
// widget notices when the file has changed since it was last shown, drops
// the old picture from memory and loads the new one.

import 'dart:io';

import 'package:flutter/material.dart';

final Map<String, DateTime> _lastSeen = {};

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
    }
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
