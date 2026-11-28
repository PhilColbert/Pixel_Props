// Pixel data for the image editor, and saving / loading it as a pattern BMP.
//
// How the prop plays a pattern (esp32/main/Bitmap.cpp): it shows one ROW of
// the BMP file at a time, and the pixels along that row go along the LED
// strip. So in the file:
//   width  = number of LEDs on the prop
//   height = number of steps as the prop spins (the editor's columns)
//   file row 0 is played first.
// The editor shows it turned round: LEDs top to bottom, columns left to right.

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
