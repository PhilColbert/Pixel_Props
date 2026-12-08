import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/constants.dart' as Constants;
import 'package:flutter/services.dart';
import 'dart:io';
import 'dart:math' as math;

/// Pixel Props logo shown at the top left of every screen: "PP" inside a
/// ring of flashing LEDs.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 30});
  final double size;

  @override
  Widget build(BuildContext context) => PPLogo(size: size);
}

/// "PP" (cyan and orange) inside a circle of twinkling rainbow LEDs.
/// Used for the top-bar logo and the splash screen.
class PPLogo extends StatefulWidget {
  const PPLogo({super.key, this.size = 30});
  final double size;

  @override
  State<PPLogo> createState() => _PPLogoState();
}

class _PPLogoState extends State<PPLogo> with SingleTickerProviderStateMixin {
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
    final double s = widget.size;
    final TextStyle letter = heading(size: s * 0.34, weight: FontWeight.w800)
        .copyWith(height: 1.0, letterSpacing: -0.3 * s / 30);
    return SizedBox(
      width: s,
      height: s,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _LedRingPainter(_c)),
          ),
          MediaQuery.withNoTextScaling(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: 'P', style: letter.copyWith(color: AppColors.cyan)),
                TextSpan(
                    text: 'P', style: letter.copyWith(color: AppColors.orange)),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _LedRingPainter extends CustomPainter {
  _LedRingPainter(this.anim) : super(repaint: anim);
  final Animation<double> anim;

  static const List<Color> _rainbow = [
    Color(0xFFFF3D3D),
    Color(0xFFFF8A3D),
    Color(0xFFFFD23D),
    Color(0xFF3DFF8A),
    Color(0xFF40E0FF),
    Color(0xFF7A5CFF),
    Color(0xFFFF3DC8),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;
    final Offset c = size.center(Offset.zero);
    final double ringR = s * 0.40;
    // Dark disc behind, so the logo reads on any background
    canvas.drawCircle(c, s * 0.5, Paint()..color = AppColors.background);
    canvas.drawCircle(
        c,
        ringR,
        Paint()
          ..color = AppColors.track
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.06);
    const int n = 14;
    final double t = anim.value;
    for (int i = 0; i < n; i++) {
      final double a = i / n * 2 * math.pi - math.pi / 2;
      final double b =
          0.3 + 0.7 * (0.5 + 0.5 * math.sin(2 * math.pi * (t - i * 0.07)));
      canvas.drawCircle(
          Offset(c.dx + ringR * math.cos(a), c.dy + ringR * math.sin(a)),
          s * 0.052,
          Paint()..color = _rainbow[i % _rainbow.length].withValues(alpha: b));
    }
  }

  @override
  bool shouldRepaint(covariant _LedRingPainter old) => false;
}

/// A top-bar title with the app icon in front of it.
class LogoTitle extends StatelessWidget {
  const LogoTitle(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppLogo(),
        const SizedBox(width: 10),
        Flexible(
          child: Text(text, overflow: TextOverflow.ellipsis, style: style),
        ),
      ],
    );
  }
}

/// Battery badge: an icon that fills with the charge, the percentage, and
/// the voltage. Cyan when healthy, orange when getting low, red when nearly
/// flat, grey dashes when no reading has arrived yet.
class BatteryBadge extends StatelessWidget {
  const BatteryBadge({super.key, required this.volts, this.compact = false});
  final double? volts;

  /// Compact: no pill outline, smaller text; used on the status line under
  /// the prop name.
  final bool compact;

  static int? percent(double? v) {
    if (v == null) return null;
    final p = ((v - Constants.lowpower) /
            (Constants.fullpower - Constants.lowpower) *
            100)
        .round();
    return p.clamp(0, 100);
  }

