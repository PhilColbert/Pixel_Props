// Pieces for the first screen ("Pixel Props nearby"): the chasing LED rows,
// the person-with-phone picture, prop types read from the Bluetooth
// advertising, and the signal wording.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:PixelProps/app_theme.dart';

/// Company ID the props advertise with ("HD"). The app already uses this
/// to decide whether a Bluetooth device is a prop.
const int propCompanyId = 17480;

/// Text the props advertise after the company ID. New firmware sends
/// "pixelprops"; older firmware sends "HiDefHoops". Both are 10 letters,
/// and the prop-type letter (when sent) comes straight after.
const List<String> propTags = ['pixelprops', 'HiDefHoops'];

/// True if a scan result is one of our props: the "HD" company ID followed
/// by "pixelprops" or "HiDefHoops".
bool isPixelProp(ScanResult r) {
  final bytes = r.advertisementData.manufacturerData[propCompanyId];
  if (bytes == null || bytes.length < 10) return false;
  final String tag = String.fromCharCodes(bytes.sublist(0, 10));
  return propTags.contains(tag);
}

const List<Color> ledRainbow = [
  Color(0xFFFF3D3D),
  Color(0xFFFF8A3D),
  Color(0xFFFFD23D),
  Color(0xFF3DFF8A),
  Color(0xFF40E0FF),
  Color(0xFF7A5CFF),
  Color(0xFFFF3DC8),
];

// ---------------------------------------------------------------------------
// Prop type from the advertising data
// ---------------------------------------------------------------------------

/// A prop type, as far as the scan can tell.
class PropKind {
  const PropKind(this.letter, this.label, this.glyph, {this.known = true});
  final String letter;
  final String label;
  final PropGlyph glyph;
  final bool known;

  static const PropKind unknown =
      PropKind('', 'Prop', PropGlyph.unknown, known: false);

  /// Same letters as the "Prop type" choice on the Prop setup screen.
  /// The firmware sets up three spokes for 'd' and 'f'.
  static const Map<String, PropKind> byLetter = {
    'h': PropKind('h', 'Hoop', PropGlyph.hoop),
    '3': PropKind('3', 'Poi 36', PropGlyph.poiStick),
    '7': PropKind('7', 'Poi 72', PropGlyph.poiStick),
    '1': PropKind('1', 'Poi 128HD', PropGlyph.poiStick),
    'c': PropKind('c', 'Contact poi', PropGlyph.contact),
    'g': PropKind('g', 'Pixel grenades', PropGlyph.grenade),
    'a': PropKind('a', 'Pixel handles', PropGlyph.handles),
    's': PropKind('s', 'Pixel sword', PropGlyph.sword),
    'd': PropKind('d', 'Pixel dragon', PropGlyph.dragon), // 3 spoke
    'f': PropKind('f', 'Pixel fans', PropGlyph.fans), // also 3 spoke
  };

  /// The props advertise "pixelprops" (or "HiDefHoops") after the company ID.
  /// Newer firmware adds the prop-type letter after it. Older firmware
  /// doesn't, and those props show the generic icon.
  static PropKind fromScan(ScanResult r) {
    final bytes = r.advertisementData.manufacturerData[propCompanyId];
    if (bytes == null || bytes.length <= 10) return unknown;
    final letter = String.fromCharCode(bytes[10]);
    return byLetter[letter] ?? unknown;
  }
}

// ---------------------------------------------------------------------------
// Signal wording (same cut-offs as the signal bars in the top bar)
// ---------------------------------------------------------------------------

class SignalInfo {
  const SignalInfo(this.words, this.colour);
  final String words;
  final Color colour;
}

SignalInfo signalInfo(int rssi) {
  if (rssi >= -60) return const SignalInfo('Strong signal', AppColors.cyan);
  if (rssi >= -75) return const SignalInfo('Good signal', AppColors.cyan);
  if (rssi >= -88) return const SignalInfo('Weak signal', AppColors.orange);
  return const SignalInfo('Very weak signal', Color(0xFFFF6B6B));
}

