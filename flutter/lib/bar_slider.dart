// 2.7 Slider with lit 3D bars inside a sunken groove, like the level meter on a
// mixing desk. Used by Brightness and Pattern play speed on the Settings page.
// It is still a normal Flutter Slider, so the values it gives are the same.

import 'package:flutter/material.dart';
import 'package:PixelProps/app_theme.dart';

class BarSlider extends StatefulWidget {
  final double value, min, max;
  final int divisions;
  final int bars; // how many bars are drawn
  final int? redFrom; // this bar and the ones after it are red (1 = first bar)
  final bool numbers; // write 1, 2, 3... under the bars
  final String label;
  final ValueChanged<double>? onChangeEnd; // null: can't be moved
  final ValueChanged<double>? onDrag; // the value under the finger, while it moves

  const BarSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.bars,
    required this.label,
    required this.onChangeEnd,
    this.onDrag,
    this.redFrom,
    this.numbers = false,
  });

  @override
  State<BarSlider> createState() => _BarSliderState();
}

class _BarSliderState extends State<BarSlider> {
  double? _drag; // where the finger is; null when nobody is touching it

  @override
  Widget build(BuildContext context) {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 34,
        trackShape: _BarTrack(widget.bars, widget.redFrom, widget.numbers),
        thumbShape: const _FaderThumb(),
        tickMarkShape: SliderTickMarkShape.noTickMark,
        overlayShape: SliderComponentShape.noOverlay,
      ),
      child: SizedBox(
        height: widget.numbers ? 72 : 52,
        child: Slider(
          min: widget.min,
          max: widget.max,
          divisions: widget.divisions,
          label: widget.label,
          value: _drag ?? widget.value,
          onChanged: widget.onChangeEnd == null
              ? null
              : (v) {
                  setState(() => _drag = v);
                  widget.onDrag?.call(v);
                },
          onChangeEnd: (v) {
            setState(() => _drag = null);
            widget.onChangeEnd?.call(v);
          },
        ),
      ),
    );
  }
}

class _BarTrack extends SliderTrackShape {
  final int bars;
  final int? redFrom;
  final bool numbers;
  const _BarTrack(this.bars, this.redFrom, this.numbers);

  static const double _fill = 0.76; // bar width as a share of the bar spacing
  static const double _edge = 7; // groove past the outer bars

  // The knob travels from the middle of the first bar to the middle of the last.
  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final double h = sliderTheme.trackHeight!;
    final double w = parentBox.size.width - 2 * _edge;
    final double inset = _edge + w / (bars - 1 + _fill) * _fill / 2;
    final double top =
        offset.dy + (parentBox.size.height - h) / 2 - (numbers ? 9 : 0);
    return Rect.fromLTWH(
        offset.dx + inset, top, parentBox.size.width - 2 * inset, h);
  }

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isEnabled = false,
    bool isDiscrete = false,
    required TextDirection textDirection,
  }) {
    final Canvas canvas = context.canvas;
    final Rect r = getPreferredRect(
        parentBox: parentBox, offset: offset, sliderTheme: sliderTheme);
    final double step = r.width / (bars - 1);
    final double barW = step * _fill;

    // The groove: dark at the top and a light lower edge, so it looks sunken.
    final Rect g = Rect.fromLTRB(
        r.left - barW / 2 - _edge, r.top, r.right + barW / 2 + _edge, r.bottom);
    final RRect groove = RRect.fromRectAndRadius(g, const Radius.circular(9));
    canvas.drawRRect(
        groove.shift(const Offset(0, 1.5)), Paint()..color = const Color(0xFF3A4556));
    canvas.drawRRect(
        groove,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF020304), Color(0xFF11161D)],
          ).createShader(g));

    for (int i = 0; i < bars; i++) {
      final double x = r.left + i * step;
      final bool lit = x <= thumbCenter.dx + 0.5;
      final bool red = redFrom != null && i + 1 >= redFrom!;
      _bar(canvas, Rect.fromLTRB(x - barW / 2, g.top + 6, x + barW / 2, g.bottom - 6),
          lit, red);
      if (numbers) {
        final TextPainter t = TextPainter(
          text: TextSpan(
              text: '${i + 1}',
              style: TextStyle(
                  fontFamily: sliderTheme.valueIndicatorTextStyle?.fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: !lit
                      ? AppColors.mutedText
                      : red
                          ? const Color(0xFFFF6B5E)
                          : const Color(0xFF6BE58A))),
          textDirection: textDirection,
        )..layout();
        t.paint(canvas, Offset(x - t.width / 2, g.bottom + 7));
        t.dispose();
      }
    }
  }

  void _bar(Canvas canvas, Rect b, bool lit, bool red) {
    final RRect rr = RRect.fromRectAndRadius(b, const Radius.circular(3.5));
    if (lit) {
      canvas.drawRRect(
          rr,
          Paint()
            ..color = (red ? const Color(0xFFFF2D20) : const Color(0xFF1FD655))
                .withValues(alpha: 0.55)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    }
    final List<Color> c = lit
        ? (red
            ? const [Color(0xFFFF9A8C), Color(0xFFF2392B), Color(0xFF8E0F08)]
            : const [Color(0xFFA6FFB9), Color(0xFF25C452), Color(0xFF0A6B27)])
        : (red
            ? const [Color(0xFF4A2522), Color(0xFF341816), Color(0xFF200E0C)]
            : const [Color(0xFF234231), Color(0xFF172C21), Color(0xFF0D1B14)]);
    canvas.drawRRect(
        rr,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: c,
            stops: const [0, 0.45, 1],
          ).createShader(b));
    // Shine across the top half.
    final double in_ = b.width > 8 ? 2 : 1;
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTRB(b.left + in_, b.top + 1.5, b.right - in_,
                b.top + b.height * 0.42),
            const Radius.circular(2.5)),
        Paint()..color = Colors.white.withValues(alpha: lit ? 0.28 : 0.05));
  }
}

// A metal fader cap with a line down the middle.
class _FaderThumb extends SliderComponentShape {
  const _FaderThumb();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(18, 44);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final Canvas canvas = context.canvas;
    final Rect b = Rect.fromCenter(center: center, width: 18, height: 44);
    final RRect rr = RRect.fromRectAndRadius(b, const Radius.circular(5));
    canvas.drawRRect(
        rr.shift(const Offset(0, 3)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.65)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    canvas.drawRRect(
        rr,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFF7D8794), Color(0xFFF2F5F8), Color(0xFF8B95A2)],
          ).createShader(b));
    canvas.drawRRect(
        rr,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x66FFFFFF), Color(0x00FFFFFF), Color(0x73000000)],
          ).createShader(b));
    canvas.drawRRect(
        rr.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xFF20262E));
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: center, width: 3, height: 26),
            const Radius.circular(1.5)),
        Paint()..color = const Color(0xFF20262E));
  }
}

/// The i next to "Brightness" in Settings: what level 7 costs in battery.
class BrightnessInfoButton extends StatelessWidget {
  const BrightnessInfoButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        icon: const Icon(Icons.info_outline_rounded, size: 20),
        color: AppColors.cyan,
        tooltip: 'About full brightness',
        visualDensity: VisualDensity.compact,
        onPressed: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Full brightness'),
            content: const Text(
                'Your prop will happily run at full brightness (7), so feel free to use it. '
                "It doesn't look much brighter than 6, but it uses about twice the battery power."),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('OK')),
            ],
          ),
        ),
      );
}
