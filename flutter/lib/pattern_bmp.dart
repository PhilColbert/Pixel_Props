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

/// Sharpen: every lit pixel brighter than [cutoff] (0 to 1, of full  // 2.7
/// brightness) becomes the solid, full-brightness, pure version of its  // 2.7
/// colour (dim or pale yellow -> bright yellow). Nearly grey pixels become  // 2.7
/// white. Pixels at or below [cutoff] become black (LED off).  // 2.7
PixelGrid sharpenSolid(PixelGrid g, double cutoff) {  // 2.7
  const double greyLimit = 0.2; // colour strength below this counts as grey -> white  // 2.7
  final out = g.copy();  // 2.7
  final cache = <int, int>{};  // 2.7
  for (int i = 0; i < out.px.length; i++) {  // 2.7
    final int v = out.px[i];  // 2.7
    if (v == PixelGrid.off) continue;  // 2.7
    out.px[i] = cache.putIfAbsent(v, () {  // 2.7
      final int r = (v >> 16) & 0xFF, gr = (v >> 8) & 0xFF, b = v & 0xFF;  // 2.7
      final int mx = math.max(r, math.max(gr, b)), mn = math.min(r, math.min(gr, b));  // 2.7
      if (mx / 255 <= cutoff) return PixelGrid.off;  // 2.7
      final double sat = (mx - mn) / mx;  // 2.7
      if (sat < greyLimit) return 0xFFFFFFFF;  // 2.7
      // hue 0..6, then the pure colour at full brightness  // 2.7
      final double d = (mx - mn).toDouble();  // 2.7
      double h;  // 2.7
      if (mx == r) {  // 2.7
        h = ((gr - b) / d) % 6;  // 2.7
      } else if (mx == gr) {  // 2.7
        h = (b - r) / d + 2;  // 2.7
      } else {  // 2.7
        h = (r - gr) / d + 4;  // 2.7
      }  // 2.7
      if (h < 0) h += 6;  // 2.7
      final int sector = h.floor() % 6;  // 2.7
      final double f = h - h.floor();  // 2.7
      int to8(double x) => (x * 255).round().clamp(0, 255);  // 2.7
      final int up = to8(f), down = to8(1 - f);  // 2.7
      final (int, int, int) c = switch (sector) {  // 2.7
        0 => (255, up, 0),  // 2.7
        1 => (down, 255, 0),  // 2.7
        2 => (0, 255, up),  // 2.7
        3 => (0, down, 255),  // 2.7
        4 => (up, 0, 255),  // 2.7
        _ => (255, 0, down),  // 2.7
      };  // 2.7
      return 0xFF000000 | (c.$1 << 16) | (c.$2 << 8) | c.$3;  // 2.7
    });  // 2.7
  }  // 2.7
  return out;  // 2.7
}  // 2.7

/// Turning or flipping an editor image, as the editor shows it (LEDs down  // 2.7
/// the side, columns across).  // 2.7
enum GridTurn { right, left, half, flipAcross, flipUpDown }  // 2.7

