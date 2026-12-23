// 2.7 Live Motion (Custom tab): the dragon staff drawn in 3D.
//
// On a connected dragon with firmware 2.7.056+ the page shows the real staff.
// Otherwise it shows a demo movement.
//   app to prop: "*live=1" starts the angles, "*live=0" stops them
//   prop to app: "live on y" (the staff's own axis: x, y or z), "live off", or
//     "live no sensor" / "live dragon only" / "live no memory", then about 25 times a second
//     "Q" + w x y z (4 hex digits each, value x 32767) + deg/s (3 hex digits)
// The angle turns the sensor's directions into the room's, z up.
//
// Directions: x to the right, y away from you, z up. The staff lies along its
// own x axis, so with no turn at all it is level, left to right.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/constants.dart' as Constants;
import 'package:PixelProps/ui_kit.dart';

/// A point or direction.
class V3 {
  const V3(this.x, this.y, this.z);
  final double x, y, z;
  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator *(double k) => V3(x * k, y * k, z * k);
}

/// A turn in 3D (a unit quaternion).
class Turn3 {
  const Turn3(this.w, this.x, this.y, this.z);
  static const none = Turn3(1, 0, 0, 0);
  final double w, x, y, z;

  /// [angle] in radians about the x, y or z axis (the one that is 1).
  factory Turn3.about(V3 axis, double angle) {
    final double s = math.sin(angle / 2);
    return Turn3(math.cos(angle / 2), axis.x * s, axis.y * s, axis.z * s);
  }

  /// This turn applied after [o].
  Turn3 operator *(Turn3 o) => Turn3(
        w * o.w - x * o.x - y * o.y - z * o.z,
        w * o.x + x * o.w + y * o.z - z * o.y,
        w * o.y - x * o.z + y * o.w + z * o.x,
        w * o.z + x * o.y - y * o.x + z * o.w,
      );

  Turn3 get back => Turn3(w, -x, -y, -z);

  /// Part of the way to [o] ([k] from 0 to 1), by the shortest way.
  Turn3 towards(Turn3 o, double k) {
    double dot = w * o.w + x * o.x + y * o.y + z * o.z;
    final double sign = dot < 0 ? -1 : 1;
    dot = math.min(1, dot.abs());
    final double angle = math.acos(dot), s = math.sin(angle);
    final double a = s < 1e-4 ? 1 - k : math.sin((1 - k) * angle) / s;
    final double b = sign * (s < 1e-4 ? k : math.sin(k * angle) / s);
    return Turn3(
        a * w + b * o.w, a * x + b * o.x, a * y + b * o.y, a * z + b * o.z);
  }

  V3 turn(V3 v) {
    final double tx = 2 * (y * v.z - z * v.y),
        ty = 2 * (z * v.x - x * v.z),
        tz = 2 * (x * v.y - y * v.x);
    return V3(v.x + w * tx + y * tz - z * ty, v.y + w * ty + z * tx - x * tz,
        v.z + w * tz + x * ty - y * tx);
  }

  /// How far it is from [o], in radians, by the shortest way.
  double angleTo(Turn3 o) {
    final d = o * back;
    return 2 * math.atan2(math.sqrt(d.x * d.x + d.y * d.y + d.z * d.z), d.w.abs());
  }
}

const _xAxis = V3(1, 0, 0), _yAxis = V3(0, 1, 0), _zAxis = V3(0, 0, 1);

/// How far the staff points up (+) or down (-) from level, in degrees: the
/// orange end's height.
double staffTilt(Turn3 pose) =>
    math.asin(pose.turn(_xAxis).z.clamp(-1.0, 1.0)) * 180 / math.pi;

/// Turns the staff to lie along the sensor's x, y or z axis.
Turn3 staffOnAxis(String axis) => switch (axis) {
      'y' => Turn3.about(_zAxis, math.pi / 2),
      'z' => Turn3.about(_yAxis, -math.pi / 2),
      _ => Turn3.none,
    };

