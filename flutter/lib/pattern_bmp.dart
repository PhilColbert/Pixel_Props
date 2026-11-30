// Pixel data for the image editor, and saving / loading it as a pattern BMP.
//
// How the prop plays a pattern (esp32/main/Bitmap.cpp): it shows one ROW of
// the BMP file at a time, and the pixels along that row go along the LED
// strip. So in the file:
//   width  = number of LEDs on the prop
//   height = number of steps as the prop spins (the editor's columns)
//   file row 0 is played first.
// The editor shows it turned round: LEDs top to bottom, columns left to right.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// An editor image: [leds] rows by [cols] columns of ARGB colours.
/// Black (0xFF000000) is an LED that is off.
class PixelGrid {
  PixelGrid(this.leds, this.cols, [Uint32List? px])
      : px = px ?? (Uint32List(leds * cols)..fillRange(0, leds * cols, off));

  static const int off = 0xFF000000;

  final int leds;
  final int cols;
  final Uint32List px;

  int at(int led, int col) => px[led * cols + col];
  void set(int led, int col, int argb) => px[led * cols + col] = argb;

  PixelGrid copy() => PixelGrid(leds, cols, Uint32List.fromList(px));

  /// Same picture, [newCols] wide: cut off on the right, or blank columns added.
  PixelGrid withColumns(int newCols) {
    final g = PixelGrid(leds, newCols);
    final keep = newCols < cols ? newCols : cols;
    for (int r = 0; r < leds; r++) {
      for (int c = 0; c < keep; c++) {
        g.set(r, c, at(r, c));
      }
    }
    return g;
  }
}

/// The image as a 24-bit, uncompressed BMP, in the layout the firmware reads.
Uint8List encodePatternBmp(PixelGrid g) {
  final int width = g.leds; // pixels along a file row = LEDs
  final int height = g.cols; // file rows = steps as it spins
  final int rowBytes = (width * 3 + 3) & ~3; // rows padded to 4 bytes
  final int size = 54 + rowBytes * height;
  final b = ByteData(size);
  // File header
  b.setUint8(0, 0x42); // 'B'
  b.setUint8(1, 0x4D); // 'M'
  b.setUint32(2, size, Endian.little);
  b.setUint32(10, 54, Endian.little); // where the pixels start
  // Info header (40 bytes, BITMAPINFOHEADER)
  b.setUint32(14, 40, Endian.little);
  b.setInt32(18, width, Endian.little);
  b.setInt32(22, height, Endian.little); // positive: file row 0 is stored first
  b.setUint16(26, 1, Endian.little); // planes
  b.setUint16(28, 24, Endian.little); // bits per pixel
  b.setUint32(30, 0, Endian.little); // no compression
  b.setUint32(34, rowBytes * height, Endian.little);
  b.setInt32(38, 2835, Endian.little); // 72 dpi, not used by the prop
  b.setInt32(42, 2835, Endian.little);
  for (int col = 0; col < height; col++) {
    final int start = 54 + col * rowBytes;
    for (int led = 0; led < width; led++) {
      final int v = g.at(led, col);
      b.setUint8(start + led * 3, v & 0xFF); // blue
      b.setUint8(start + led * 3 + 1, (v >> 8) & 0xFF); // green
      b.setUint8(start + led * 3 + 2, (v >> 16) & 0xFF); // red
    }
  }
  return b.buffer.asUint8List();
}

Future<_Rgba?> _decode(Uint8List bytes, {int? width, int? height}) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes,
        targetWidth: width, targetHeight: height);
    final frame = await codec.getNextFrame();
    final img = frame.image;
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    final w = img.width, h = img.height;
    img.dispose();
    codec.dispose();
    if (data == null) return null;
    return _Rgba(w, h, data);
  } catch (_) {
    return null;
  }
}

class _Rgba {
  _Rgba(this.w, this.h, this.data);
  final int w, h;
  final ByteData data;
  int argb(int x, int y) {
    final i = (y * w + x) * 4;
    return 0xFF000000 |
        (data.getUint8(i) << 16) |
        (data.getUint8(i + 1) << 8) |
        data.getUint8(i + 2);
  }
}