// ---------------------------------------------------------------------------
// Chasing LED row
// ---------------------------------------------------------------------------

/// A row of LEDs with a light chasing along it. Rainbow, or alternating
/// orange and cyan.
class LedStrip extends StatefulWidget {
  const LedStrip({super.key, this.rainbow = true, this.dot = 7});
  final bool rainbow;
  final double dot;

  @override
  State<LedStrip> createState() => _LedStripState();
}

class _LedStripState extends State<LedStrip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.dot + 6,
      width: double.infinity,
      child: CustomPaint(
        painter: _LedRowPainter(_c, widget.rainbow, widget.dot),
      ),
    );
  }
}

class _LedRowPainter extends CustomPainter {
  _LedRowPainter(this.anim, this.rainbow, this.dot) : super(repaint: anim);
  final Animation<double> anim;
  final bool rainbow;
  final double dot;

  @override
  void paint(Canvas canvas, Size size) {
    final double gap = dot * 1.1;
    final int n = math.max(1, ((size.width + gap) / (dot + gap)).floor());
    final double used = n * dot + (n - 1) * gap;
    double x = (size.width - used) / 2 + dot / 2;
    final double y = size.height / 2;
    final t = anim.value;
    for (int i = 0; i < n; i++) {
      final Color base = rainbow
          ? ledRainbow[i % ledRainbow.length]
          : (i.isEven ? AppColors.orange : AppColors.cyan);
      final double b =
          0.25 + 0.75 * (0.5 + 0.5 * math.sin(2 * math.pi * (t - i * 0.06)));
      canvas.drawCircle(
          Offset(x, y), dot / 2, Paint()..color = base.withValues(alpha: b));
      x += dot + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _LedRowPainter old) =>
      old.rainbow != rainbow || old.dot != dot;
}

/// Orange and cyan stripes, used down the left edge of each prop card.
class LedStripePainter extends CustomPainter {
  const LedStripePainter({this.flip = false});
  final bool flip;

  @override
  void paint(Canvas canvas, Size size) {
    const double h = 6;
    int i = flip ? 1 : 0;
    for (double y = 0; y < size.height; y += h) {
      canvas.drawRect(
          Rect.fromLTWH(0, y, size.width, math.min(h, size.height - y)),
          Paint()..color = i.isEven ? AppColors.orange : AppColors.cyan);
      i++;
    }
  }

  @override
  bool shouldRepaint(covariant LedStripePainter old) => old.flip != flip;
}

// ---------------------------------------------------------------------------
// Person with a phone, Bluetooth waves and links to the props found
// ---------------------------------------------------------------------------

class PropScene extends StatefulWidget {
  const PropScene({super.key, required this.scanning, required this.props});
  final bool scanning;

  /// Types of the props found, in list order. Up to four are drawn.
  final List<PropKind> props;