  @override
  Widget build(BuildContext context) {
    final int? p = percent(volts);
    IconData icon;
    Color colour;
    if (p == null) {
      icon = Icons.battery_unknown_rounded;
      colour = AppColors.mutedText;
    } else {
      if (p >= 90) {
        icon = Icons.battery_full_rounded;
      } else if (p >= 70) {
        icon = Icons.battery_6_bar_rounded;
      } else if (p >= 50) {
        icon = Icons.battery_5_bar_rounded;
      } else if (p >= 35) {
        icon = Icons.battery_4_bar_rounded;
      } else if (p >= 20) {
        icon = Icons.battery_3_bar_rounded;
      } else if (p >= 10) {
        icon = Icons.battery_2_bar_rounded;
      } else {
        icon = Icons.battery_alert_rounded;
      }
      colour = p >= 50
          ? AppColors.cyan
          : (p >= 20 ? AppColors.orange : const Color(0xFFFF6B6B));
    }

    if (compact) {
      return Tooltip(
        message: p == null ? 'No battery reading yet' : 'Prop battery',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.rotate(
              angle: 1.5708,
              child: Icon(icon, color: colour, size: 18),
            ),
            const SizedBox(width: 2),
            // Percentage with the voltage tucked underneath, to save width.
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p == null ? '--' : '$p%',
                    style: heading(size: 13, colour: colour)
                        .copyWith(height: 1.0)),
                if (volts != null)
                  Text('${volts!.toStringAsFixed(1)}V',
                      style: const TextStyle(
                          color: AppColors.mutedText,
                          fontSize: 9.5,
                          height: 1.1)),
              ],
            ),
          ],
        ),
      );
    }

    return Tooltip(
      message: p == null ? 'No battery reading yet' : 'Prop battery',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colour.withValues(alpha: 0.6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.rotate(
              angle: 1.5708, // lay the battery on its side
              child: Icon(icon, color: colour, size: 18),
            ),
            const SizedBox(width: 4),
            Text(p == null ? '--' : '$p%',
                style: heading(size: 14, colour: AppColors.text)),
            if (volts != null) ...[
              const SizedBox(width: 6),
              Text('${volts!.toStringAsFixed(1)}V',
                  style: const TextStyle(
                      color: AppColors.mutedText, fontSize: 11.5)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Main-screen title: prop name on top, and a status line underneath with a
/// connected dot and that prop's battery.
enum PropLink { none, connected, lost }

/// Bluetooth signal bars from an RSSI reading (dBm).
class SignalBars extends StatelessWidget {
  const SignalBars(
      {super.key, required this.rssi, required this.connected, this.size = 15});
  final int? rssi;
  final bool connected;
  final double size;

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color colour;
    String tip;
    if (!connected) {
      icon = Icons.signal_cellular_off_rounded;
      colour = const Color(0xFFFF6B6B);
      tip = 'No signal';
    } else if (rssi == null) {
      icon = Icons.signal_cellular_alt_rounded;
      colour = AppColors.mutedText;
      tip = 'Measuring signal…';
    } else {
      final v = rssi!;
      if (v >= -60) {
        icon = Icons.signal_cellular_alt_rounded;
        colour = AppColors.cyan;
      } else if (v >= -75) {
        icon = Icons.signal_cellular_alt_2_bar_rounded;
        colour = AppColors.cyan;
      } else if (v >= -88) {
        icon = Icons.signal_cellular_alt_1_bar_rounded;
        colour = AppColors.orange;
      } else {
        icon = Icons.signal_cellular_0_bar_rounded;
        colour = const Color(0xFFFF6B6B);
      }
      tip = 'Signal $v dBm';
    }
    return Tooltip(
      message: tip,
      child: Icon(icon, color: colour, size: size),
    );
  }
}

class PropHeader extends StatelessWidget {
  const PropHeader(
      {super.key,
      required this.name,
      required this.link,
      required this.volts,
      this.rssi});
  final String name;
  final PropLink link;
  final double? volts;
  final int? rssi;

  @override
  Widget build(BuildContext context) {
    final bool connected = link == PropLink.connected;
    final Color statusColour = connected
        ? AppColors.cyan
        : (link == PropLink.lost
            ? const Color(0xFFFF6B6B)
            : AppColors.mutedText);
    final String statusText = connected
        ? 'Connected'
        : (link == PropLink.lost ? 'Disconnected' : 'Not connected');

    return MediaQuery.withClampedTextScaling(
     maxScaleFactor: 1.15,
     child: Row(
      children: [
        const AppLogo(size: 30),
        const SizedBox(width: 8),
        // Left column: prop name over its connection status. Text size is
        // capped so a large phone font setting can't overflow the bar.
        Expanded(
          child: MediaQuery.withClampedTextScaling(
           maxScaleFactor: 1.15,
           child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: heading(size: 17, colour: AppColors.text)
                      .copyWith(height: 1.1)),
              const SizedBox(height: 2),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: statusColour,
                      boxShadow: link != PropLink.none
                          ? [
                              BoxShadow(
                                  color: statusColour.withValues(alpha: 0.6),
                                  blurRadius: 6)
                            ]
                          : null,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(statusText,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: TextStyle(
                            color: statusColour,
                            fontSize: 12,
                            height: 1.1,
                            fontWeight: FontWeight.w500)),
                  ),
                ],
              ),
            ],
           ),
          ),
        ),
        // Right: signal and battery side by side, same height, in one pill.
        if (link != PropLink.none)
          Container(
            height: 34,
            margin: const EdgeInsets.only(left: 6),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SignalBars(rssi: rssi, connected: connected, size: 17),
                if (connected) ...[
                  Container(
                    width: 1,
                    height: 16,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    color: AppColors.border,
                  ),
                  BatteryBadge(volts: volts, compact: true),
                ],
              ],
            ),
          ),
      ],
     ),
    );
  }
}

