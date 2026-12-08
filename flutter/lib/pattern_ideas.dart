// "Ideas": the app makes up a few LED-friendly patterns from keywords or
// chosen shapes and colours. Everything is drawn here, so it's instant and
// works offline. Opened from the image editor's "New image" page.

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/ui_kit.dart';
import 'package:PixelProps/pattern_bmp.dart';

// ---------------------------------------------------------------- colours

class _Palette {
  const _Palette(this.name, this.colours);
  final String name;
  final List<Color> colours;
}

const List<_Palette> _palettes = [
  _Palette('Rainbow', [
    Color(0xFFFF2020), Color(0xFFFF8C00), Color(0xFFFFE000),
    Color(0xFF20E040), Color(0xFF20A0FF), Color(0xFF8040FF), Color(0xFFFF30C0),
  ]),
  _Palette('Fire', [Color(0xFFFF1000), Color(0xFFFF5A00), Color(0xFFFFA000), Color(0xFFFFE040)]),
  _Palette('Ocean', [Color(0xFF0030FF), Color(0xFF0090FF), Color(0xFF00E0FF), Color(0xFF00FFB0)]),
  _Palette('Neon', [Color(0xFFFF00C8), Color(0xFF00FFE0), Color(0xFFB0FF00), Color(0xFF9000FF)]),
  _Palette('Pastel', [Color(0xFFFF9EC8), Color(0xFFA8D8FF), Color(0xFFC8FFB0), Color(0xFFFFE8A0), Color(0xFFD8B8FF)]),
  _Palette('Ice', [Color(0xFFFFFFFF), Color(0xFF90E8FF), Color(0xFF3088FF), Color(0xFFB0C8FF)]),
  _Palette('Forest', [Color(0xFF00A020), Color(0xFF60E020), Color(0xFFC0FF40), Color(0xFF008060)]),
  _Palette('Sunset', [Color(0xFFFF3060), Color(0xFFFF7020), Color(0xFFFFC030), Color(0xFFA020C0)]),
  _Palette('Candy', [Color(0xFFFF2080), Color(0xFFFFFFFF), Color(0xFFFF80C0), Color(0xFFFF0040)]),
  _Palette('Halloween', [Color(0xFFFF6000), Color(0xFF8000FF), Color(0xFF40FF00)]),
  _Palette('Christmas', [Color(0xFFFF0000), Color(0xFF00C030), Color(0xFFFFFFFF), Color(0xFFFFC000)]),
];

// ---------------------------------------------------------------- shapes

enum _Shape {
  stripes, zigzag, waves, chequers, dots, sparkles, hearts, stars, gradient,
  // Dragon (round) designs
  spiral, sunburst, rings, petals, mandala,
}

const Map<_Shape, String> _shapeNames = {
  _Shape.stripes: 'Stripes',
  _Shape.zigzag: 'Zig-zags',
  _Shape.waves: 'Waves',
  _Shape.chequers: 'Chequers',
  _Shape.dots: 'Dots',
  _Shape.sparkles: 'Sparkles',
  _Shape.hearts: 'Hearts',
  _Shape.stars: 'Stars',
  _Shape.gradient: 'Smooth fade',
  _Shape.spiral: 'Spiral',
  _Shape.sunburst: 'Sunburst',
  _Shape.rings: 'Rings',
  _Shape.petals: 'Petals',
  _Shape.mandala: 'Mandala',
};

const List<_Shape> _straightShapes = [
  _Shape.stripes, _Shape.zigzag, _Shape.waves, _Shape.chequers, _Shape.dots,
  _Shape.sparkles, _Shape.hearts, _Shape.stars, _Shape.gradient,
];

const List<_Shape> _roundShapes = [
  _Shape.spiral, _Shape.sunburst, _Shape.rings, _Shape.petals, _Shape.mandala,
  _Shape.sparkles, _Shape.stars, _Shape.hearts,
];