  @override
  State<PropScene> createState() => _PropSceneState();
}

class _PropSceneState extends State<PropScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 150,
      width: double.infinity,
      child: CustomPaint(
        painter: _ScenePainter(_c, widget.scanning, widget.props),
      ),
    );
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.anim, this.scanning, this.props) : super(repaint: anim);
  final Animation<double> anim;
  final bool scanning;
  final List<PropKind> props;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double t = anim.value;
    final int n = math.min(props.length, 4);

    // Centre the person when nothing has been found yet.
    final double px = n == 0 ? w * 0.36 : math.min(w * 0.2, 80.0);

    final outline = Paint()
      ..color = AppColors.subtitleText
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final body = Paint()..color = const Color(0xFF2B323C);

    // Ground line
    canvas.drawLine(const Offset(10, 132), Offset(w - 10, 132),
        Paint()..color = AppColors.border..strokeWidth = 1);

    // Person
    canvas.drawCircle(Offset(px, 40), 13, body);
    canvas.drawCircle(Offset(px, 40), 13, outline);
    final torso = Path()
      ..moveTo(px - 22, 120)
      ..quadraticBezierTo(px - 22, 64, px, 60)
      ..quadraticBezierTo(px + 22, 64, px + 22, 120)
      ..close();
    canvas.drawPath(torso, body);
    canvas.drawPath(torso, outline);
    final arm = Path()
      ..moveTo(px + 16, 78)
      ..quadraticBezierTo(px + 30, 82, px + 34, 70);
    canvas.drawPath(
        arm,
        Paint()
          ..color = AppColors.subtitleText
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round);

    // Phone
    final phone = RRect.fromRectAndRadius(
        Rect.fromLTWH(px + 29, 54, 13, 22), const Radius.circular(3));
    canvas.drawRRect(phone, Paint()..color = AppColors.background);
    canvas.drawRRect(
        phone,
        Paint()
          ..color = AppColors.orange
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
    canvas.drawRect(Rect.fromLTWH(px + 32, 58, 7, 12),
        Paint()..color = AppColors.cyan.withValues(alpha: 0.7));

    final Offset phoneTip = Offset(px + 46, 64);

    // Bluetooth waves while searching
    if (scanning) {
      const radii = [12.0, 21.0, 30.0];
      for (int k = 0; k < 3; k++) {
        double o = (t - k * 0.17) % 1.0;
        if (o < 0) o += 1.0;
        final double a = math.sin(math.pi * o);
        canvas.drawArc(
            Rect.fromCircle(center: Offset(px + 36, 65), radius: radii[k]),
            -0.65,
            1.3,
            false,
            Paint()
              ..color = (k == 2 ? AppColors.orange : AppColors.cyan)
                  .withValues(alpha: a)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..strokeCap = StrokeCap.round);
      }
    }

    if (n == 0) return;

    // Props on the right, each linked to the phone
    final double cx = w - 46;
    final double r = n <= 2 ? 19.0 : 14.0;
    for (int i = 0; i < n; i++) {
      final double cy = n == 1 ? 66 : 30 + i * (82 / (n - 1));
      final Color colour = i.isEven ? AppColors.cyan : AppColors.orange;

      // Dashed moving link
      final link = Path()
        ..moveTo(phoneTip.dx, phoneTip.dy)
        ..quadraticBezierTo((phoneTip.dx + cx) / 2,
            (phoneTip.dy + cy) / 2 - 22, cx - r - 6, cy);
      _drawDashed(
          canvas,
          link,
          Paint()
            ..color = colour
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
          t * 16);

      // The prop's icon on its own
      final double side = r * 2.3;
      paintPropGlyph(
          canvas,
          Rect.fromCenter(center: Offset(cx, cy), width: side, height: side),
          props[i].glyph,
          t);
    }
  }

  void _drawDashed(Canvas canvas, Path path, Paint paint, double phase) {
    const double dash = 4, gap = 4;
    for (final m in path.computeMetrics()) {
      // Start offset grows with time, so the dashes travel away from the phone.
      double d = (phase % (dash + gap)) - (dash + gap);
      while (d < m.length) {
        final double s = math.max(0.0, d);
        final double e = math.min(m.length, d + dash);
        if (e > s) canvas.drawPath(m.extractPath(s, e), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ScenePainter old) =>
      old.scanning != scanning || old.props.length != props.length;
}

// ---------------------------------------------------------------------------
// Prop icons, drawn by hand on a 48 x 48 grid, with twinkling LEDs
// ---------------------------------------------------------------------------

enum PropGlyph {
  hoop,
  poiStick,
  contact,
  grenade,
  handles,
  sword,
  dragon,
  fans,
  unknown
}

const Color _iconFill = Color(0xFF1C232D);
const Color _iconGrey = Color(0xFF8A96A8);
const Color _iconTrack = Color(0xFF3A4556);

/// An animated prop icon (the LEDs twinkle).
class PropIcon extends StatefulWidget {
  const PropIcon(this.glyph, {super.key, this.size = 30});
  final PropGlyph glyph;
  final double size;

  @override
  State<PropIcon> createState() => _PropIconState();
}

class _PropIconState extends State<PropIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: CustomPaint(painter: _PropIconPainter(_c, widget.glyph)),
    );
  }
}