final RegExp _angleLine = RegExp(r'^Q[0-9A-Fa-f]{19}$');

String _clean(String raw) => raw.replaceAll('\u0000', '').trim();

/// The 25-a-second angle lines. The main listener keeps them out of the log.
bool isLiveAngleLine(String raw) =>
    raw.startsWith('Q') && _angleLine.hasMatch(_clean(raw));

/// The angle and the turning speed (deg/s) from an angle line, or null.
(Turn3, double)? parseLiveAngle(String raw) {
  if (!isLiveAngleLine(raw)) return null;
  final s = _clean(raw);
  double part(int i) {
    final int v = int.parse(s.substring(1 + i * 4, 5 + i * 4), radix: 16);
    return (v > 32767 ? v - 65536 : v) / 32767;
  }

  final double w = part(0), x = part(1), y = part(2), z = part(3);
  final double len = math.sqrt(w * w + x * x + y * y + z * z);
  if (len < 0.5) return null; // not an angle
  return (
    Turn3(w / len, x / len, y / len, z / len),
    int.parse(s.substring(17), radix: 16).toDouble()
  );
}

enum DemoMove {
  mix('Mix'),
  roll('Roll'),
  tilt('Tilt'),
  windmill('Windmill');

  const DemoMove(this.label);
  final String label;
}

/// The made-up movement, [t] seconds in.
Turn3 demoPose(DemoMove move, double t) {
  const double turn = 2 * math.pi;
  Turn3 roll(double perSec) => Turn3.about(_xAxis, turn * perSec * t);
  return switch (move) {
    DemoMove.roll => roll(0.4),
    DemoMove.tilt =>
      Turn3.about(_yAxis, -0.75 * math.sin(turn * 0.25 * t)) * roll(0.15),
    DemoMove.windmill => Turn3.about(_yAxis, -turn * 0.5 * t) * roll(0.1),
    DemoMove.mix => Turn3.about(_zAxis, 0.9 * math.sin(turn * 0.09 * t)) *
        Turn3.about(_yAxis, -turn * 0.3 * t - 0.8 * math.sin(turn * 0.15 * t)) *
        roll(0.25),
  };
}

/// The card on the Custom tab.
class LiveMotionCard extends StatelessWidget {
  const LiveMotionCard(
      {super.key, required this.bleCharacteristic, required this.isConnected});

  /// Asked for each time, as reconnecting gives a new one.
  final BluetoothCharacteristic? Function() bleCharacteristic;
  final bool Function() isConnected;

  @override
  Widget build(BuildContext context) => Card(
          child: ListTile(
        leading: const Icon(Icons.threed_rotation_rounded, color: AppColors.orange),
        title: const Text('Live Motion'),
        subtitle: const Text('See the dragon staff move in 3D.'),
        trailing: const Icon(Icons.arrow_forward_ios),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => LiveMotionPage(
                bleCharacteristic: bleCharacteristic, isConnected: isConnected))),
      ));
}

class LiveMotionPage extends StatefulWidget {
  const LiveMotionPage(
      {super.key, required this.bleCharacteristic, required this.isConnected});

  final BluetoothCharacteristic? Function() bleCharacteristic;
  final bool Function() isConnected;

  @override
  State<LiveMotionPage> createState() => _LiveMotionPageState();
}

