// Text for the image editor: turns words into a pattern of lit LEDs.
//
// Fonts: "Pixel" is a built-in 5 x 7 LED font (capitals only; Narrow uses a
// 3 x 7 version). The others are real fonts, bundled in assets/google_fonts/
// and loaded through google_fonts. They are drawn at a large size, then
// sampled down to the chosen height in LEDs.
//
// Styles: Normal, Bold, Narrow, Wide, Slanted change the letters;
// Outline, Shadow, Dotted are applied afterwards to the LED pattern.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/painting.dart';
import 'package:google_fonts/google_fonts.dart';

/// (family name used by google_fonts, name shown in the list)
const List<(String, String)> kTextFonts = [
  ('Pixel', 'Pixel (LED font)'),
  ('Exo 2', 'Exo 2'),
  ('Inter', 'Inter'),
  ('Bebas Neue', 'Bebas Neue'),
  ('Orbitron', 'Orbitron'),
  ('Audiowide', 'Audiowide'),
  ('Bungee', 'Bungee'),
  ('Press Start 2P', 'Press Start 2P'),
  ('VT323', 'VT323'),
  ('Roboto Slab', 'Roboto Slab'),
  ('Pacifico', 'Pacifico'),
  ('Lobster', 'Lobster'),
  ('Permanent Marker', 'Permanent Marker'),
];

const List<String> kTextStyles = [
  'Normal', 'Bold', 'Narrow', 'Wide', 'Slanted', 'Outline', 'Shadow', 'Dotted'
];

/// Text as LEDs: [grid] rows of [w] values. 0 = off, 1 = the text colour,
/// 2 = the dimmer shadow colour.
class TextMask {
  TextMask(this.h, this.w, this.grid);
  final int h, w;
  final List<Uint8List> grid;
  static final TextMask empty = TextMask(0, 0, const <Uint8List>[]);
}

const Map<String, String> _pixelFont = {
  'A': '01110100011000111111100011000110001',
  'B': '11110100011000111110100011000111110',
  'C': '01110100011000010000100001000101110',
  'D': '11110100011000110001100011000111110',
  'E': '11111100001000011110100001000011111',
  'F': '11111100001000011110100001000010000',
  'G': '01110100011000010111100011000101111',
  'H': '10001100011000111111100011000110001',
  'I': '01110001000010000100001000010001110',
  'J': '00111000100001000010000101001001100',
  'K': '10001100101010011000101001001010001',
  'L': '10000100001000010000100001000011111',
  'M': '10001110111010110101100011000110001',
  'N': '10001110011010110011100011000110001',
  'O': '01110100011000110001100011000101110',
  'P': '11110100011000111110100001000010000',
  'Q': '01110100011000110001101011001001101',
  'R': '11110100011000111110101001001010001',
  'S': '01111100001000001110000010000111110',
  'T': '11111001000010000100001000010000100',
  'U': '10001100011000110001100011000101110',
  'V': '10001100011000110001100010101000100',
  'W': '10001100011000110101101011010101010',
  'X': '10001100010101000100010101000110001',
  'Y': '10001100010101000100001000010000100',
  'Z': '11111000010001000100010001000011111',
  '0': '01110100011001110101110011000101110',
  '1': '00100011000010000100001000010001110',
  '2': '01110100010000100010001000100011111',
  '3': '11110000010000101110000010000111110',
  '4': '00010001100101010010111110001000010',
  '5': '11111100001111000001000011000101110',
  '6': '00110010001000011110100011000101110',
  '7': '11111000010001000100010000100001000',
  '8': '01110100011000101110100011000101110',
  '9': '01110100011000101111000010001001100',
  ' ': '00000000000000000000000000000000000',
  '.': '00000000000000000000000000110001100',
  ',': '00000000000000000000011000010001000',
  '!': '00100001000010000100001000000000100',
  '?': '01110100010000100010001000000000100',
  '-': '00000000000000011111000000000000000',
  '+': '00000001000010011111001000010000000',
  ':': '00000011000110000000011000110000000',
  '\'': '00100001000100000000000000000000000',
  '&': '01100100101010001000101011001001101',
  '/': '00001000100001000100010000100010000',
  '#': '01010010101111101010111110101001010',
  '*': '00000101010111011111011101010100000',
};