// Keywords -> colours and shapes
const Map<String, String> _wordPalette = {
  'rainbow': 'Rainbow', 'colourful': 'Rainbow', 'colorful': 'Rainbow', 'pride': 'Rainbow',
  'fire': 'Fire', 'flame': 'Fire', 'flames': 'Fire', 'hot': 'Fire', 'lava': 'Fire', 'sun': 'Fire',
  'ocean': 'Ocean', 'sea': 'Ocean', 'water': 'Ocean', 'blue': 'Ocean', 'beach': 'Ocean',
  'neon': 'Neon', 'rave': 'Neon', 'party': 'Neon', 'disco': 'Neon', 'electric': 'Neon',
  'pastel': 'Pastel', 'soft': 'Pastel', 'baby': 'Pastel', 'spring': 'Pastel',
  'ice': 'Ice', 'snow': 'Ice', 'winter': 'Ice', 'frost': 'Ice', 'cold': 'Ice',
  'forest': 'Forest', 'green': 'Forest', 'nature': 'Forest', 'leaf': 'Forest', 'jungle': 'Forest',
  'sunset': 'Sunset', 'dusk': 'Sunset', 'summer': 'Sunset',
  'candy': 'Candy', 'pink': 'Candy', 'love': 'Candy', 'valentine': 'Candy', 'sweet': 'Candy',
  'halloween': 'Halloween', 'spooky': 'Halloween', 'pumpkin': 'Halloween',
  'christmas': 'Christmas', 'xmas': 'Christmas', 'festive': 'Christmas',
};

const Map<String, _Shape> _wordShape = {
  'stripe': _Shape.stripes, 'stripes': _Shape.stripes, 'lines': _Shape.stripes,
  'zigzag': _Shape.zigzag, 'zig': _Shape.zigzag, 'lightning': _Shape.zigzag, 'storm': _Shape.zigzag,
  'wave': _Shape.waves, 'waves': _Shape.waves, 'sea': _Shape.waves, 'ocean': _Shape.waves, 'water': _Shape.waves,
  'chequers': _Shape.chequers, 'checkers': _Shape.chequers, 'check': _Shape.chequers, 'squares': _Shape.chequers,
  'dot': _Shape.dots, 'dots': _Shape.dots, 'spots': _Shape.dots, 'bubbles': _Shape.dots,
  'sparkle': _Shape.sparkles, 'sparkles': _Shape.sparkles, 'glitter': _Shape.sparkles, 'snow': _Shape.sparkles,
  'heart': _Shape.hearts, 'hearts': _Shape.hearts, 'love': _Shape.hearts, 'valentine': _Shape.hearts,
  'star': _Shape.stars, 'stars': _Shape.stars, 'space': _Shape.stars, 'night': _Shape.stars, 'galaxy': _Shape.stars,
  'fade': _Shape.gradient, 'smooth': _Shape.gradient, 'gradient': _Shape.gradient, 'calm': _Shape.gradient,
  'spiral': _Shape.spiral, 'swirl': _Shape.spiral, 'vortex': _Shape.spiral, 'hypnotic': _Shape.spiral,
  'sunburst': _Shape.sunburst, 'rays': _Shape.sunburst, 'sun': _Shape.sunburst,
  'rings': _Shape.rings, 'ring': _Shape.rings, 'target': _Shape.rings, 'circles': _Shape.rings,
  'petals': _Shape.petals, 'flower': _Shape.petals, 'flowers': _Shape.petals, 'daisy': _Shape.petals,
  'mandala': _Shape.mandala, 'kaleidoscope': _Shape.mandala, 'pattern': _Shape.mandala,
};

// Small shapes, tiled or placed around a ring ('#' = lit)
const List<String> _heart = [
  '.##.##.',
  '#######',
  '#######',
  '.#####.',
  '..###..',
  '...#...',
];
const List<String> _star = [
  '...#...',
  '...#...',
  '#######',
  '.#####.',
  '..###..',
  '.##.##.',
  '##...##',
];

// ---------------------------------------------------------------- drawing

const int _black = 0xFF000000;

int _argb(Color c, [double bright = 1]) {
  final v = c.toARGB32();
  int ch(int s) => (((v >> s) & 0xFF) * bright).round().clamp(0, 255).toInt();
  return 0xFF000000 | (ch(16) << 16) | (ch(8) << 8) | ch(0);
}

Color _pal(List<Color> p, double t) {
  t = t - t.floorToDouble();
  final double x = t * p.length;
  final int i = x.floor() % p.length;
  return Color.lerp(p[i], p[(i + 1) % p.length], x - x.floorToDouble())!;
}