class _LiveMotionPageState extends State<LiveMotionPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const double _startAcross = 0.45, _startUp = 0.3;

  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _t = 0; // seconds into the demo movement
  DemoMove? _move = DemoMove.mix; // null: the real staff
  bool _paused = false;

  // Where you look from: around the staff and up, in radians
  double _across = _startAcross, _up = _startUp;

  Turn3 _pose = demoPose(DemoMove.mix, 0);
  double _turnsPerSec = 0;
  // The figures change a few times a second, or they can't be read
  double _shownTilt = 0, _shownTurns = 0, _sinceShown = 1;

  // The real staff
  static const double _step = 0.045; // seconds to move to each new angle
  StreamSubscription<String>? _sub;
  Timer? _ask;
  DateTime? _lastAngle; // when the last one arrived
  String _refused = ''; // the prop's reason for not sending angles
  Turn3 _onAxis = staffOnAxis('y');
  Turn3 _heading = Turn3.none; // set by Centre
  Turn3? _from, _to; // moving between these
  double _moved = 0; // seconds since _to arrived
  double _degPerSec = 0;

  bool get _canBeLive =>
      widget.isConnected() &&
      Constants.prop_type.replaceAll('\u0000', '').trim() == 'd' &&
      Constants.propFirmwareAtLeast(2, 7, 56);

  bool get _arriving =>
      _lastAngle != null &&
      DateTime.now().difference(_lastAngle!).inMilliseconds < 1500;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    WidgetsBinding.instance.addObserver(this);
    _sub = Constants.propMessages.stream.listen(_onMessage);
    if (_canBeLive) {
      _move = null;
      _pose = Turn3.none;
      _send('*live=1');
    }
    // Ask again if the angles stop, such as after reconnecting
    _ask = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_move == null && _canBeLive && !_arriving) _send('*live=1');
    });
  }

  @override
  void dispose() {
    if (_move == null) _send('*live=0');
    _ask?.cancel();
    _sub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    super.dispose();
  }

  /// No angles while the app isn't on the screen.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_move != null) return;
    if (state == AppLifecycleState.paused) _send('*live=0');
    if (state == AppLifecycleState.resumed) _send('*live=1');
  }

  Future<void> _send(String text) async {
    if (!_canBeLive || Constants.patternUploads > 0) return;
    try {
      await widget.bleCharacteristic()?.write(text.codeUnits);
    } catch (e) {
      print('Live Motion: could not send "$text": $e');
    }
  }

  void _onMessage(String raw) {
    if (!mounted || _move != null) return;
    final angle = parseLiveAngle(raw);
    if (angle != null) {
      final bool first = _to == null;
      _lastAngle = DateTime.now();
      _refused = '';
      _degPerSec = angle.$2;
      _to = angle.$1 * _onAxis;
      if (first) _faceAcross();
      _from = first ? _to : _heading.back * _pose;
      _moved = 0;
      return;
    }
    final s = _clean(raw);
    final on = RegExp(r'^live on ([xyz])$').firstMatch(s);
    if (on != null) {
      _onAxis = staffOnAxis(on.group(1)!);
    } else if (s == 'live no sensor') {
      setState(() => _refused = 'The motion sensor in your staff isn\'t answering.');
    } else if (s == 'live dragon only') {
      setState(() => _refused = 'This prop isn\'t set up as a dragon staff.');
    } else if (s == 'live no memory') {
      setState(() => _refused = 'Your staff is short of memory. Switch it off and on, then try again.');
    }
  }

  /// Turns the view of the real staff so it lies left to right.
  void _faceAcross() {
    final to = _to;
    if (to == null) return;
    final v = to.turn(_xAxis);
    if (v.z.abs() > 0.95) return; // upright: it has no left or right
    _heading = Turn3.about(_zAxis, -math.atan2(v.y, v.x));
  }

  void _show(double step) {
    _sinceShown += step;
    if (_sinceShown <= 0.2) return;
    _sinceShown = 0;
    _shownTilt = staffTilt(_pose);
    _shownTurns = _turnsPerSec;
  }

  void _tick(Duration now) {
    final double dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (dt <= 0 || _paused) return;
    // After a long gap (the app was in the background) carry on, don't jump
    final double step = math.min(dt, 0.1);
    final demo = _move;
    if (demo == null) {
      setState(() {
        final from = _from, to = _to;
        if (from == null || to == null) return;
        _moved += step;
        _pose = _heading * from.towards(to, math.min(1, _moved / _step));
        _turnsPerSec = _arriving ? _degPerSec / 360 : 0;
        _show(step);
      });
      return;
    }
    setState(() {
      _t += step;
      final next = demoPose(demo, _t);
      final double speed = _pose.angleTo(next) / (2 * math.pi) / step;
      _turnsPerSec += (speed - _turnsPerSec) * math.min(1, step * 6);
      _pose = next;
      _show(step);
    });
  }

  /// A demo movement, or null for the real staff.
  void _pick(DemoMove? m) {
    if ((m == null) != (_move == null)) _send(m == null ? '*live=1' : '*live=0');
    setState(() {
      _move = m;
      _t = 0;
      _pose = m == null ? Turn3.none : demoPose(m, 0);
      _from = _to = _lastAngle = null;
      _refused = '';
      _shownTilt = _shownTurns = _turnsPerSec = 0;
      _sinceShown = 1;
      _paused = false;
    });
  }

  String get _note {
    if (_move != null) {
      if (_canBeLive) return 'Demo movement. Pick My staff to see yours.';
      if (!widget.isConnected()) {
        return 'Demo movement. Connect your dragon staff to see it move here.';
      }
      if (Constants.prop_type.replaceAll('\u0000', '').trim() != 'd') {
        return 'Demo movement. The real one works with a dragon staff.';
      }
      return 'Demo movement. Your staff needs firmware 2.7.056 or newer to show the real one.';
    }
    if (!widget.isConnected()) return 'Your staff has disconnected.';
    if (_refused.isNotEmpty) return _refused;
    if (Constants.patternUploads > 0) return 'Waiting for the pattern to finish uploading...';
    if (!_arriving) return 'Waiting for your staff...';
    return 'This is your staff. Hold it level and tap Centre to line it up.';
  }

  Widget _figure(String label, String value) => Expanded(
        child: Column(children: [
          Text(value, style: heading(size: 22, colour: AppColors.text)),
          Text(label,
              style: const TextStyle(color: AppColors.mutedText, fontSize: 12)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final int tilt = _shownTilt.round();
    return Scaffold(
      appBar: PagesAppBar(doleading: true, ptitle: 'Live Motion'),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Text('$_note\nDrag to look from another side.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: AppColors.subtitleText, fontSize: 13)),
            ),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (d) => setState(() {
                  _across -= d.delta.dx * 0.01;
                  _up = (_up + d.delta.dy * 0.01).clamp(-0.1, 1.5);
                }),
                child: ClipRect(
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: StaffPainter(pose: _pose, across: _across, up: _up),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(children: [
                _figure('Tilt', '${tilt > 0 ? '+' : ''}$tilt°'),
                _figure('Turns a second', _shownTurns.toStringAsFixed(1)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  if (_canBeLive || _move == null)
                    choiceChip(
                        label: 'My staff',
                        selected: _move == null,
                        onTap: () => _pick(null)),
                  for (final m in DemoMove.values)
                    choiceChip(
                        label: m.label, selected: _move == m, onTap: () => _pick(m)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(children: [
                Expanded(
                  child: SecondaryButton(
                    icon: _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                    label: _paused ? 'Play' : 'Pause',
                    onPressed: () => setState(() => _paused = !_paused),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SecondaryButton(
                    icon: Icons.center_focus_strong_rounded,
                    label: 'Centre',
                    onPressed: () => setState(() {
                      _across = _startAcross;
                      _up = _startUp;
                      _faceAcross();
                    }),
                  ),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

/// The staff: a line with a circle on each end, a floor grid and a shadow.
/// The four green spokes on each circle show the staff's roll.
class StaffPainter extends CustomPainter {
  const StaffPainter({required this.pose, required this.across, required this.up});

  final Turn3 pose;
  final double across, up; // where you look from, in radians

  static const double _half = 1.0; // staff centre to a circle
  static const double _ring = 0.36; // circle radius
  static const double _floor = -1.25;
  static const double _eye = 5.2; // how far away you are

  @override
  void paint(Canvas canvas, Size size) {
    final view = Turn3.about(_xAxis, up) * Turn3.about(_zAxis, across);
    // Sized so the staff fits whichever way it points
    final double scale = math.min(size.width, size.height) * 0.5 * _eye / 1.75;
    final Offset mid = Offset(size.width / 2, size.height * 0.47);

    // A point in the room to the screen; near = 1 at the staff's centre, more when closer
    (Offset, double) see(V3 p) {
      final v = view.turn(p);
      final double near = _eye / math.max(0.5, _eye + v.y);
      return (mid + Offset(v.x, -v.z) * (scale / _eye * near), near);
    }

    final double unit = scale / _eye;

    // Floor
    final grid = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (int i = -4; i <= 4; i++) {
      final double a = i * 0.5;
      canvas.drawLine(see(V3(a, -2, _floor)).$1, see(V3(a, 2, _floor)).$1, grid);
      canvas.drawLine(see(V3(-2, a, _floor)).$1, see(V3(2, a, _floor)).$1, grid);
    }

    List<V3> ring(double end) => [
          for (int i = 0; i <= 48; i++)
            pose.turn(V3(end, _ring * math.sin(i * math.pi / 24),
                _ring * math.cos(i * math.pi / 24)))
        ];
    Path path(Iterable<V3> points) =>
        Path()..addPolygon([for (final p in points) see(p).$1], false);

    final V3 a = pose.turn(const V3(-_half, 0, 0)), b = pose.turn(const V3(_half, 0, 0));
    final ringA = ring(-_half), ringB = ring(_half);

    // Shadow, straight down
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = unit * 0.05;
    V3 down(V3 p) => V3(p.x, p.y, _floor);
    canvas.drawPath(path([a, b].map(down)), shadow);
    canvas.drawPath(path(ringA.map(down)), shadow);
    canvas.drawPath(path(ringB.map(down)), shadow);

    void end(double at, List<V3> points, Color colour) {
      final V3 centre = pose.turn(V3(at, 0, 0));
      final double near = see(centre).$2;
      final p = path(points);
      canvas.drawPath(p, Paint()..color = colour.withValues(alpha: 0.13));
      canvas.drawPath(
          p,
          Paint()
            ..color = colour.withValues(alpha: 0.25)
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = unit * 0.11 * near);
      canvas.drawPath(
          p,
          Paint()
            ..color = colour
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = unit * 0.045 * near);
      final spoke = Paint()
        ..color = const Color(0xFF4ADE80)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = unit * 0.05 * near;
      for (int i = 0; i < 48; i += 12) {
        canvas.drawLine(see(centre).$1, see(points[i]).$1, spoke);
      }
    }

    void staff() {
      // In short pieces, so it gets thinner as it goes away from you
      const int n = 24;
      V3 at(int i) => a * (1 - i / n) + b * (i / n);
      for (int i = 0; i < n; i++) {
        final p = see(at(i)), q = see(at(i + 1));
        canvas.drawLine(
            p.$1,
            q.$1,
            Paint()
              ..color = const Color(0xFFC9D3E0)
              ..strokeCap = StrokeCap.round
              ..strokeWidth = unit * 0.06 * p.$2);
      }
    }

    // Furthest first
    final bool aFurther = view.turn(a).y > view.turn(b).y;
    void endA() => end(-_half, ringA, AppColors.cyan);
    void endB() => end(_half, ringB, AppColors.orange);
    aFurther ? endA() : endB();
    staff();
    aFurther ? endB() : endA();
  }

  @override
  bool shouldRepaint(StaffPainter old) =>
      old.pose != pose || old.across != across || old.up != up;
}