const Map<String, String> _narrowFont = {
  'A': '010101101111101101101',
  'B': '110101101110101101110',
  'C': '011100100100100100011',
  'D': '110101101101101101110',
  'E': '111100100110100100111',
  'F': '111100100110100100100',
  'G': '011100100101101101011',
  'H': '101101101111101101101',
  'I': '111010010010010010111',
  'J': '001001001001001101010',
  'K': '101101110100110101101',
  'L': '100100100100100100111',
  'M': '101111111101101101101',
  'N': '101101111111111101101',
  'O': '010101101101101101010',
  'P': '110101101110100100100',
  'Q': '010101101101101110011',
  'R': '110101101110110101101',
  'S': '011100100010001001110',
  'T': '111010010010010010010',
  'U': '101101101101101101111',
  'V': '101101101101101101010',
  'W': '101101101101111111101',
  'X': '101101101010101101101',
  'Y': '101101101010010010010',
  'Z': '111001001010100100111',
  '0': '111101101101101101111',
  '1': '010110010010010010111',
  '2': '110001001010100100111',
  '3': '110001001010001001110',
  '4': '101101101111001001001',
  '5': '111100100110001001110',
  '6': '011100100110101101010',
  '7': '111001001010010010010',
  '8': '010101101010101101010',
  '9': '010101101011001001110',
  ' ': '000000000000000000000',
  '.': '000000000000000000010',
  ',': '000000000000000010100',
  '!': '010010010010010000010',
  '?': '110001001010010000010',
  '-': '000000000111000000000',
  '+': '000000010111010000000',
  ':': '000010000000000010000',
  '\'': '010010000000000000000',
  '/': '001001010010010100100',
  '*': '000101010111010101000',
};


/// The text in the pixel font as 7 strings of '0'/'1'.
List<String> _pixelRows(String text, String style) {
  final narrow = style == 'Narrow';
  final int srcW = narrow ? 3 : 5;
  final set = narrow ? _narrowFont : _pixelFont;
  final rows = List<String>.filled(7, '');
  final chars = text.toUpperCase().split('');
  for (int i = 0; i < chars.length; i++) {
    final g = set[chars[i]] ?? set['?']!;
    final int gw = style == 'Bold' ? srcW + 1 : srcW;
    for (int y = 0; y < 7; y++) {
      final line = StringBuffer();
      for (int x = 0; x < gw; x++) {
        bool on = x < srcW && g[y * srcW + x] == '1';
        if (style == 'Bold' && x > 0 && g[y * srcW + x - 1] == '1') on = true;
        line.write(style == 'Wide' ? (on ? '11' : '00') : (on ? '1' : '0'));
      }
      rows[y] += line.toString() + (i < chars.length - 1 ? '0' : '');
    }
  }
  if (style == 'Slanted') {
    for (int y = 0; y < 7; y++) {
      final k = (6 - y) ~/ 2;
      rows[y] = '000'.substring(0, k) + rows[y] + '000'.substring(0, 3 - k);
    }
  }
  return rows;
}

/// The 7-row pixel font stretched to [h] rows, width in proportion.
List<Uint8List> _scalePixel(List<String> rows, int h) {
  final int bw = rows[0].length;
  final int w = bw == 0 ? 0 : math.max(1, (bw * h / 7).round());
  final grid = <Uint8List>[];
  for (int y = 0; y < h; y++) {
    final line = Uint8List(w);
    final src = rows[(y * 7) ~/ h];
    for (int x = 0; x < w; x++) {
      if (src[(x * bw) ~/ w] == '1') line[x] = 1;
    }
    grid.add(line);
  }
  return grid;
}

final Map<String, List<Uint8List>?> _rasterCache = {};

