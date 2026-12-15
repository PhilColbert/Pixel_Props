// 2.7 new file: Diagnostics page.
//
// Shows the prop's motion-sensor readings sent over Bluetooth while it spins
// (no USB lead needed), plus a terminal of everything the prop sends and a
// box to send any command.
//
// The prop sends, twice a second while j1 is on (each line 20 characters or less):
//   G    x    y     z   gyro now, deg/s (start-up zero taken off)
//   P    x    y     z   biggest signed reading per axis since start-up or jr
//   T 2.99 t/s z        turns a second on the busiest axis, and which axis
//   A x.x y.y z.z       accelerometer, g
// and replies: "peaks reset", "zeroed", "zero failed".
// Commands: j1 start, j0 stop, jr reset peaks, jz re-zero (hold still).
// Dragon spin source: jg gyro, js slider, j? ask. Replies "using gyro",  // 2.7
// "using slider", or "gyro on, no reply" (gyro chosen but not answering).  // 2.7

import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:share_plus/share_plus.dart';

import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/constants.dart' as Constants;

/// True for the diagnostics lines and replies, which only this page uses.
/// The main message listener ignores these, so they can't set anything off.
bool isDiagnosticsLine(String raw) {
  final s = raw.replaceAll('\u0000', '').trim();
  if (s == 'peaks reset' || s == 'zeroed' || s == 'zero failed') return true;
  if (s == 'using gyro' || s == 'using slider' || s == 'gyro on, no reply') return true;  // 2.7
  if (raw.length < 2) return false;
  final c0 = raw[0], c1 = raw[1];
  if (!'GPTA'.contains(c0)) return false;
  // The letter is followed by a space, a minus sign or a digit
  return c1 == ' ' || c1 == '-' || (c1.codeUnitAt(0) >= 48 && c1.codeUnitAt(0) <= 57);
}

/// Numbers in a diagnostics line. Found one by one, as wide values can run
/// into each other ("-1078-1124").
List<double> _numbers(String s) => RegExp(r'-?\d+(?:\.\d+)?')
    .allMatches(s)
    .map((m) => double.parse(m.group(0)!))
    .toList();

class DiagnosticsPage extends StatefulWidget {
  const DiagnosticsPage(this.bleCharacteristic, {super.key});

  /// The prop's normal command characteristic (the one other pages write to).
  final BluetoothCharacteristic? bleCharacteristic;

  @override
  State<DiagnosticsPage> createState() => _DiagnosticsPageState();
}

class _DiagnosticsPageState extends State<DiagnosticsPage> {
  StreamSubscription<String>? _sub;
  Timer? _tick;

  // Latest readings (null until the first message arrives)
  List<double>? _gyro, _peak, _acc;
  double? _turns;
  String _turnAxis = '';
  DateTime? _lastReading;

  // Where the prop gets its spin speed (any prop type). Set from the prop's  // 2.7
  // replies only, so it always shows what the prop really uses.  // 2.7
  String? _spinFrom; // 'gyro', 'slider', or null until the prop answers  // 2.7
  bool _gyroMissing = false; // gyro chosen but the sensor isn't answering  // 2.7

  // Terminal: the app's log of every line from the prop since it connected
  // (Constants.propLog), so it scrolls back to the start. Was: only lines
  // received while this page was open, last 500.
  List<String> get _lines => Constants.propLog;
  bool _paused = false;
  final ScrollController _scroll = ScrollController();
  final TextEditingController _cmd = TextEditingController();

  @override
  void initState() {
    super.initState();
    _sub = Constants.propMessages.stream.listen(_onMessage);
    // Open at the newest line; scroll up for the earlier ones
    WidgetsBinding.instance.addPostFrameCallback((_) => _toEnd());
    // Refresh "last update Ns ago" once a second
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _send('j1').then((_) {  // 2.7 start the readings, then
      if (mounted) _send('j?'); // ask the prop which spin source it uses (any prop)  // 2.7
    });  // 2.7
  }

  @override
  void dispose() {
    // Stop the readings when leaving (sent directly: this page is closing)
    widget.bleCharacteristic?.write('j0'.codeUnits).catchError((_) {});
    _sub?.cancel();
    _tick?.cancel();
    _scroll.dispose();
    _cmd.dispose();
    super.dispose();
  }