/// One idea: [leds] x [cols] (for the dragon, the square image of the circle).
PixelGrid _makeIdea(_Shape shape, List<Color> pal, int leds, int cols,
    bool round, math.Random rnd, {double hubRadius = 2.94}) { // was int 6 (old 40 mm hub); new: 18.61 / 225 x 35.5
  final g = PixelGrid(leds, cols);
  final int n = pal.length;
  final double cx = (cols - 1) / 2, cy = (leds - 1) / 2;
  final double maxR = math.min(cols, leds) / 2;

  void sprite(List<String> art, int top, int left, int scale, int colour) {
    for (int y = 0; y < art.length; y++) {
      for (int x = 0; x < art[y].length; x++) {
        if (art[y][x] != '#') continue;
        for (int sy = 0; sy < scale; sy++) {
          for (int sx = 0; sx < scale; sx++) {
            final r = top + y * scale + sy, c = left + x * scale + sx;
            if (r >= 0 && r < leds) g.set(r, ((c % cols) + cols) % cols, colour);
          }
        }
      }
    }
  }

  switch (shape) {
    case _Shape.stripes:
      {
        final double slope = [0.0, 0.5, 1.0, 2.0][rnd.nextInt(4)];
        final double band = math.max(2.0, leds / (3 + rnd.nextInt(5)));
        final bool gaps = rnd.nextBool();
        for (int r = 0; r < leds; r++) {
          for (int c = 0; c < cols; c++) {
            final double v = (r + c * slope) / band;
            if (gaps && v - v.floor() > 0.7) continue;
            g.set(r, c, _argb(pal[v.floor() % n]));
          }
        }
      }
    case _Shape.zigzag:
      {
        final int lines = 1 + rnd.nextInt(3);
        final double period = math.max(4.0, cols / (2 + rnd.nextInt(5)));
        final double thick = math.max(1.0, leds / (10 + rnd.nextInt(10)));
        for (int m = 0; m < lines; m++) {
          final double base = leds * (m + 0.5) / lines;
          final double amp = leds / lines * 0.4;
          final int colour = _argb(pal[(m + rnd.nextInt(n)) % n]);
          for (int c = 0; c < cols; c++) {
            final double t = (c / period) % 1.0;
            final double y = base + amp * (t < 0.5 ? t * 4 - 1 : 3 - t * 4);
            for (int r = (y - thick).floor(); r <= (y + thick).ceil(); r++) {
              if (r >= 0 && r < leds) g.set(r, c, colour);
            }
          }
        }
      }
    case _Shape.waves:
      {
        final int waves = 1 + rnd.nextInt(3);
        final double period = math.max(6.0, cols / (1 + rnd.nextInt(4)));
        final double thick = math.max(1.0, leds / (8 + rnd.nextInt(10)));
        for (int m = 0; m < waves; m++) {
          final double base = leds * (m + 0.5) / waves;
          final double amp = leds / waves * 0.35;
          final double phase = rnd.nextDouble();
          for (int c = 0; c < cols; c++) {
            final double y = base + amp * math.sin(2 * math.pi * (c / period + phase));
            for (int r = (y - thick).floor(); r <= (y + thick).ceil(); r++) {
              if (r >= 0 && r < leds) {
                g.set(r, c, _argb(_pal(pal, m / waves + c / cols)));
              }
            }
          }
        }
      }
    case _Shape.chequers:
      {
        final int s = math.max(2, leds ~/ (3 + rnd.nextInt(6)));
        for (int r = 0; r < leds; r++) {
          for (int c = 0; c < cols; c++) {
            final int br = r ~/ s, bc = c ~/ s;
            if ((br + bc).isOdd) continue;
            g.set(r, c, _argb(pal[(br + bc ~/ 2) % n]));
          }
        }
      }
    case _Shape.dots:
      {
        final int sp = math.max(4, leds ~/ (3 + rnd.nextInt(4)));
        final double rad = sp * (0.2 + rnd.nextDouble() * 0.2);
        for (int r = 0; r < leds; r++) {
          for (int c = 0; c < cols; c++) {
            final int br = r ~/ sp, bc = c ~/ sp;
            final double dy = r - (br + 0.5) * sp, dx = c - (bc + 0.5) * sp;
            if (dx * dx + dy * dy <= rad * rad) {
              g.set(r, c, _argb(pal[(br * 3 + bc) % n]));
            }
          }
        }
      }
    case _Shape.sparkles:
      {
        final double density = 0.03 + rnd.nextDouble() * 0.08;
        for (int r = 0; r < leds; r++) {
          for (int c = 0; c < cols; c++) {
            if (rnd.nextDouble() < density) {
              g.set(r, c, _argb(pal[rnd.nextInt(n)], 0.4 + rnd.nextDouble() * 0.6));
            }
          }
        }
      }
    case _Shape.hearts:
    case _Shape.stars:
      {
        final List<String> art = shape == _Shape.hearts ? _heart : _star;
        if (round) {
          // Placed around a ring
          final int count = 5 + rnd.nextInt(5);
          final double ringR = maxR * (0.55 + rnd.nextDouble() * 0.15);
          final int scale = math.max(1, (maxR / 14).floor());
          for (int i = 0; i < count; i++) {
            final double a = i / count * 2 * math.pi;
            final int top = (cy + ringR * math.sin(a) - art.length * scale / 2).round();
            final int left = (cx + ringR * math.cos(a) - 7 * scale / 2).round();
            sprite(art, top, left, scale, _argb(pal[i % n]));
          }
        } else {
          final int scale = math.max(1, leds ~/ (art.length * (2 + rnd.nextInt(3))));
          final int h = art.length * scale + scale * 2, w = 7 * scale + scale * 3;
          int i = 0;
          for (int top = scale; top + art.length * scale <= leds; top += h) {
            final int shift = (top ~/ h).isOdd ? w ~/ 2 : 0;
            for (int left = shift; left < cols; left += w) {
              sprite(art, top, left, scale, _argb(pal[i++ % n]));
            }
          }
        }
      }
    case _Shape.gradient:
      {
        final double k = rnd.nextDouble() * 2;
        for (int r = 0; r < leds; r++) {
          for (int c = 0; c < cols; c++) {
            g.set(r, c, _argb(_pal(pal, r / leds + k * c / cols)));
          }
        }
      }
    case _Shape.spiral:
    case _Shape.sunburst:
    case _Shape.rings:
    case _Shape.petals:
    case _Shape.mandala:
      {
        final int arms = 2 + rnd.nextInt(5);
        final double twist = 4 + rnd.nextDouble() * 12;
        final int rays = 6 + 2 * rnd.nextInt(7);
        final double ringW = 2 + rnd.nextDouble() * 4;
        final int petals = 3 + rnd.nextInt(6);
        final double mk = 4 + rnd.nextInt(5) * 2.0;
        for (int r = 0; r < leds; r++) {
          for (int c = 0; c < cols; c++) {
            final double dx = c - cx, dy = r - cy;
            final double d = math.sqrt(dx * dx + dy * dy);
            final double a = (math.atan2(dy, dx) + math.pi) / (2 * math.pi); // 0..1
            int? colour;
            switch (shape) {
              case _Shape.spiral:
                final double t = a * arms + d / twist;
                if (t - t.floor() < 0.65) colour = _argb(_pal(pal, t / arms));
              case _Shape.sunburst:
                final int s = (a * rays).floor();
                if (s.isEven) colour = _argb(pal[(s ~/ 2) % n]);
              case _Shape.rings:
                final int b = (d / ringW).floor();
                if (b.isEven) colour = _argb(pal[(b ~/ 2) % n]);
              case _Shape.petals:
                final double edge = maxR * (0.35 + 0.65 * math.cos(petals * a * math.pi).abs());
                if (d < edge) colour = _argb(_pal(pal, d / maxR));
              case _Shape.mandala:
                final double v = math.sin(mk * a * 2 * math.pi) * math.cos(d / ringW);
                if (v > 0.15) colour = _argb(_pal(pal, d / maxR + v * 0.3));
              default:
                break;
            }
            if (colour != null) g.set(r, c, colour);
          }
        }
      }
  }

  // Dragon: nothing outside the circle or on the hub
  if (round) {
    for (int r = 0; r < leds; r++) {
      for (int c = 0; c < cols; c++) {
        final double dx = c - cx, dy = r - cy;
        final double d = math.sqrt(dx * dx + dy * dy);
        if (d > maxR || d < hubRadius) g.set(r, c, _black);
      }
    }
  }
  return g;
}