/// A real font: draw the text large, find the inked area, then sample it to [h] LEDs high.
Future<List<Uint8List>?> _rasterFont(
    String text, String family, int h, String style) async {
  if (text.trim().isEmpty) return null;
  final key = '$text|$family|$h|$style';
  if (_rasterCache.containsKey(key)) return _rasterCache[key];

  final weight = style == 'Bold' ? FontWeight.w700 : FontWeight.w400;
  final double sx = style == 'Narrow' ? 0.65 : (style == 'Wide' ? 1.6 : 1.0);
  final double skew = style == 'Slanted' ? 0.25 : 0.0;
  // Big enough to sample from, small enough for long text.
  double size = 160;
  final estimate = text.length * size * 0.75 * sx;
  if (estimate > 6000) size = size * 6000 / estimate;
  if (size < 24) size = 24;

  final TextStyle ts;
  try {
    ts = GoogleFonts.getFont(family,
        fontSize: size, fontWeight: weight, color: const Color(0xFFFFFFFF));
  } catch (_) {
    return null; // not a font google_fonts knows
  }
  try {
    await GoogleFonts.pendingFonts([ts]); // wait for the bundled file to load
  } catch (_) {}
  final tp = TextPainter(
      text: TextSpan(text: text, style: ts),
      textDirection: TextDirection.ltr,
      maxLines: 1)
    ..layout();
  final double pad = size * 0.5;
  final int imgW = (tp.width * sx + skew * tp.height + 2 * pad).ceil();
  final int imgH = (tp.height + 2 * pad).ceil();
  if (imgW <= 0 || imgH <= 0) return null;

  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  canvas.translate(pad + skew * tp.height, pad);
  canvas.skew(-skew, 0); // top of the letters leans to the right
  canvas.scale(sx, 1);
  tp.paint(canvas, Offset.zero);
  final picture = rec.endRecording();
  final img = await picture.toImage(imgW, imgH);
  final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  img.dispose();
  picture.dispose();
  tp.dispose();
  if (data == null) return null;

  int alpha(int x, int y) => data.getUint8((y * imgW + x) * 4 + 3);
  // Inked area
  int top = imgH, bottom = -1, left = imgW, right = -1;
  for (int y = 0; y < imgH; y++) {
    for (int x = 0; x < imgW; x++) {
      if (alpha(x, y) > 40) {
        if (y < top) top = y;
        if (y > bottom) bottom = y;
        if (x < left) left = x;
        if (x > right) right = x;
      }
    }
  }
  if (bottom < 0) {
    _rasterCache[key] = null;
    return null;
  }
  final int bh = bottom - top + 1, bw = right - left + 1;
  final int w = math.max(1, (bw * h / bh).round());
  final grid = <Uint8List>[];
  for (int y = 0; y < h; y++) {
    final line = Uint8List(w);
    final int y0 = top + (y * bh) ~/ h;
    int y1 = top + ((y + 1) * bh) ~/ h;
    if (y1 <= y0) y1 = y0 + 1;
    for (int x = 0; x < w; x++) {
      final int x0 = left + (x * bw) ~/ w;
      int x1 = left + ((x + 1) * bw) ~/ w;
      if (x1 <= x0) x1 = x0 + 1;
      int sum = 0, n = 0;
      for (int yy = y0; yy < y1 && yy < imgH; yy++) {
        for (int xx = x0; xx < x1 && xx < imgW; xx++) {
          sum += alpha(xx, yy);
          n++;
        }
      }
      if (n > 0 && sum / n > 110) line[x] = 1;
    }
    grid.add(line);
  }
  _rasterCache[key] = grid;
  return grid;
}

/// The text as LEDs, [h] LEDs high, with the chosen font and style.
Future<TextMask> buildTextMask(
    String text, String family, String style, int h) async {
  if (text.isEmpty || h < 1) return TextMask.empty;
  List<Uint8List>? real;
  if (family != 'Pixel') real = await _rasterFont(text, family, h, style);
  // Copy, so the cached drawing is never changed by the styles below
  final List<Uint8List> grid = real != null
      ? [for (final l in real) Uint8List.fromList(l)]
      : _scalePixel(_pixelRows(text, style), h);
  final int w = grid.isEmpty ? 0 : grid[0].length;
  if (w == 0) return TextMask.empty;
  bool on(int y, int x) =>
      y >= 0 && y < h && x >= 0 && x < w && grid[y][x] == 1;

  if (style == 'Outline' && h >= 7) {
    // Keep only the edge of each letter
    final int t = math.max(1, (h / 14).round());
    final out = <Uint8List>[];
    for (int y = 0; y < h; y++) {
      final line = Uint8List(w);
      for (int x = 0; x < w; x++) {
        if (!on(y, x)) continue;
        for (int d = 1; d <= t; d++) {
          if (!on(y - d, x) || !on(y + d, x) || !on(y, x - d) || !on(y, x + d)) {
            line[x] = 1;
            break;
          }
        }
      }
      out.add(line);
    }
    return TextMask(h, w, out);
  }
  if (style == 'Dotted') {
    // Every other LED
    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        if (x % 2 != 0 || y % 2 != 0) grid[y][x] = 0;
      }
    }
    return TextMask(h, w, grid);
  }
  if (style == 'Shadow') {
    // A dimmer copy, down and to the right
    final int o = math.max(1, (h / 14).round());
    final out = <Uint8List>[];
    for (int y = 0; y < h + o; y++) {
      final line = Uint8List(w + o);
      for (int x = 0; x < w + o; x++) {
        if (on(y, x)) {
          line[x] = 1;
        } else if (on(y - o, x - o)) {
          line[x] = 2;
        }
      }
      out.add(line);
    }
    return TextMask(h + o, w + o, out);
  }
  return TextMask(h, w, grid);
}

/// The shadow colour: the text colour at about a third of its brightness.
int dimColour(int argb) {
  final r = ((argb >> 16) & 0xFF) ~/ 3;
  final g = ((argb >> 8) & 0xFF) ~/ 3;
  final b = (argb & 0xFF) ~/ 3;
  return 0xFF000000 | (r << 16) | (g << 8) | b;
}