class _PropIconPainter extends CustomPainter {
  _PropIconPainter(this.anim, this.glyph) : super(repaint: anim);
  final Animation<double> anim;
  final PropGlyph glyph;

  @override
  void paint(Canvas canvas, Size size) =>
      paintPropGlyph(canvas, Offset.zero & size, glyph, anim.value);

  @override
  bool shouldRepaint(covariant _PropIconPainter old) => old.glyph != glyph;
}

/// Draws [glyph] into [box]. [t] (0..1) drives the LED twinkle.
void paintPropGlyph(Canvas canvas, Rect box, PropGlyph glyph, double t) {
  canvas.save();
  canvas.translate(box.left, box.top);
  canvas.scale(box.width / 48, box.height / 48);

  Paint fill(Color c) => Paint()..color = c;
  Paint stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  void led(double x, double y, int i, double r) {
    final double b =
        0.3 + 0.7 * (0.5 + 0.5 * math.sin(2 * math.pi * (t - i * 0.1)));
    canvas.drawCircle(Offset(x, y), r,
        fill(ledRainbow[i % ledRainbow.length].withValues(alpha: b)));
  }

  void rrect(double x, double y, double w, double h, double r, Paint p) =>
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
          p);

  switch (glyph) {
    case PropGlyph.hoop:
      // Just a circle of flashing LEDs
      canvas.drawCircle(const Offset(24, 24), 17, stroke(_iconTrack, 3));
      for (int i = 0; i < 14; i++) {
        final double a = i / 14 * 2 * math.pi - math.pi / 2;
        led(24 + 17 * math.cos(a), 24 + 17 * math.sin(a), i, 2.5);
      }
      break;

    case PropGlyph.poiStick:
      // Leash loop, cord, then a long tube with LEDs inside
      canvas.drawCircle(const Offset(24, 4.5), 2.6, stroke(_iconGrey, 1.8));
      canvas.drawLine(
          const Offset(24, 7), const Offset(24, 11), stroke(_iconGrey, 1.8));
      rrect(20, 11, 8, 35, 4, fill(_iconFill));
      rrect(20, 11, 8, 35, 4, stroke(AppColors.orange, 1.8));
      for (int i = 0; i < 8; i++) {
        led(24, 13 + 31 * (i + 0.5) / 8, i, 1.7);
      }
      break;

    case PropGlyph.contact:
      // Ball with a band of LEDs round the middle
      canvas.drawCircle(const Offset(24, 24), 15, fill(_iconFill));
      canvas.drawCircle(const Offset(24, 24), 15, stroke(AppColors.orange, 2));
      canvas.drawOval(
          Rect.fromCenter(center: const Offset(24, 24), width: 30, height: 9),
          stroke(_iconTrack, 2));
      for (int i = 0; i < 7; i++) {
        final double a = math.pi * i / 6;
        led(24 - 15 * math.cos(a) * 0.93, 24 + 4.5 * math.sin(a), i, 1.9);
      }
      break;

    case PropGlyph.grenade:
      {
      rrect(21, 5, 6, 5, 1.5, fill(_iconGrey));
      canvas.drawCircle(const Offset(31, 8), 3.5, stroke(_iconGrey, 2));
      final egg =
          Rect.fromCenter(center: const Offset(24, 28), width: 24, height: 30);
      canvas.drawOval(egg, fill(_iconFill));
      canvas.drawOval(egg, stroke(AppColors.orange, 2));
      led(24, 20, 0, 2.2);
      led(18, 27, 2, 2.2);
      led(30, 27, 4, 2.2);
      led(24, 34, 5, 2.2);
      led(19, 36, 1, 1.8);
      led(29, 36, 3, 1.8);
      }
      break;
    case PropGlyph.handles:
      // Motorbike-style grip at an angle, LEDs flashing between the ribs
      canvas.save();
      canvas.translate(24, 24);
      canvas.rotate(-math.pi / 6);
      canvas.translate(-24, -24);
      rrect(6, 17, 36, 14, 7, fill(_iconFill));
      rrect(6, 17, 36, 14, 7, stroke(AppColors.orange, 2));
      for (int i = 0; i < 6; i++) {
        final double x = 12 + i * 4.8;
        canvas.drawLine(
            Offset(x, 18.5), Offset(x, 29.5), stroke(_iconTrack, 2));
      }
      for (int i = 0; i < 5; i++) {
        led(14.4 + i * 4.8, 24, i + 2, 1.9);
      }
      rrect(3, 15, 5, 18, 2.5, fill(_iconGrey));
      canvas.restore();
      break;

    case PropGlyph.sword:
      {
      final blade = Path()
        ..moveTo(24, 3)
        ..lineTo(29, 10)
        ..lineTo(29, 32)
        ..lineTo(19, 32)
        ..lineTo(19, 10)
        ..close();
      canvas.drawPath(blade, fill(_iconFill));
      canvas.drawPath(blade, stroke(AppColors.cyan, 2));
      for (int i = 0; i < 5; i++) {
        led(24, 9 + 22 * (i + 0.5) / 5, i, 1.9);
      }
      rrect(13, 32, 22, 4, 2, fill(AppColors.orange));
      rrect(21.5, 36, 5, 8, 2, fill(_iconGrey));
      canvas.drawCircle(const Offset(24, 45), 2, fill(AppColors.orange));
      }
      break;
    case PropGlyph.dragon:
      // Three lit spokes from an orange hub
      for (int k = 0; k < 3; k++) {
        final double a = -math.pi / 2 + k * 2 * math.pi / 3;
        final double ca = math.cos(a), sa = math.sin(a);
        canvas.drawLine(const Offset(24, 24), Offset(24 + 18 * ca, 24 + 18 * sa),
            stroke(_iconTrack, 5));
        for (int i = 0; i < 3; i++) {
          final double d = 5 + 13 * (i + 0.5) / 3;
          led(24 + d * ca, 24 + d * sa, k * 3 + i, 2);
        }
      }
      canvas.drawCircle(const Offset(24, 24), 5, fill(AppColors.orange));
      break;

    case PropGlyph.fans:
      rrect(21, 34, 6, 11, 2.5, fill(_iconGrey));
      for (int k = 0; k < 5; k++) {
        final double a = -math.pi * 0.85 + k * (math.pi * 0.7 / 4);
        final double ca = math.cos(a), sa = math.sin(a);
        canvas.drawLine(const Offset(24, 36), Offset(24 + 21 * ca, 36 + 21 * sa),
            stroke(_iconTrack, 3.5));
        led(24 + 21 * ca, 36 + 21 * sa, k, 2.3);
        led(24 + 13 * ca, 36 + 13 * sa, k + 2, 1.8);
      }
      canvas.drawCircle(const Offset(24, 36), 3.5, fill(AppColors.orange));
      break;

    case PropGlyph.unknown:
      {
      const pts = [
        Offset(24, 9),
        Offset(37, 17),
        Offset(37, 31),
        Offset(24, 39),
        Offset(11, 31),
        Offset(11, 17)
      ];
      for (int i = 0; i < pts.length; i++) {
        led(pts[i].dx, pts[i].dy, i, 3.2);
      }
      canvas.drawCircle(const Offset(24, 24), 4.5, fill(AppColors.cyan));
      }
      break;
  }
  canvas.restore();
}