/// An existing pattern file (BMP) as an editor image [leds] high.
/// The file's pixels along a row are spread over the LEDs; each file row is a column.
Future<PixelGrid?> gridFromPatternFile(Uint8List bytes, int leds) async {
  final img = await _decode(bytes);
  if (img == null || img.w == 0 || img.h == 0) return null;
  // A decoded BMP is the right way up on screen, so file row 0 (played first)
  // is the bottom picture row.
  final g = PixelGrid(leds, img.h);
  for (int c = 0; c < img.h; c++) {
    final int y = img.h - 1 - c;
    for (int r = 0; r < leds; r++) {
      final int x = (r * img.w) ~/ leds;
      g.set(r, c, img.argb(x, y));
    }
  }
  return g;
}

/// A photo or picture, shrunk to [cols] x [leds] (the picture is stretched to fit).
Future<PixelGrid?> gridFromPicture(Uint8List bytes, int leds, int cols) async {
  final img = await _decode(bytes, width: cols, height: leds);
  if (img == null) return null;
  final g = PixelGrid(leds, cols);
  for (int r = 0; r < leds && r < img.h; r++) {
    for (int c = 0; c < cols && c < img.w; c++) {
      g.set(r, c, img.argb(c, r));
    }
  }
  return g;
}

/// A picture's width and height, without decoding the whole picture.
Future<(int, int)?> pictureSize(Uint8List bytes) async {
  try {
    final buf = await ui.ImmutableBuffer.fromUint8List(bytes);
    final desc = await ui.ImageDescriptor.encoded(buf);
    final size = (desc.width, desc.height);
    desc.dispose();
    buf.dispose();
    return size;
  } catch (_) {
    return null;
  }
}

/// Sharpen: finds the picture's own [k] main colours, makes every pixel the
/// nearest of them, then brightens those colours a little so they suit LEDs.
/// LEDs that are off (black) stay off.
PixelGrid sharpenToOwnColours(PixelGrid g, int k) {
  // The pixels that are lit (sampled, for big images)
  final lit = <int>[];
  for (final v in g.px) {
    if (v != PixelGrid.off) lit.add(v);
  }
  if (lit.isEmpty) return g.copy();
  final rnd = math.Random(1); // same result every time for the same picture
  final sample = lit.length <= 20000
      ? lit
      : [for (int i = 0; i < 20000; i++) lit[rnd.nextInt(lit.length)]];
  int ch(int v, int s) => (v >> s) & 0xFF;
  int dist(int a, int b) {
    final dr = ch(a, 16) - ch(b, 16), dg = ch(a, 8) - ch(b, 8), db = ch(a, 0) - ch(b, 0);
    return dr * dr + dg * dg + db * db;
  }

  // Starting colours spread across the picture (k-means++), so small areas
  // like a sun still get a colour of their own
  final centres = <List<double>>[];
  List<double> rgb(int v) => [ch(v, 16).toDouble(), ch(v, 8).toDouble(), ch(v, 0).toDouble()];
  int asInt(List<double> c) =>
      0xFF000000 | (c[0].round() << 16) | (c[1].round() << 8) | c[2].round();
  centres.add(rgb(sample[rnd.nextInt(sample.length)]));
  final best = List<int>.filled(sample.length, 1 << 30);
  while (centres.length < k) {
    final last = asInt(centres.last);
    int total = 0;
    for (int i = 0; i < sample.length; i++) {
      final d = dist(sample[i], last);
      if (d < best[i]) best[i] = d;
      total += best[i];
    }
    if (total == 0) break; // fewer different colours than k
    int pick = rnd.nextInt(total), i = 0;
    while (pick >= best[i]) {
      pick -= best[i];
      i++;
    }
    centres.add(rgb(sample[i]));
  }

  int nearest(int v, List<int> cs) {
    int bi = 0, bd = 1 << 30;
    for (int c = 0; c < cs.length; c++) {
      final d = dist(v, cs[c]);
      if (d < bd) {
        bd = d;
        bi = c;
      }
    }
    return bi;
  }

  // Refine: each colour moves to the average of the pixels nearest to it
  for (int round = 0; round < 25; round++) {
    final cs = [for (final c in centres) asInt(c)];
    final sum = List.generate(centres.length, (_) => [0.0, 0.0, 0.0, 0.0]);
    for (final v in sample) {
      final s = sum[nearest(v, cs)];
      s[0] += ch(v, 16);
      s[1] += ch(v, 8);
      s[2] += ch(v, 0);
      s[3] += 1;
    }
    bool moved = false;
    for (int c = 0; c < centres.length; c++) {
      final s = sum[c];
      if (s[3] == 0) continue;
      final n = [s[0] / s[3], s[1] / s[3], s[2] / s[3]];
      if ((n[0] - centres[c][0]).abs() + (n[1] - centres[c][1]).abs() + (n[2] - centres[c][2]).abs() > 0.5) {
        moved = true;
      }
      centres[c] = n;
    }
    if (!moved) break;
  }

  final cs = [for (final c in centres) asInt(c)];
  final bright = [for (final c in cs) _brighten(c)];
  final out = g.copy();
  for (int i = 0; i < out.px.length; i++) {
    final v = out.px[i];
    if (v != PixelGrid.off) out.px[i] = bright[nearest(v, cs)];
  }
  return out;
}