/// [g] turned or flipped. Quarter turns ([GridTurn.right], [GridTurn.left])  // 2.7
/// swap height and width, so they are only offered for square images.  // 2.7
PixelGrid turnGrid(PixelGrid g, GridTurn how) {  // 2.7
  final int h = g.leds, w = g.cols;  // 2.7
  final bool quarter = how == GridTurn.right || how == GridTurn.left;  // 2.7
  final out = quarter ? PixelGrid(w, h) : PixelGrid(h, w);  // 2.7
  for (int r = 0; r < h; r++) {  // 2.7
    for (int c = 0; c < w; c++) {  // 2.7
      final v = g.at(r, c);  // 2.7
      switch (how) {  // 2.7
        case GridTurn.right: // clockwise: top-left goes to top-right  // 2.7
          out.set(c, h - 1 - r, v);  // 2.7
        case GridTurn.left: // anticlockwise: top-left goes to bottom-left  // 2.7
          out.set(w - 1 - c, r, v);  // 2.7
        case GridTurn.half:  // 2.7
          out.set(h - 1 - r, w - 1 - c, v);  // 2.7
        case GridTurn.flipAcross: // mirror left-right  // 2.7
          out.set(r, w - 1 - c, v);  // 2.7
        case GridTurn.flipUpDown: // mirror top-bottom  // 2.7
          out.set(h - 1 - r, c, v);  // 2.7
      }  // 2.7
    }  // 2.7
  }  // 2.7
  return out;  // 2.7
}  // 2.7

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
/// [blackOutside]: parts of the frame beyond the photo's edges come out black
/// (used by the dragon's circle, which can be bigger than the photo).
PixelGrid gridFromCrop(RgbaPicture p, int leds, int cols,
    double x0, double y0, double x1, double y1, {bool blackOutside = false}) {
  final g = PixelGrid(leds, cols);
  final double left = x0 * p.w, top = y0 * p.h;
  final double cw = (x1 - x0) * p.w / cols, ch = (y1 - y0) * p.h / leds;
  final int nx = cw >= 4 ? 4 : (cw >= 1 ? cw.ceil() : 1);
  final int ny = ch >= 4 ? 4 : (ch >= 1 ? ch.ceil() : 1);
  for (int r = 0; r < leds; r++) {
    for (int c = 0; c < cols; c++) {
      int sr = 0, sg = 0, sb = 0, n = 0;
      for (int j = 0; j < ny; j++) {
        final int yRaw = (top + r * ch + (j + 0.5) * ch / ny).floor();
        final int y = yRaw.clamp(0, p.h - 1);
        for (int i = 0; i < nx; i++) {
          final int xRaw = (left + c * cw + (i + 0.5) * cw / nx).floor();
          if (blackOutside && (xRaw < 0 || xRaw >= p.w || yRaw < 0 || yRaw >= p.h)) {
            n++; // a black sample
            continue;
          }
          final int x = xRaw.clamp(0, p.w - 1);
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
// ---- Dragon staff (prop type 'd'): every image is one fixed square size ---- // 2.7
/// Dragon image size: 71 x 71 for the new hardware (30 LEDs per spoke). Was 64.
const int dragonSize = 71;
/// Bytes in a BMP row of [w] 8-bit pixels: padded to a multiple of 4.
int _rowBytes8(int w) => (w + 3) & ~3;
/// Bytes in one 71 x 71 animation frame: 72 x 71 = 5,112 (rows padded).
const int dragonAnimFrameBytes = ((dragonSize + 3) & ~3) * dragonSize;
/// [g] as a [size] x [size] square: unchanged if it already is, otherwise
/// stretched to fit (used for old 64 x 64 animation frames).
PixelGrid gridToDragonSquare(PixelGrid g, int size) {
  if (g.leds == size && g.cols == size) return g;
  return gridFromCrop(_gridPicture(g), size, size, 0, 0, 1, 1);
}
/// A grid as a picture (w = columns, h = LEDs), so it can be resampled.        // 2.7
RgbaPicture _gridPicture(PixelGrid g) {                                         // 2.7
  final data = ByteData(g.leds * g.cols * 4);                                   // 2.7
  for (int r = 0; r < g.leds; r++) {                                            // 2.7
    for (int c = 0; c < g.cols; c++) {                                          // 2.7
      final v = g.at(r, c), k = (r * g.cols + c) * 4;                           // 2.7
      data.setUint8(k, (v >> 16) & 0xFF);                                       // 2.7 R
      data.setUint8(k + 1, (v >> 8) & 0xFF);                                    // 2.7 G
      data.setUint8(k + 2, v & 0xFF);                                           // 2.7 B
      data.setUint8(k + 3, 0xFF);                                               // 2.7 A
    }                                                                           // 2.7
  }                                                                             // 2.7
  return RgbaPicture(g.cols, g.leds, data);                                     // 2.7
}                                                                               // 2.7
/// An existing pattern file as a [size] x [size] dragon image.                 // 2.7
/// [chop] false: the whole pattern is stretched or squashed to the square.     // 2.7
/// [chop] true: the LED direction is fitted to [size], the shape is kept, and  // 2.7
/// columns past [size] are cut off on the right (black added if too few).      // 2.7
Future<PixelGrid?> gridFromPatternFileDragon(Uint8List bytes, int size,        // 2.7
    {required bool chop}) async {                                               // 2.7
  final dims = await pictureSize(bytes);                                        // 2.7 file width = LEDs
  if (dims == null || dims.$1 == 0 || dims.$2 == 0) return null;                // 2.7
  final own = await gridFromPatternFile(bytes, dims.$1);                        // 2.7 one LED per file pixel
  if (own == null) return null;                                                 // 2.7
  if (own.leds == size && own.cols == size) return own;                         // 2.7 already dragon size
  final pic = _gridPicture(own);                                                // 2.7
  if (!chop) return gridFromCrop(pic, size, size, 0, 0, 1, 1);                  // 2.7 stretch to fit
  final cols = math.max(1, (own.cols * size / own.leds).round());               // 2.7 shape kept
  return gridFromCrop(pic, size, cols, 0, 0, 1, 1).withColumns(size);           // 2.7 chop or pad on the right
}                                                                               // 2.7
/// Dragon uploads only. [bytes] (a picture, normally already 71 x 71) as an    // 2.7
/// 8-bit uncompressed BMP with a full 256-entry colour table, rows padded to   // 2.7
/// 4 bytes. Pixels are not resized, cropped or turned: the file rows are       // 2.7
/// stored bottom-up, the same order and orientation as encodePatternBmp and a  // 2.7
/// normal BMP. Exact colours when there are 256 or fewer; otherwise reduced to  // 2.7
/// 256 (median cut, no dithering). Pure black stays pure black and no other    // 2.7
/// colour becomes pure black. null if the picture can't be read.               // 2.7
Future<Uint8List?> dragonBmp8(Uint8List bytes) async {                          // 2.7
  final img = await _decode(bytes);                                             // 2.7 full size, no resampling
  if (img == null || img.w == 0 || img.h == 0) return null;                     // 2.7
  const int black = 0x000000;                                                   // 2.7
  final int w = img.w, h = img.h;                                               // 2.7
  final rgb = Uint32List(w * h);                                                // 2.7 0xRRGGBB, visual top row first
  final counts = <int, int>{};                                                  // 2.7 colour -> how many pixels
  for (int y = 0; y < h; y++) {                                                 // 2.7
    for (int x = 0; x < w; x++) {                                               // 2.7
      final i = (y * w + x) * 4;                                                // 2.7
      final v = (img.data.getUint8(i) << 16) | (img.data.getUint8(i + 1) << 8) | img.data.getUint8(i + 2); // 2.7 R G B
      rgb[y * w + x] = v;                                                       // 2.7
      counts[v] = (counts[v] ?? 0) + 1;                                         // 2.7
    }                                                                           // 2.7
  }                                                                             // 2.7
  final palette = <int>[];                                                      // 2.7 0xRRGGBB entries
  final index = <int, int>{};                                                   // 2.7 colour -> palette entry
  if (counts.length <= 256) {                                                   // 2.7 exact colours
    for (final c in counts.keys) {                                              // 2.7
      index[c] = palette.length;                                                // 2.7
      palette.add(c);                                                           // 2.7
    }                                                                           // 2.7
  } else {                                                                      // 2.7 reduce to 256
    final hasBlack = counts.containsKey(black);                                 // 2.7
    if (hasBlack) { index[black] = 0; palette.add(black); }                     // 2.7 entry 0 kept for pure black
    final others = counts.keys.where((c) => c != black).toList();               // 2.7
    final boxes = _medianCut(others, counts, 256 - palette.length);             // 2.7
    final start = palette.length;                                               // 2.7
    for (final box in boxes) palette.add(_boxColour(box, counts));              // 2.7
    for (final c in others) {                                                   // 2.7 nearest, never the black entry
      int best = start, bestD = 1 << 30;                                        // 2.7
      for (int k = start; k < palette.length; k++) {                            // 2.7
        final d = _dist2(c, palette[k]);                                        // 2.7
        if (d < bestD) { bestD = d; best = k; }                                 // 2.7
      }                                                                         // 2.7
      index[c] = best;                                                          // 2.7
    }                                                                           // 2.7
  }                                                                             // 2.7
  final int rowBytes = (w + 3) & ~3;                                            // 2.7 rows padded to 4 bytes
  const int offs = 54 + 256 * 4;                                                // 2.7 headers + full colour table
  final int size = offs + rowBytes * h;                                         // 2.7
  final b = ByteData(size);                                                     // 2.7 starts all zero
  b.setUint8(0, 0x42); b.setUint8(1, 0x4D);                                     // 2.7 'BM'
  b.setUint32(2, size, Endian.little);                                          // 2.7
  b.setUint32(10, offs, Endian.little);                                         // 2.7 where the pixels start
  b.setUint32(14, 40, Endian.little);                                           // 2.7 BITMAPINFOHEADER
  b.setInt32(18, w, Endian.little);                                             // 2.7
  b.setInt32(22, h, Endian.little);                                             // 2.7 positive: bottom-up, as now
  b.setUint16(26, 1, Endian.little);                                            // 2.7 planes
  b.setUint16(28, 8, Endian.little);                                            // 2.7 8 bits per pixel
  b.setUint32(30, 0, Endian.little);                                            // 2.7 no compression
  b.setUint32(34, rowBytes * h, Endian.little);                                 // 2.7
  b.setInt32(38, 2835, Endian.little);                                          // 2.7 72 dpi, not used by the prop
  b.setInt32(42, 2835, Endian.little);                                          // 2.7
  b.setUint32(46, 256, Endian.little);                                          // 2.7 colours in the table
  b.setUint32(50, 0, Endian.little);                                            // 2.7 all important
  for (int k = 0; k < palette.length; k++) {                                    // 2.7 table: blue, green, red, 0
    b.setUint8(54 + k * 4, palette[k] & 0xFF);                                  // 2.7
    b.setUint8(54 + k * 4 + 1, (palette[k] >> 8) & 0xFF);                       // 2.7
    b.setUint8(54 + k * 4 + 2, (palette[k] >> 16) & 0xFF);                      // 2.7
  }                                                                             // 2.7 unused entries stay 0
  for (int row = 0; row < h; row++) {                                           // 2.7 file row 0 = bottom picture row
    final int y = h - 1 - row;                                                  // 2.7
    final int start = offs + row * rowBytes;                                    // 2.7
    for (int x = 0; x < w; x++) {                                               // 2.7
      b.setUint8(start + x, index[rgb[y * w + x]]!);                            // 2.7
    }                                                                           // 2.7
  }                                                                             // 2.7
  return b.buffer.asUint8List();                                                // 2.7
}                                                                               // 2.7
int _dist2(int a, int b) {                                                      // 2.7
  final dr = ((a >> 16) & 0xFF) - ((b >> 16) & 0xFF);                           // 2.7
  final dg = ((a >> 8) & 0xFF) - ((b >> 8) & 0xFF);                             // 2.7
  final db = (a & 0xFF) - (b & 0xFF);                                           // 2.7
  return dr * dr + dg * dg + db * db;                                           // 2.7
}                                                                               // 2.7
/// Splits [colours] into at most [n] boxes: each time the box with the widest  // 2.7
/// colour range is cut at its pixel-weighted median along that channel.        // 2.7
List<List<int>> _medianCut(List<int> colours, Map<int, int> counts, int n) {   // 2.7
  if (colours.isEmpty) return [];                                               // 2.7
  int ch(int c, int s) => (c >> s) & 0xFF;                                      // 2.7 s: 16 red, 8 green, 0 blue
  (int, int) widest(List<int> box) {                                            // 2.7 (range, shift)
    int best = -1, shift = 16;                                                  // 2.7
    for (final s in const [16, 8, 0]) {                                         // 2.7
      int lo = 255, hi = 0;                                                     // 2.7
      for (final c in box) { final v = ch(c, s); if (v < lo) lo = v; if (v > hi) hi = v; } // 2.7
      if (hi - lo > best) { best = hi - lo; shift = s; }                        // 2.7
    }                                                                           // 2.7
    return (best, shift);                                                       // 2.7
  }                                                                             // 2.7
  final boxes = <List<int>>[List<int>.from(colours)];                           // 2.7
  while (boxes.length < n) {                                                    // 2.7
    int pick = -1, pickRange = 0, pickShift = 16;                               // 2.7
    for (int i = 0; i < boxes.length; i++) {                                    // 2.7
      if (boxes[i].length < 2) continue;                                        // 2.7
      final (r, s) = widest(boxes[i]);                                          // 2.7
      if (r > pickRange) { pickRange = r; pick = i; pickShift = s; }            // 2.7
    }                                                                           // 2.7
    if (pick < 0) break;                                                        // 2.7 nothing left to split
    final box = boxes[pick]..sort((a, b) => ch(a, pickShift).compareTo(ch(b, pickShift))); // 2.7
    int total = 0;                                                              // 2.7
    for (final c in box) total += counts[c]!;                                   // 2.7
    int run = 0, cut = 1;                                                       // 2.7
    for (int i = 0; i < box.length - 1; i++) {                                  // 2.7
      run += counts[box[i]]!;                                                   // 2.7
      cut = i + 1;                                                              // 2.7
      if (run * 2 >= total) break;                                              // 2.7
    }                                                                           // 2.7
    boxes[pick] = box.sublist(0, cut);                                          // 2.7
    boxes.add(box.sublist(cut));                                                // 2.7
  }                                                                             // 2.7
  return boxes;                                                                 // 2.7
}                                                                               // 2.7
/// Pixel-weighted average of a box. If that rounds to pure black, the box's    // 2.7
/// most used colour is used instead, so nothing non-black becomes pure black.  // 2.7
int _boxColour(List<int> box, Map<int, int> counts) {                           // 2.7
  int r = 0, g = 0, bl = 0, n = 0, top = box.first, topN = 0;                   // 2.7
  for (final c in box) {                                                        // 2.7
    final k = counts[c]!;                                                       // 2.7
    r += ((c >> 16) & 0xFF) * k; g += ((c >> 8) & 0xFF) * k; bl += (c & 0xFF) * k; n += k; // 2.7
    if (k > topN) { topN = k; top = c; }                                        // 2.7
  }                                                                             // 2.7
  final v = ((r / n).round() << 16) | ((g / n).round() << 8) | (bl / n).round(); // 2.7
  return v == 0 ? top : v;                                                      // 2.7
}                                                                               // 2.7
/// Clear dark pixels: any pixel whose brightest colour channel is [limit] or  // 2.7
/// less becomes black (LED off). Everything else is left exactly as it is.     // 2.7
PixelGrid darkToBlack(PixelGrid g, int limit) {                                 // 2.7
  final out = g.copy();                                                         // 2.7
  for (int i = 0; i < out.px.length; i++) {                                     // 2.7
    final v = out.px[i];                                                        // 2.7
    final r = (v >> 16) & 0xFF, gr = (v >> 8) & 0xFF, b = v & 0xFF;             // 2.7
    final m = r > gr ? (r > b ? r : b) : (gr > b ? gr : b);                     // 2.7 brightest channel
    if (m <= limit) out.px[i] = PixelGrid.off;                                  // 2.7
  }                                                                             // 2.7
  return out;                                                                   // 2.7
}                                                                               // 2.7
// ---- Dragon animation (prop type 'd'): frames stacked in one 8-bit BMP ----  // 2.7
/// Frames in a dragon animation file, or null if [header] isn't one.  // 2.7
/// An animation is an 8-bit BMP, w wide, w x N high (N >= 2), with the  // 2.7
/// (w is 71 for the new hardware; old files are 64, still read)
/// frame count N in bytes 8-9 (bfReserved2) and the frame time in ms in  // 2.7
/// bytes 6-7 (bfReserved1). Needs at least the first 30 bytes of the file.  // 2.7
int? dragonAnimFrameCount(Uint8List header) {  // 2.7
  if (header.length < 30) return null;  // 2.7
  if (header[0] != 0x42 || header[1] != 0x4D) return null;  // 2.7
  final b = ByteData.sublistView(header);  // 2.7
  final int w = b.getInt32(18, Endian.little);  // 2.7
  final int h = b.getInt32(22, Endian.little);  // 2.7
  final int bpp = b.getUint16(28, Endian.little);  // 2.7
  final int n = b.getUint16(8, Endian.little);  // 2.7
  if (w <= 0 || bpp != 8 || h < 2 * w || h % w != 0) return null;  // was: w != 64, h % 64 (any square frame, like the firmware)
  if (n != h ~/ w) return null;  // was: h ~/ 64
  return n;  // 2.7
}  // 2.7
/// Frame time in ms stored in a dragon animation file (bytes 6-7).  // 2.7
int dragonAnimFrameMs(Uint8List header) =>  // 2.7
    ByteData.sublistView(header).getUint16(6, Endian.little);  // 2.7
/// The dragon animation file for [frames] (each 71 x 71): one 8-bit BMP,  // 2.7
/// 71 wide and 71 x N high, full 256-entry colour table shared by all frames,  // 2.7
/// rows padded to 4 bytes (72), positive height. Frame k is file rows 71k..71k+70  // 2.7
/// in stored order, each laid out like a normal 71 x 71 dragon upload  // 2.7
/// (file row c of a frame = editor column c; pixel x = LED x). Colours follow  // 2.7
/// dragonBmp8: exact if 256 or fewer, else median cut, no dithering, pure  // 2.7
/// black stays pure black and nothing else becomes pure black.  // 2.7
/// [frameMs] goes in bytes 6-7, the frame count in bytes 8-9.  // 2.7
Uint8List dragonAnimBmp8(List<PixelGrid> frames, int frameMs) {  // 2.7
  const int black = 0x000000;  // 2.7
  final int w = frames.first.cols;  // the frame size (71); was const 64
  final int n = frames.length;  // 2.7
  final int h = w * n;  // was 64 * n
  final counts = <int, int>{};  // 2.7
  for (final f in frames) {  // 2.7
    for (final v in f.px) {  // 2.7
      final c = v & 0xFFFFFF;  // 2.7
      counts[c] = (counts[c] ?? 0) + 1;  // 2.7
    }  // 2.7
  }  // 2.7
  final palette = <int>[];  // 2.7
  final index = <int, int>{};  // 2.7
  if (counts.length <= 256) {  // 2.7
    for (final c in counts.keys) {  // 2.7
      index[c] = palette.length;  // 2.7
      palette.add(c);  // 2.7
    }  // 2.7
  } else {  // 2.7
    final hasBlack = counts.containsKey(black);  // 2.7
    if (hasBlack) { index[black] = 0; palette.add(black); }  // 2.7
    final others = counts.keys.where((c) => c != black).toList();  // 2.7
    final boxes = _medianCut(others, counts, 256 - palette.length);  // 2.7
    final start = palette.length;  // 2.7
    for (final box in boxes) palette.add(_boxColour(box, counts));  // 2.7
    for (final c in others) {  // 2.7
      int best = start, bestD = 1 << 30;  // 2.7
      for (int k = start; k < palette.length; k++) {  // 2.7
        final d = _dist2(c, palette[k]);  // 2.7
        if (d < bestD) { bestD = d; best = k; }  // 2.7
      }  // 2.7
      index[c] = best;  // 2.7
    }  // 2.7
  }  // 2.7
  final int rowBytes = _rowBytes8(w);  // padded to 4 bytes (72 for 71); was w (64 needed none)
  const int offs = 54 + 256 * 4;  // 2.7
  final int size = offs + rowBytes * h;  // 2.7
  final b = ByteData(size);  // 2.7
  b.setUint8(0, 0x42); b.setUint8(1, 0x4D);  // 2.7
  b.setUint32(2, size, Endian.little);  // 2.7
  b.setUint16(6, frameMs.clamp(1, 65535), Endian.little);  // 2.7
  b.setUint16(8, n, Endian.little);  // 2.7
  b.setUint32(10, offs, Endian.little);  // 2.7
  b.setUint32(14, 40, Endian.little);  // 2.7
  b.setInt32(18, w, Endian.little);  // 2.7
  b.setInt32(22, h, Endian.little);  // 2.7
  b.setUint16(26, 1, Endian.little);  // 2.7
  b.setUint16(28, 8, Endian.little);  // 2.7
  b.setUint32(30, 0, Endian.little);  // 2.7
  b.setUint32(34, rowBytes * h, Endian.little);  // 2.7
  b.setInt32(38, 2835, Endian.little);  // 2.7
  b.setInt32(42, 2835, Endian.little);  // 2.7
  b.setUint32(46, 256, Endian.little);  // 2.7
  b.setUint32(50, 0, Endian.little);  // 2.7
  for (int k = 0; k < palette.length; k++) {  // 2.7
    b.setUint8(54 + k * 4, palette[k] & 0xFF);  // 2.7
    b.setUint8(54 + k * 4 + 1, (palette[k] >> 8) & 0xFF);  // 2.7
    b.setUint8(54 + k * 4 + 2, (palette[k] >> 16) & 0xFF);  // 2.7
  }  // 2.7
  for (int k = 0; k < n; k++) {  // 2.7
    final g = frames[k];  // 2.7
    for (int c = 0; c < w; c++) {  // was 64
      final int start = offs + (w * k + c) * rowBytes;  // was 64 * k
      for (int x = 0; x < w; x++) {  // was 64 (padding bytes stay 0)
        b.setUint8(start + x, index[g.at(x, c) & 0xFFFFFF]!);  // 2.7
      }  // 2.7
    }  // 2.7
  }  // 2.7
  return b.buffer.asUint8List();  // 2.7
}  // 2.7
/// [bytes] (a dragon animation file) with only [keep] evenly spread frames  // 2.7
/// (frame k*N/keep), the frame time stretched so it runs for about the same  // 2.7
/// time. The colour table and frame layout are copied unchanged.  // 2.7
Uint8List dragonAnimKeepFrames(Uint8List bytes, int keep) {  // 2.7
  final int n = dragonAnimFrameCount(bytes) ?? 0;  // 2.7
  if (n < 2 || keep >= n || keep < 2) return bytes;  // 2.7
  final hb = ByteData.sublistView(bytes);
  final int w = hb.getInt32(18, Endian.little);  // frame size from the file (71, or 64 for old files)
  final int offs = hb.getUint32(10, Endian.little), fb = _rowBytes8(w) * w;  // was const 1078, 4096
  final int ms = dragonAnimFrameMs(bytes);  // 2.7
  final out = Uint8List(offs + fb * keep);  // 2.7
  out.setRange(0, offs, bytes);  // 2.7
  for (int k = 0; k < keep; k++) {  // 2.7
    final int src = (k * n) ~/ keep;  // 2.7
    out.setRange(offs + fb * k, offs + fb * (k + 1), bytes, offs + fb * src);  // 2.7
  }  // 2.7
  final b = ByteData.sublistView(out);  // 2.7
  b.setUint32(2, out.length, Endian.little);  // 2.7
  b.setUint16(6, ((ms < 20 ? 100 : ms) * n / keep).round().clamp(20, 65535), Endian.little);  // 2.7
  b.setUint16(8, keep, Endian.little);  // 2.7
  b.setInt32(22, w * keep, Endian.little);  // was 64 * keep
  b.setUint32(34, fb * keep, Endian.little);  // 2.7
  return out;  // 2.7
}  // 2.7
/// A dragon animation file read back into its frames (each w x w: 71, or 64 for old files, laid  // 2.7
/// out as the editor uses them) and its frame time in ms. null if [bytes]  // 2.7
/// isn't a dragon animation.  // 2.7
(List<PixelGrid>, int)? dragonAnimFramesFromBytes(Uint8List bytes) {  // 2.7
  final int? n = dragonAnimFrameCount(bytes);  // 2.7
  if (n == null) return null;  // 2.7
  final b = ByteData.sublistView(bytes);  // 2.7
  final int offs = b.getUint32(10, Endian.little);  // 2.7
  final int w = b.getInt32(18, Endian.little);  // frame size from the file
  final int rowBytes = _rowBytes8(w);  // rows padded to 4 bytes
  if (bytes.length < offs + rowBytes * w * n) return null;  // was 4096 * n
  final colours = List<int>.generate(256, (k) =>  // 2.7
      0xFF000000 | (bytes[54 + k * 4 + 2] << 16) | (bytes[54 + k * 4 + 1] << 8) | bytes[54 + k * 4]);  // 2.7
  final frames = <PixelGrid>[];  // 2.7
  for (int k = 0; k < n; k++) {  // 2.7
    final g = PixelGrid(w, w);  // was 64, 64
    for (int c = 0; c < w; c++) {  // was 64
      final int start = offs + (w * k + c) * rowBytes;  // was (64 * k + c) * 64
      for (int x = 0; x < w; x++) {  // was 64
        g.set(x, c, colours[bytes[start + x]]);  // 2.7
      }  // 2.7
    }  // 2.7
    frames.add(g);  // 2.7
  }  // 2.7
  final int ms = dragonAnimFrameMs(bytes);  // 2.7
  return (frames, ms < 20 ? 100 : ms);  // 2.7
}  // 2.7
