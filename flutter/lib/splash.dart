// Pixel Props title screen, shown for a moment after Android's own splash
// (same grey background, so the change is seamless), then fades into the app.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:PixelProps/app_theme.dart';

// Must match android/app/src/main/res/values/colors.xml (splash_background).
const Color splashGrey = Color(0xFF2B323C);

class PixelPropsSplash extends StatefulWidget {
  const PixelPropsSplash({super.key, required this.child});

  /// The real first screen of the app.
  final Widget child;

  @override
  State<PixelPropsSplash> createState() => _PixelPropsSplashState();
}

class _PixelPropsSplashState extends State<PixelPropsSplash>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100))
    ..forward();
  late final AnimationController _shine = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat();
  Timer? _timer;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _intro.dispose();
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      child: _done ? widget.child : _buildSplash(),
    );
  }

  Widget _buildSplash() {
    final fade = CurvedAnimation(parent: _intro, curve: Curves.easeOut);
    final scale = Tween<double>(begin: 0.85, end: 1.0)
        .animate(CurvedAnimation(parent: _intro, curve: Curves.easeOutBack));

    return Scaffold(
      key: const ValueKey('splash'),
      backgroundColor: splashGrey,
      body: Center(
        child: FadeTransition(
          opacity: fade,
          child: ScaleTransition(
            scale: scale,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.asset('assets/icon/icon.png',
                      width: 110, height: 110),
                ),
                const SizedBox(height: 28),
                AnimatedBuilder(
                  animation: _shine,
                  builder: (context, _) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _shinyWord('PIXEL', AppColors.cyan, _shine.value),
                      const SizedBox(width: 14),
                      _shinyWord(
                          'PROPS', AppColors.orange, (_shine.value + 0.35) % 1),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                AnimatedBuilder(
                  animation: _shine,
                  builder: (context, _) => _ledDots(_shine.value),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A word in the heading font, with a soft glow and a white shine sweeping
  /// across it.
  Widget _shinyWord(String word, Color colour, double t) {
    final pos = -0.3 + t * 1.6; // sweep from off the left to off the right
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => LinearGradient(
        colors: [colour, Colors.white, colour],
        stops: [
          (pos - 0.18).clamp(0.0, 1.0),
          pos.clamp(0.0, 1.0),
          (pos + 0.18).clamp(0.0, 1.0),
        ],
      ).createShader(bounds),
      child: Text(
        word,
        style: heading(size: 44, weight: FontWeight.w800).copyWith(
          letterSpacing: 4,
          shadows: [
            Shadow(color: colour.withValues(alpha: 0.8), blurRadius: 18),
            Shadow(color: colour.withValues(alpha: 0.5), blurRadius: 36),
          ],
        ),
      ),
    );
  }

  /// A row of "LEDs" chasing through the colours, like a prop running a
  /// rainbow pattern.
  Widget _ledDots(double t) {
    const count = 14;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(count, (i) {
        final hue = ((i / count) * 360 + t * 360) % 360;
        final colour = HSVColor.fromAHSV(1, hue, 0.85, 1).toColor();
        final pulse = 0.55 + 0.45 * math.sin((t * 2 * math.pi) - i * 0.6).abs();
        return Container(
          width: 10,
          height: 10,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colour.withValues(alpha: pulse),
            boxShadow: [
              BoxShadow(
                  color: colour.withValues(alpha: 0.6 * pulse), blurRadius: 8),
            ],
          ),
        );
      }),
    );
  }
}