  Future<void> _send(String text, {bool show = false}) async {
    if (show) _addLine('> $text');
    try {
      await widget.bleCharacteristic?.write(text.codeUnits);
    } catch (e) {
      _addLine('! could not send "$text"');
    }
  }

  void _onMessage(String raw) {
    if (!mounted) return;
    final s = raw.replaceAll('\u0000', '').trimRight();
    _showNewLine(); // already in the log (added where messages arrive)
    final reply = s.trim();  // 2.7
    if (reply == 'using gyro' || reply == 'using slider' || reply == 'gyro on, no reply') {  // 2.7
      setState(() {  // 2.7
        _spinFrom = reply == 'using slider' ? 'slider' : 'gyro';  // 2.7
        _gyroMissing = reply == 'gyro on, no reply';  // 2.7
      });  // 2.7
      return;  // 2.7
    }  // 2.7
    if (!isDiagnosticsLine(raw)) return;
    final nums = _numbers(s.substring(1));
    switch (s[0]) {
      case 'G':
        if (nums.length >= 3) _gyro = nums.sublist(0, 3);
        break;
      case 'P':
        if (nums.length >= 3) _peak = nums.sublist(0, 3);
        break;
      case 'T':
        if (nums.isNotEmpty) _turns = nums[0];
        final axis = RegExp(r'([xyz])\s*$').firstMatch(s);
        _turnAxis = axis?.group(1) ?? '';
        break;
      case 'A':
        if (nums.length >= 3) _acc = nums.sublist(0, 3);
        break;
      default:
        return; // a reply ("zeroed" etc.): only the terminal shows it
    }
    _lastReading = DateTime.now();
  }

  /// A line from this page (a typed command, or a send error): into the log.
  void _addLine(String text) {
    if (!mounted) return;
    Constants.addPropLog(text);
    _showNewLine();
  }