// ---------------------------------------------------------------- the page

class _Idea {
  _Idea(this.grid, this.label);
  final PixelGrid grid;
  final String label;
  ui.Image? image;
}

/// Shows a few made-up patterns; tapping one returns its [PixelGrid].
class PatternIdeasPage extends StatefulWidget {
  const PatternIdeasPage(
      {super.key, required this.leds, required this.cols, this.dragon = false, this.hubRadius = 2.94}); // was 6
  final int leds;
  final int cols;
  final bool dragon;
  final double hubRadius; // was int

  @override
  State<PatternIdeasPage> createState() => _PatternIdeasPageState();
}

class _PatternIdeasPageState extends State<PatternIdeasPage> {
  static const int _count = 6;
  final TextEditingController _words = TextEditingController();
  final math.Random _rnd = math.Random();
  final Set<_Shape> _shapes = {};
  final Set<String> _colours = {};
  List<_Idea> _ideas = [];

  List<_Shape> get _allShapes => widget.dragon ? _roundShapes : _straightShapes;

  @override
  void initState() {
    super.initState();
    _make();
  }

  @override
  void dispose() {
    _words.dispose();
    for (final i in _ideas) {
      i.image?.dispose();
    }
    super.dispose();
  }

  /// Shapes and colours from the typed words plus the chips chosen
  (List<_Shape>, List<_Palette>) _choices() {
    final shapes = <_Shape>{..._shapes};
    final colours = <String>{..._colours};
    for (final w in _words.text.toLowerCase().split(RegExp(r'[^a-z]+'))) {
      if (w.isEmpty) continue;
      final p = _wordPalette[w];
      if (p != null) colours.add(p);
      final s = _wordShape[w];
      if (s != null && _allShapes.contains(s)) shapes.add(s);
    }
    final List<_Shape> sList = shapes.isEmpty ? _allShapes : shapes.toList();
    final List<_Palette> pList = colours.isEmpty
        ? _palettes
        : _palettes.where((p) => colours.contains(p.name)).toList();
    return (sList, pList);
  }