class PagesAppBar extends StatefulWidget implements PreferredSizeWidget {
  PagesAppBar(
      {super.key,
      this.doleading = false,
      this.ptitle = "",
      this.powerV,
      this.powerP,
      this.device,
      this.beforeLeave})
      : preferredSize = Size.fromHeight(doleading ? kToolbarHeight : 66);

  final String ptitle;
  final String? powerV; // e.g. "3.9v" or "n/a"
  final String? powerP; // no longer used; worked out from powerV
  final BluetoothDevice? device; // connected prop, for signal strength
  final bool doleading;
  /// Main page only: asked before "Back to prop list" and "Exit app";
  /// false stops the leaving (e.g. unsaved sequence, user pressed Cancel).
  final Future<bool> Function()? beforeLeave;

  @override
  final Size preferredSize; // default is 56.0

  @override
  _PagesAppBar createState() => _PagesAppBar();
}

class _PagesAppBar extends State<PagesAppBar> {
  double? volts;
  int? rssi;
  bool runloop = true;

  @override
  void initState() {
    super.initState();
    volts = double.tryParse(
        (widget.powerV ?? "").toLowerCase().replaceAll("v", "").trim());
    runPower();
    runRssi();
  }

  /// Reads the Bluetooth signal strength of the connected prop every few
  /// seconds.
  Future<void> runRssi() async {
    while (runloop) {
      final dev = widget.device;
      if (dev != null && dev.isConnected) {
        try {
          final v = await dev.readRssi();
          if (runloop && mounted) setState(() => rssi = v);
        } catch (_) {
          // Ignore: link may be busy or just dropped.
        }
      }
      await Future.delayed(const Duration(seconds: 3));
    }
  }

  @override
  void dispose() {
    runloop = false;
    super.dispose();
  }

  /// Picks up the latest battery reading the prop has sent (saved by the
  /// Bluetooth listener) every few seconds.
  Future<void> runPower() async {
    do {
      final String? propPower = await Constants.loadDataString("prop_power");
      final double? v = propPower == null ? null : double.tryParse(propPower);
      if (runloop && mounted) {
        setState(() => volts = v ?? volts);
      }
      await Future.delayed(Duration(seconds: Constants.powerupdate));
    } while (runloop);
  }

  @override
  Widget build(BuildContext context) {
    final battery = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Center(child: BatteryBadge(volts: volts)),
    );

    if (widget.doleading) {
      return AppBar(
        title: LogoTitle(widget.ptitle),
        actions: <Widget>[battery, const SizedBox(width: 6)],
      );
    }

    // ptitle arrives as "<name> connected", "<name> disconnected" or
    // "No prop connected".
    String name = "No prop";
    PropLink link = PropLink.none;
    if (widget.ptitle != "No prop connected") {
      if (widget.ptitle.endsWith(" disconnected")) {
        name = widget.ptitle
            .substring(0, widget.ptitle.length - " disconnected".length);
        link = PropLink.lost;
      } else if (widget.ptitle.endsWith(" connected")) {
        name = widget.ptitle
            .substring(0, widget.ptitle.length - " connected".length);
        link = PropLink.connected;
      }
    }

    return AppBar(
      automaticallyImplyLeading: false,
      titleSpacing: 10,
      toolbarHeight: 66,
      title: PropHeader(name: name, link: link, volts: volts, rssi: rssi),
      actions: <Widget>[
        IconButton(
          icon: const Icon(Icons.keyboard_return_rounded),
          tooltip: 'Back to prop list',
          visualDensity: VisualDensity.compact,
          onPressed: () async { // was: () => Navigator.of(context).pop()
            if (widget.beforeLeave != null && !await widget.beforeLeave!()) return;
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
        IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Exit app',
          visualDensity: VisualDensity.compact,
          onPressed: () async {
            if (widget.beforeLeave != null && !await widget.beforeLeave!()) return;
            SystemChannels.platform.invokeMethod('SystemNavigator.pop');
            exit(0);
          },
        ),
      ],
    );
  }
}