  /// Redraws the terminal and, unless paused, scrolls to the newest line.
  void _showNewLine() {
    if (!mounted) return;
    setState(() {});
    if (!_paused) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _toEnd());
    }
  }

  void _toEnd() {
    if (_scroll.hasClients) {
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    }
  }

  String _ago() {
    if (_lastReading == null) return 'No readings yet';
    final s = DateTime.now().difference(_lastReading!).inSeconds;
    return s < 1 ? 'Last update just now' : 'Last update ${s}s ago';
  }

  // ---------- UI ----------

  Widget _xyz(String label, List<double>? v, {int decimals = 0, String unit = ''}) {
    String f(int i) => v == null ? '–' : v[i].toStringAsFixed(decimals);
    Widget cell(String axis, String value) => Expanded(
          child: Column(children: [
            Text(axis,
                style: const TextStyle(fontSize: 11, color: AppColors.mutedText)),
            Text(value,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()])),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        SizedBox(
          width: 96,
          child: Text('$label${unit.isEmpty ? '' : '\n$unit'}',
              style: const TextStyle(fontSize: 12.5, color: AppColors.subtitleText)),
        ),
        cell('x', f(0)),
        cell('y', f(1)),
        cell('z', f(2)),
      ]),
    );
  }

  Widget _gyroPanel() {
    final stale = _lastReading == null ||
        DateTime.now().difference(_lastReading!).inSeconds >= 2;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(_turns == null ? '–' : _turns!.toStringAsFixed(2),
                style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w800,
                    color: AppColors.orange,
                    height: 1,
                    fontFeatures: [FontFeature.tabularFigures()])),
            const SizedBox(width: 8),
            Expanded(  // 2.7 takes the space left, so the line can't overflow
              child: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                  'turns a second${_turnAxis.isEmpty ? '' : '\non the $_turnAxis axis'}',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.subtitleText)),
            ),
            ),  // 2.7
          ]),
          const SizedBox(height: 6),  // 2.7 "Last update" now on its own line (it overflowed beside the number)
          Row(children: [  // 2.7
              Icon(Icons.circle,
                  size: 9, color: stale ? AppColors.mutedText : AppColors.cyan),
              const SizedBox(width: 5),
              Expanded(child: Text(_ago(),  // 2.7
                  overflow: TextOverflow.ellipsis,  // 2.7
                  style: TextStyle(
                      fontSize: 11.5,
                      color: stale ? AppColors.mutedText : AppColors.cyan))),  // 2.7
          ]),  // 2.7
          const Divider(height: 18),
          _xyz('Gyro now', _gyro, unit: 'deg/s'),
          _xyz('Peak', _peak, unit: 'deg/s'),
          _xyz('Accelerometer', _acc, decimals: 1, unit: 'g'),
        ]),
      ),
    );
  }

  /// Gyro / Slider switch (any prop). Tapping sends jg or js; the switch only  // 2.7
  /// moves when the prop replies.  // 2.7
  Widget _spinSource() {  // 2.7
    return Padding(  // 2.7
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),  // 2.7
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [  // 2.7
        Row(children: [  // 2.7
          const Expanded(  // 2.7
            child: Text('Spin from',  // 2.7 was 'Dragon spin from'
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),  // 2.7
          ),  // 2.7
          SegmentedButton<String>(  // 2.7
            segments: const [  // 2.7
              ButtonSegment(value: 'gyro', label: Text('Gyro'), icon: Icon(Icons.explore_rounded, size: 17)),  // 2.7
              ButtonSegment(value: 'slider', label: Text('Slider'), icon: Icon(Icons.tune_rounded, size: 17)),  // 2.7
            ],  // 2.7
            selected: {if (_spinFrom != null) _spinFrom!},  // 2.7
            emptySelectionAllowed: true, // nothing selected until the prop answers  // 2.7
            showSelectedIcon: false,  // 2.7
            onSelectionChanged: (v) {  // 2.7
              if (v.isEmpty) return;  // 2.7
              _send(v.first == 'gyro' ? 'jg' : 'js', show: true); // the reply moves the switch  // 2.7
            },  // 2.7
            style: SegmentedButton.styleFrom(  // 2.7
              selectedBackgroundColor: AppColors.orange,  // 2.7
              selectedForegroundColor: AppColors.onAccent,  // 2.7
              visualDensity: VisualDensity.compact,  // 2.7
            ),  // 2.7
          ),  // 2.7
        ]),  // 2.7
        if (_spinFrom == null)  // 2.7
          const Text('Asking the prop…',  // 2.7
              style: TextStyle(fontSize: 11.5, color: AppColors.mutedText)),  // 2.7
        if (_gyroMissing)  // 2.7
          const Padding(  // 2.7
            padding: EdgeInsets.only(top: 2),  // 2.7
            child: Row(children: [  // 2.7
              Icon(Icons.warning_amber_rounded, size: 15, color: Color(0xFFFFC94D)),  // 2.7
              SizedBox(width: 5),  // 2.7
              Text('Gyro not answering – using the slider',  // 2.7
                  style: TextStyle(fontSize: 12, color: Color(0xFFFFC94D))),  // 2.7
            ]),  // 2.7
          ),  // 2.7
      ]),  // 2.7
    );  // 2.7
  }  // 2.7

  /// 2.7 Upload speed (moved here from the old Custom command page). Saved on
  /// the phone. A bigger size is agreed at the next upload or connection.
  void _setUploadSize(int value, int mtu) { // 2.7
    Constants.saveDataInt(Constants.BLE_MTU_KEY, mtu); // 2.7
    Constants.saveDataInt(Constants.BLE_MTU_MAX_DATA_KEY, value); // 2.7
    Constants.MTU = mtu; // 2.7
    setState(() => Constants.ble_upload_packet_size = value); // 2.7
  } // 2.7

  Widget _uploadSpeed() { // 2.7
    return Padding( // 2.7
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6), // 2.7
      child: Row(children: [ // 2.7
        const Expanded( // 2.7
          child: Text('Upload speed', // 2.7
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)), // 2.7
        ), // 2.7
        SegmentedButton<int>( // 2.7
          segments: const [ // 2.7 value = bytes in each piece
            ButtonSegment(value: 512, label: Text('Fastest')), // 2.7
            ButtonSegment(value: 147, label: Text('Fast')), // 2.7
            ButtonSegment(value: 20, label: Text('Slow')), // 2.7
          ], // 2.7
          selected: {Constants.ble_upload_packet_size}, // 2.7
          showSelectedIcon: false, // 2.7
          onSelectionChanged: (v) => // 2.7
              _setUploadSize(v.first, v.first == 512 ? 517 : v.first + 3), // 2.7
          style: SegmentedButton.styleFrom( // 2.7
            selectedBackgroundColor: AppColors.orange, // 2.7
            selectedForegroundColor: AppColors.onAccent, // 2.7
            visualDensity: VisualDensity.compact, // 2.7
          ), // 2.7
        ), // 2.7
      ]), // 2.7
    ); // 2.7
  } // 2.7

  Widget _buttons() {
    Widget b(String label, IconData icon, String cmd, {Color colour = AppColors.orange}) =>
        OutlinedButton.icon(
          onPressed: () => _send(cmd, show: true),
          icon: Icon(icon, size: 17),
          label: Text(label),
          style: OutlinedButton.styleFrom(
            foregroundColor: colour,
            side: BorderSide(color: colour),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            visualDensity: VisualDensity.compact,
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 4, children: [
          b('Start', Icons.play_arrow_rounded, 'j1'),
          b('Stop', Icons.stop_rounded, 'j0'),
          b('Reset peaks', Icons.restart_alt_rounded, 'jr', colour: AppColors.cyan),
          b('Re-zero', Icons.center_focus_strong_rounded, 'jz', colour: AppColors.cyan),
        ]),
        const Padding(
          padding: EdgeInsets.only(top: 2, left: 2),
          child: Text('Re-zero: hold the prop still while it zeroes (half a second).',
              style: TextStyle(fontSize: 11.5, color: AppColors.mutedText)),
        ),
      ]),
    );
  }

  Widget _terminal() {
    Widget tool(IconData icon, String tip, VoidCallback onTap) => IconButton(
          tooltip: tip,
          icon: Icon(icon, size: 20, color: AppColors.orange),
          visualDensity: VisualDensity.compact,
          onPressed: onTap,
        );
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 4, 0),
          child: Row(children: [
            const Icon(Icons.terminal_rounded, size: 18, color: AppColors.orange),
            const SizedBox(width: 8),
            Expanded(
                child: Text('Terminal (${_lines.length})',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
            tool(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                _paused ? 'Resume scrolling' : 'Pause scrolling', () {
              setState(() => _paused = !_paused);
              if (!_paused && _scroll.hasClients) {
                _scroll.jumpTo(_scroll.position.maxScrollExtent);
              }
            }),
            tool(Icons.delete_sweep_rounded, 'Clear', () => setState(_lines.clear)),
            tool(Icons.copy_rounded, 'Copy all', () async {
              await Clipboard.setData(ClipboardData(text: _lines.join('\n')));
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text('Copied ${_lines.length} lines.')));
            }),
            tool(Icons.share_rounded, 'Share', () {
              if (_lines.isEmpty) return;
              SharePlus.instance.share(ShareParams(
                  text: _lines.join('\n'), subject: 'Pixel Props diagnostics'));
            }),
          ]),
        ),
        const Divider(height: 1),
        Expanded(
          child: Container(
            color: Colors.black,
            // A scroll bar down the right side, always shown, that can be dragged
            child: Scrollbar(
              controller: _scroll,
              thumbVisibility: true,
              interactive: true,
              thickness: 8,
              radius: const Radius.circular(4),
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(10, 6, 18, 6), // was right 10: room for the bar
                itemCount: _lines.length,
                itemBuilder: (context, i) => Text(
                  _lines[i],
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: _lines[i].contains('  > ')
                        ? AppColors.orange
                        : AppColors.text,
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _sendBox() {
    void go() {
      final text = _cmd.text.trim();
      if (text.isEmpty) return;
      _send(text, show: true);
      _cmd.clear();
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _cmd,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => go(),
              style: const TextStyle(fontFamily: 'monospace'),
              decoration: const InputDecoration(
                hintText: 'Command, e.g. jr',
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: go,
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text('Send'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.orange,
              foregroundColor: AppColors.onAccent,
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // While the keyboard is open, hide the panels above the terminal, so the
    // terminal and the command box fit above the keyboard (they were pushed
    // under it). The panels come back when the keyboard closes.
    final bool typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: PagesAppBar(doleading: true, ptitle: 'Diagnostics'),
      body: Column(children: [
        if (!typing) ...[
          _gyroPanel(),
          _spinSource(),  // 2.7 every prop type
          _uploadSpeed(), // 2.7 Fastest / Fast / Slow
          _buttons(),
        ],
        Expanded(child: _terminal()),
        _sendBox(),
      ]),
    );
  }
}