  void _make() {
    final (shapes, pals) = _choices();
    for (final i in _ideas) {
      i.image?.dispose();
    }
    final ideas = <_Idea>[];
    for (int k = 0; k < _count; k++) {
      final _Shape s = shapes[(k + _rnd.nextInt(shapes.length)) % shapes.length];
      final _Palette p = pals[_rnd.nextInt(pals.length)];
      final grid = _makeIdea(s, p.colours, widget.leds, widget.cols,
          widget.dragon, _rnd, hubRadius: widget.hubRadius);
      ideas.add(_Idea(grid, '${p.name} · ${_shapeNames[s]}'));
    }
    setState(() => _ideas = ideas);
    for (final idea in ideas) {
      _toImage(idea.grid).then((img) {
        if (!mounted || !identical(_ideas, ideas)) {
          img.dispose();
          return;
        }
        setState(() => idea.image = img);
      });
    }
  }

  Future<ui.Image> _toImage(PixelGrid g) {
    final bytes = Uint8List(g.leds * g.cols * 4);
    for (int i = 0; i < g.px.length; i++) {
      final v = g.px[i];
      bytes[i * 4] = (v >> 16) & 0xFF;
      bytes[i * 4 + 1] = (v >> 8) & 0xFF;
      bytes[i * 4 + 2] = v & 0xFF;
      bytes[i * 4 + 3] = 0xFF;
    }
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
        bytes, g.cols, g.leds, ui.PixelFormat.rgba8888, done.complete);
    return done.future;
  }

  void _surprise() {
    _words.clear();
    _shapes.clear();
    _colours.clear();
    _make();
  }

  Widget _ideaCard(_Idea idea, double width) {
    final g = idea.grid;
    // Preview no taller than 160, square pixels
    final double cell = math.min(width / g.cols, 160 / g.leds);
    final Size size = Size(cell * g.cols, cell * g.leds);
    Widget pic = SizedBox.fromSize(
      size: size,
      child: idea.image == null
          ? const ColoredBox(color: Colors.black)
          : RawImage(image: idea.image, fit: BoxFit.fill, filterQuality: FilterQuality.none),
    );
    pic = widget.dragon ? ClipOval(child: pic) : pic;
    return SizedBox(
      width: width,
      child: Material(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context).pop(g),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                Center(child: pic),
                const SizedBox(height: 6),
                Text(idea.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.subtitleText, fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: 'Ideas',
      appBar: PagesAppBar(doleading: true, ptitle: 'Ideas'),
      children: [
        SectionCard(
          title: 'What would you like?',
          icon: Icons.lightbulb_outline_rounded,
          subtitle: 'Type a few words, or pick shapes and colours. Tap an idea to use it.',
          children: [
            TextField(
              controller: _words,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _make(),
              decoration: fieldDecoration(hint: 'For example: fire, waves, stars'),
            ),
            const SizedBox(height: 10),
            const FieldLabel('Shapes'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in _allShapes)
                  choiceChip(
                    label: _shapeNames[s]!,
                    selected: _shapes.contains(s),
                    onTap: () => setState(() =>
                        _shapes.contains(s) ? _shapes.remove(s) : _shapes.add(s)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            const FieldLabel('Colours'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in _palettes)
                  choiceChip(
                    label: p.name,
                    selected: _colours.contains(p.name),
                    onTap: () => setState(() => _colours.contains(p.name)
                        ? _colours.remove(p.name)
                        : _colours.add(p.name)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: PrimaryButton(
                    label: 'Show ideas',
                    icon: Icons.auto_awesome_rounded,
                    onPressed: _make,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SecondaryButton(
                    label: 'Surprise me',
                    icon: Icons.casino_outlined,
                    onPressed: _surprise,
                  ),
                ),
              ],
            ),
          ],
        ),
        LayoutBuilder(builder: (context, box) {
          final double w = (box.maxWidth - 10) / 2;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [for (final i in _ideas) _ideaCard(i, w)],
          );
        }),
      ],
    );
  }
}