/// A little more colour and brightness, as LEDs look dim with photo colours.
/// Very dark colours become off.
int _brighten(int argb) {
  final r = ((argb >> 16) & 0xFF) / 255, g = ((argb >> 8) & 0xFF) / 255, b = (argb & 0xFF) / 255;
  final mx = math.max(r, math.max(g, b)), mn = math.min(r, math.min(g, b));
  double h = 0;
  final d = mx - mn;
  if (d > 0) {
    if (mx == r) {
      h = ((g - b) / d) % 6;
    } else if (mx == g) {
      h = (b - r) / d + 2;
    } else {
      h = (r - g) / d + 4;
    }
    h /= 6;
    if (h < 0) h += 1;
  }
  double s = mx == 0 ? 0 : d / mx, v = mx;
  if (v < 0.12) return PixelGrid.off;
  s = math.min(1.0, s * 1.35);
  v = math.min(1.0, v * 1.25 + 0.05);
  // back to red, green, blue
  final i = (h * 6).floor() % 6, f = h * 6 - (h * 6).floor();
  final p = v * (1 - s), q = v * (1 - f * s), t = v * (1 - (1 - f) * s);
  final List<double> c = switch (i) {
    0 => [v, t, p],
    1 => [q, v, p],
    2 => [p, v, t],
    3 => [p, q, v],
    4 => [t, p, v],
    _ => [v, p, q],
  };
  int to8(double x) => (x * 255).round().clamp(0, 255);
  return 0xFF000000 | (to8(c[0]) << 16) | (to8(c[1]) << 8) | to8(c[2]);
}

/// A decoded picture, kept so the chosen part can be sampled again quickly.
class RgbaPicture {
  RgbaPicture(this.w, this.h, this.data);
  final int w, h;
  final ByteData data;
}

Future<RgbaPicture?> decodePicture(Uint8List bytes) async {
  final img = await _decode(bytes);
  if (img == null || img.w == 0 || img.h == 0) return null;
  return RgbaPicture(img.w, img.h, img.data);
}

/// The part of [p] inside x0..x1, y0..y1 (parts of its width and height,
/// 0 to 1), as an editor image [leds] high and [cols] wide. Each pixel is
/// the average of up to 4 x 4 points in its area of the photo.
PixelGrid gridFromCrop(RgbaPicture p, int leds, int cols,
    double x0, double y0, double x1, double y1) {
  final g = PixelGrid(leds, cols);
  final double left = x0 * p.w, top = y0 * p.h;
  final double cw = (x1 - x0) * p.w / cols, ch = (y1 - y0) * p.h / leds;
  final int nx = cw >= 4 ? 4 : (cw >= 1 ? cw.ceil() : 1);
  final int ny = ch >= 4 ? 4 : (ch >= 1 ? ch.ceil() : 1);
  for (int r = 0; r < leds; r++) {
    for (int c = 0; c < cols; c++) {
      int sr = 0, sg = 0, sb = 0, n = 0;
      for (int j = 0; j < ny; j++) {
        final int y = (top + r * ch + (j + 0.5) * ch / ny).floor().clamp(0, p.h - 1);
        for (int i = 0; i < nx; i++) {
          final int x = (left + c * cw + (i + 0.5) * cw / nx).floor().clamp(0, p.w - 1);
          final int k = (y * p.w + x) * 4;
          sr += p.data.getUint8(k);
          sg += p.data.getUint8(k + 1);
          sb += p.data.getUint8(k + 2);
          n++;
        }
      }
      g.set(r, c, 0xFF000000 | ((sr ~/ n) << 16) | ((sg ~/ n) << 8) | (sb ~/ n));
    }
  }
  return g;
}
