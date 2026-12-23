import 'package:flutter/material.dart';
import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/ui_kit.dart';
import 'package:PixelProps/bar_slider.dart'; // 2.7 standby pattern sliders
import 'package:PixelProps/prop_password.dart'; // 2.7 connection password
import 'package:PixelProps/compat.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:PixelProps/appbar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:async';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:PixelProps/constants.dart' as Constants;
import 'package:PixelProps/pattern_backup.dart';  // 2.7
import 'package:PixelProps/pattern_bmp.dart' // 2.7 Add a pattern: turn an ordinary picture for the dragon
    show dragonAnimFrameCount, decodePicture, gridFromCrop, encodePatternBmp; // 2.7
import 'package:path/path.dart' as p;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart'; // already used by Diagnostics: share the update Wi-Fi log
import 'package:network_info_plus/network_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';

class UpdateHoop extends StatefulWidget {
  //UpdateHoop({Key key, this.bleCharacteristic}) : super(key: key);
  UpdateHoop(this.bleCharacteristic);

  final BluetoothCharacteristic? bleCharacteristic;

  @override
  State<StatefulWidget> createState() {
    //  device.discoverServices();

    //  _asyncAction();
    return new UpdateHoopState(this.bleCharacteristic);
  }
}

class _LoginData {
  String wifiname = '';
  String wifipassword = '';
}

class UpdateHoopState extends State<UpdateHoop> {
  BluetoothCharacteristic? bleCharacteristic;

  UpdateHoopState(this.bleCharacteristic);

  final TextEditingController routerController = TextEditingController();
  final TextEditingController passWordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final alphanumeric = RegExp(r'^[a-zA-Z0-9]+$');
  // WiFi names and passwords may contain spaces and normal keyboard symbols
  // (e.g. "BT-Hub6", "Sky_1234"). The prop stores each in a 32-byte buffer
  // (hoopSsid / hoopPassword in the firmware), so 31 characters max.
  final wifiAllowed = RegExp(r'^[\x20-\x7E]+$');
  static const int wifiMaxLength = 31;

  /// Name of the WiFi network the phone is connected to, or null if Android
  /// won't say (no location permission, location off, or not on WiFi).
  Future<String?> _currentWifiName() async {
    try {
      final status = await Permission.locationWhenInUse.request();
      if (!status.isGranted) return null;
      String? name = await NetworkInfo().getWifiName();
      if (name == null) return null;
      // Android wraps the name in double quotes.
      if (name.length >= 2 && name.startsWith('"') && name.endsWith('"')) {
        name = name.substring(1, name.length - 1);
      }
      if (name.isEmpty || name == '<unknown ssid>') return null;
      return name;
    } catch (e) {
      print("Could not read WiFi name: $e");
      return null;
    }
  }

  Future<void> _fillCurrentWifi({bool showMessage = false}) async {
    final String? name = await _currentWifiName();
    if (!mounted) return;
    if (name != null) {
      setState(() {
        wifinamecontroller.text = name;
        _data.wifiname = name;
      });
    } else if (showMessage) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              "Couldn't read the WiFi name - make sure the phone is on WiFi, "
              "Location is switched on, and location permission is allowed.")));
    }
  }
  _LoginData _data = new _LoginData();

  Future<bool> _UpdateHoop() async {
    await Future.delayed(Duration(milliseconds: 250));
    //send.add('b'.toString().codeUnits[0]);
    List<int> send = [];

    send.add(0x77);
    _data.wifiname.split('').forEach((ch) => send.add(ch.codeUnitAt(0)));
    await bleCharacteristic?.write(send);

    send = [];
    send.add(0x70);
    await Future.delayed(Duration(milliseconds: 250));
    _data.wifipassword.split('').forEach((ch) => send.add(ch.codeUnitAt(0)));
    await bleCharacteristic?.write(send);

    await Future.delayed(Duration(milliseconds: 250));
    bleCharacteristic?.write([0x75]);

    return true;
  }

  Future<bool> saveDataString(String nameKey, String data) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    return await preferences.setString(nameKey, data);
  }

  void loadDataString() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    await Future.delayed(Duration(milliseconds: 1250));

    _data.wifiname = preferences.getString("wifiname") ?? "";

    print(_data.wifiname);

    _data.wifipassword = preferences.getString("wifipassword") ?? "";

    wifinamecontroller.text = _data.wifiname;
    pwcontroller.text = _data.wifipassword;

    // Prefer the network the phone is on right now.
    await _fillCurrentWifi();
  }

  void submit() {
    // First validate form.
    if (this._formKey.currentState!.validate()) {
      _formKey.currentState!.save(); // Save our form now.

      print('Printing the login data.');
      print('Email: ${_data.wifiname}');
      print('Password: ${_data.wifipassword}');

      saveDataString("wifiname", _data.wifiname.toString());
      saveDataString("wifipassword", _data.wifipassword.toString());
      _UpdateHoop();
    }
  }

  Future<void> submitsave(BuildContext context) async { // 2.7 was void (now waits for the battery check)
    // First validate form.
    if (this._formKey.currentState!.validate()) {
      _formKey.currentState!.save(); // Save our form now.

      print('Printing the login data.');
      print('Email: ${_data.wifiname}');
      print('Password: ${_data.wifipassword}');

      saveDataString("wifiname", _data.wifiname.toString());
      saveDataString("wifipassword", _data.wifipassword.toString());
      if (!await _confirmCharged()) return; // 2.7 ask about the battery first
      _startUpdate();
    }
  }

  /// 2.7 The update rewrites the prop's software (and can change its flash
  /// layout); losing power part-way can leave it needing a USB cable.
  /// Ask the user to confirm the battery is full before starting.
  Future<bool> _confirmCharged() async { // 2.7
    bool charged = false; // 2.7
    final bool? ok = await showDialog<bool>( // 2.7
      context: context, // 2.7
      barrierDismissible: false, // 2.7
      builder: (ctx) => StatefulBuilder( // 2.7
        builder: (ctx, setD) => AlertDialog( // 2.7
          title: Row(children: const [ // 2.7
            Icon(Icons.battery_charging_full_rounded, // 2.7
                color: AppColors.orange, size: 26), // 2.7
            SizedBox(width: 10), // 2.7
            Expanded(child: Text("Is the prop fully charged?")), // 2.7
          ]), // 2.7
          content: Column(mainAxisSize: MainAxisSize.min, children: [ // 2.7
            const Text( // 2.7
                "The update takes a few minutes and the prop restarts several times. " // 2.7
                "If the battery runs out part-way, the prop may need a USB cable to fix it.\n\n" // 2.7
                "Charge it fully first, and keep it switched on and near the WiFi until the update has finished."), // 2.7
            const SizedBox(height: 8), // 2.7
            CheckboxListTile( // 2.7
              contentPadding: EdgeInsets.zero, // 2.7
              controlAffinity: ListTileControlAffinity.leading, // 2.7
              value: charged, // 2.7
              onChanged: (v) => setD(() => charged = v ?? false), // 2.7
              title: const Text("The prop is fully charged"), // 2.7
            ), // 2.7
          ]), // 2.7
          actions: [ // 2.7
            TextButton( // 2.7
              onPressed: () => Navigator.of(ctx).pop(false), // 2.7
              child: const Text("Cancel"), // 2.7
            ), // 2.7
            ElevatedButton.icon( // 2.7
              onPressed: charged ? () => Navigator.of(ctx).pop(true) : null, // 2.7 only once ticked
              icon: const Icon(Icons.system_update_rounded), // 2.7
              label: const Text("Update"), // 2.7
            ), // 2.7
          ], // 2.7
        ), // 2.7
      ), // 2.7
    ); // 2.7
    return ok == true; // 2.7
  } // 2.7

  // ---------------------------------------------------------------------
  // Update progress. The prop reports over Bluetooth:
  //   {-ouS            download starting
  //   {-ouP:K:T        P% done, K KB/s, about T seconds left
  //   {-ouD            finished  -> app replies ^ok (prop repeats D until then)
  //   {-ouF            failed
  //   {-ouL<text>      one Wi-Fi diagnostics line (before S; none of
  //                    S/F follows if Wi-Fi fails: the timeout still applies)
  // ---------------------------------------------------------------------
  _UpdateStage _stage = _UpdateStage.idle;
  // Wi-Fi diagnostics lines from the prop ({-ouL) for this attempt, oldest
  // first, each with a mm:ss.t time. Shown on the progress card.
  final List<String> _updateLog = [];
  static const int _updateLogMax = 200;
  final ScrollController _logScroll = ScrollController();
  int _percent = 0;
  int _kbPerSec = 0;
  int _secondsLeft = 0;
  StreamSubscription<String>? _propSub;
  Timer? _noReplyTimer;
  // 2.7 Two steps: the prop downloads the updater (shown as 0-50%), then
  // restarts into it and the updater fetches and installs the main software
  // on its own, without Bluetooth (shown as "please wait" at 50%). The app
  // waits until it sees this prop on Bluetooth again, then shows finished.
  StreamSubscription<List<ScanResult>>? _scanSub; // 2.7
  Timer? _scanTimer; // 2.7
  Timer? _backTimer; // 2.7
  DateTime _finishStart = DateTime.now(); // 2.7
  static const Duration _minRestart = Duration(seconds: 15); // 2.7 ignore the prop before it has restarted
  static const Duration _backTimeout = Duration(minutes: 5); // 2.7
  Timer? _creepTimer; // 2.7 moves the bar slowly from 50% to 99% during step 2
  double _finishValue = 0.5; // 2.7
  double _finishFrom = 0.5; // 2.7 where the bar was when the prop handed over
  int _finishEstimate = 60; // 2.7 seconds, worked out from the step 1 speed
  static const int _finishOverhead = 40; // 2.7 restarts, WiFi, copying (s)
  static const int _mainSoftwareKB = 1800; // 2.7 about the size of pixel_props.bin

  static const Duration _startTimeout = Duration(seconds: 60);
  static const Duration _stallTimeout = Duration(seconds: 45);

  Future<void> _startUpdate() async {
    _propSub?.cancel();
    _stopWatching(); // 2.7
    _propSub = Constants.propMessages.stream.listen(_onPropMessage);
    setState(() {
      _stage = _UpdateStage.waiting;
      _updateLog.clear(); // each attempt starts with an empty Wi-Fi log
      _percent = 0;
      _kbPerSec = 0;
      _secondsLeft = 0;
    });
    _armTimer(_startTimeout);
    await _UpdateHoop(); // sends WiFi name, password and the update command
  }

  void _armTimer(Duration d) {
    _noReplyTimer?.cancel();
    _noReplyTimer = Timer(d, () {
      if (!mounted) return;
      if (_stage == _UpdateStage.waiting ||
          _stage == _UpdateStage.downloading) {
        setState(() => _stage = _UpdateStage.noReply);
      }
    });
  }

  void _onPropMessage(String msg) {
    if (!msg.startsWith("{-ou")) return;
    final body = msg.substring(4).trim();
    if (body.startsWith("L")) {
      // A Wi-Fi diagnostics line: only kept and shown, nothing else changes
      final text = msg.replaceAll('\u0000', '').trimRight();
      final i = text.indexOf("{-ouL");
      _addUpdateLog(i >= 0 ? text.substring(i + 5) : body.substring(1));
      return;
    }
    if (body.startsWith("S")) {
      _armTimer(_stallTimeout);
      setState(() => _stage = _UpdateStage.downloading);
    } else if (body.startsWith("D")) {
      // Acknowledge every D: the prop keeps sending it until it hears ^ok.
      Constants.sendData("^ok", bleCharacteristic);
      _noReplyTimer?.cancel();
      if (_stage != _UpdateStage.done && _stage != _UpdateStage.finishing) { // 2.7
        _startFinishing(); // 2.7 was: straight to done
      }
    } else if (body.startsWith("F")) {
      _noReplyTimer?.cancel();
      setState(() => _stage = _UpdateStage.failed);
    } else {
      final parts = body.split(":");
      final p = int.tryParse(parts[0]);
      if (p == null) return;
      _armTimer(_stallTimeout);
      setState(() {
        _stage = _UpdateStage.downloading;
        _percent = p.clamp(0, 100);
        if (parts.length > 1) _kbPerSec = int.tryParse(parts[1]) ?? _kbPerSec;
        if (parts.length > 2) {
          _secondsLeft = int.tryParse(parts[2]) ?? _secondsLeft;
        }
      });
    }
  }

  // 2.7 Step 2: wait for this prop to show up on Bluetooth again.
  void _startFinishing() {
    _finishStart = DateTime.now(); // 2.7
    final int speed = _kbPerSec > 10 ? _kbPerSec : 50; // 2.7 KB/s from step 1
    _finishEstimate = _finishOverhead + _mainSoftwareKB ~/ speed; // 2.7
    Constants.updateInProgress = true; // 2.7 no "prop disconnected" box while it restarts
    // 2.7 Props with the updater slot download nothing first (bar at 0%);
    // others downloaded the updater first (bar at 50%). Creep on from there.
    _finishFrom = _stage == _UpdateStage.downloading ? _percent / 200 : 0.0; // 2.7
    setState(() { // 2.7
      _stage = _UpdateStage.finishing; // 2.7
      _finishValue = _finishFrom; // 2.7
    }); // 2.7
    _creepTimer?.cancel(); // 2.7
    _creepTimer = Timer.periodic(const Duration(seconds: 1), (t) { // 2.7
      if (!mounted || _stage != _UpdateStage.finishing) { t.cancel(); return; } // 2.7
      final secs = DateTime.now().difference(_finishStart).inSeconds; // 2.7
      setState(() => _finishValue = // 2.7
          (_finishFrom + (0.99 - _finishFrom) * secs / _finishEstimate).clamp(_finishFrom, 0.99).toDouble()); // 2.7 then waits at 99%
    }); // 2.7
    final id = bleCharacteristic?.remoteId; // 2.7
    _scanSub?.cancel(); // 2.7
    _scanSub = FlutterBluePlus.scanResults.listen((results) { // 2.7
      if (!mounted || _stage != _UpdateStage.finishing || id == null) return; // 2.7
      final since = _finishStart.add(_minRestart); // 2.7
      for (final r in results) { // 2.7
        if (r.device.remoteId == id && r.timeStamp.isAfter(since)) { // 2.7
          _propIsBack(); // 2.7
          return; // 2.7
        } // 2.7
      } // 2.7
    }); // 2.7
    _scanTimer?.cancel(); // 2.7
    _scanTimer = Timer.periodic(const Duration(seconds: 6), (t) async { // 2.7
      if (!mounted || _stage != _UpdateStage.finishing) { t.cancel(); return; } // 2.7
      if (DateTime.now().isBefore(_finishStart.add(_minRestart))) return; // 2.7
      try { // 2.7
        if (!FlutterBluePlus.isScanningNow) { // 2.7
          await FlutterBluePlus.startScan(timeout: const Duration(seconds: 4)); // 2.7
        } // 2.7
      } catch (e) { // 2.7
        print("Scan for prop failed: $e"); // 2.7
      } // 2.7
    }); // 2.7
    _backTimer?.cancel(); // 2.7
    _backTimer = Timer(_backTimeout, () { // 2.7
      if (!mounted || _stage != _UpdateStage.finishing) return; // 2.7
      _stopWatching(); // 2.7
      setState(() => _stage = _UpdateStage.noReply); // 2.7
    }); // 2.7
  }

  void _propIsBack() { // 2.7
    _stopWatching(); // 2.7
    setState(() { // 2.7
      _stage = _UpdateStage.done; // 2.7
      _percent = 100; // 2.7
      _secondsLeft = 0; // 2.7
    }); // 2.7
  } // 2.7

  void _addUpdateLog(String text) {
    if (!mounted) return;
    final t = DateTime.now();
    final stamp = '${t.minute.toString().padLeft(2, '0')}:'
        '${t.second.toString().padLeft(2, '0')}.'
        '${t.millisecond ~/ 100}';
    setState(() {
      _updateLog.add('$stamp  $text');
      if (_updateLog.length > _updateLogMax) {
        _updateLog.removeRange(0, _updateLog.length - _updateLogMax);
      }
    });
    // Keep the newest line in view
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_logScroll.hasClients) {
        _logScroll.jumpTo(_logScroll.position.maxScrollExtent);
      }
    });
  }

  /// The Wi-Fi log box on the progress card: newest line at the bottom,
  /// with Copy and Share like the Diagnostics terminal.
  Widget _updateLogBox() {
    Widget tool(IconData icon, String tip, VoidCallback onTap) => IconButton(
          icon: Icon(icon, size: 18, color: AppColors.mutedText),
          tooltip: tip,
          visualDensity: VisualDensity.compact,
          onPressed: onTap,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          const Icon(Icons.wifi_rounded, size: 16, color: AppColors.orange),
          const SizedBox(width: 6),
          Expanded(
              child: Text('Wi-Fi log (${_updateLog.length})',
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600))),
          tool(Icons.copy_rounded, 'Copy all', () async {
            await Clipboard.setData(
                ClipboardData(text: _updateLog.join('\n')));
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text('Copied ${_updateLog.length} lines.')));
          }),
          tool(Icons.share_rounded, 'Share', () {
            if (_updateLog.isEmpty) return;
            SharePlus.instance.share(ShareParams(
                text: _updateLog.join('\n'),
                subject: 'Pixel Props update Wi-Fi log'));
          }),
        ]),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Container(
            color: Colors.black,
            constraints: const BoxConstraints(maxHeight: 180),
            child: Scrollbar(
              controller: _logScroll,
              thumbVisibility: true,
              interactive: true,
              thickness: 6,
              child: ListView.builder(
                controller: _logScroll,
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
                itemCount: _updateLog.length,
                itemBuilder: (context, i) => Text(
                  _updateLog[i],
                  style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: AppColors.text),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _stopWatching() { // 2.7
    Constants.updateInProgress = false; // 2.7
    _scanSub?.cancel(); // 2.7
    _scanTimer?.cancel(); // 2.7
    _backTimer?.cancel(); // 2.7
    _creepTimer?.cancel(); // 2.7
  } // 2.7

  @override
  void dispose() {
    _propSub?.cancel();
    _noReplyTimer?.cancel();
    _stopWatching(); // 2.7
    _logScroll.dispose();
    super.dispose();
  }

  String _timeLeft(int s) {
    if (s <= 0) return "almost done";
    if (s < 60) return "about $s s left";
    final m = s ~/ 60, r = s % 60;
    return r == 0 ? "about $m min left" : "about $m min $r s left";
  }

  Widget _progressCard() {
    late IconData icon;
    late Color colour;
    late String title;
    late String detail;
    switch (_stage) {
      case _UpdateStage.waiting:
        icon = Icons.wifi_find_rounded;
        colour = AppColors.cyan;
        title = "Waiting for the prop";
        detail = "Sent your WiFi details. The prop is joining WiFi…";
        break;
      case _UpdateStage.downloading:
        icon = Icons.downloading_rounded;
        colour = AppColors.cyan;
        title = "Updating  ${_percent ~/ 2}%"; // 2.7 step 1 is the first half
        detail = _kbPerSec > 0
            ? "Step 1 of 2 · $_kbPerSec KB/s · ${_timeLeft(_secondsLeft)}" // 2.7
            : "Step 1 of 2 · Downloading…"; // 2.7
        break;
      case _UpdateStage.finishing: // 2.7
        icon = Icons.hourglass_top_rounded; // 2.7
        colour = AppColors.cyan; // 2.7
        title = "Please wait…  ${(_finishValue * 100).round()}%"; // 2.7
        detail = // 2.7
            "The prop is installing its new software by itself and may restart a few times - keep it switched on. " // 2.7
            "Its LEDs show progress: green bar = downloading, white flash = finished, red = a problem (it keeps trying). " // 2.7
            "This screen carries on when the prop shows up on Bluetooth again."; // 2.7
        break; // 2.7
      case _UpdateStage.done:
        icon = Icons.check_circle_rounded;
        colour = const Color(0xFF4ADE80);
        title = "Update finished";
        detail = "The prop is back on Bluetooth with its new software. Restart the app and reconnect."; // 2.7 was: "The prop is restarting with its new software."
        break;
      case _UpdateStage.failed:
        icon = Icons.error_outline_rounded;
        colour = const Color(0xFFFF6B6B);
        title = "Update failed";
        detail =
            "Check the WiFi name and password, and that it's a 2.4GHz network, then try again.";
        break;
      case _UpdateStage.noReply:
        icon = Icons.portable_wifi_off_rounded;
        colour = AppColors.orange;
        title = "No reply from the prop";
        detail =
            "It may still be updating. Wait a minute, or check the WiFi details and try again.";
        break;
      case _UpdateStage.idle:
        return const SizedBox.shrink();
    }

    final bool busy = _stage == _UpdateStage.waiting ||
        _stage == _UpdateStage.downloading ||
        _stage == _UpdateStage.finishing; // 2.7

    return SectionCard(
      children: [
        Row(children: [
          Icon(icon, color: colour, size: 28),
          const SizedBox(width: 12),
          Expanded(
              child: Text(title, style: heading(size: 18, colour: colour))),
        ]),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: _stage == _UpdateStage.waiting
                ? null
                : (_stage == _UpdateStage.downloading
                    ? _percent / 200 // 2.7 was _percent / 100: step 1 fills half the bar
                    : (_stage == _UpdateStage.finishing // 2.7
                        ? _finishValue // 2.7 50% creeping to 99%
                        : (_stage == _UpdateStage.done ? 1 : 0))),
            minHeight: 12,
            backgroundColor: AppColors.track,
            color: colour,
          ),
        ),
        const SizedBox(height: 10),
        Text(detail,
            style: const TextStyle(
                color: AppColors.mutedText, fontSize: 13.5, height: 1.4)),
        if (_updateLog.isNotEmpty) ...[ // Wi-Fi lines from the prop, any stage
          const SizedBox(height: 12),
          _updateLogBox(),
        ],
        if (!busy) ...[
          const SizedBox(height: 14),
          _stage == _UpdateStage.done
              ? PrimaryButton(
                  icon: Icons.done_rounded,
                  label: "Done",
                  onPressed: () => Navigator.pop(context))
              : SecondaryButton(
                  icon: Icons.refresh_rounded,
                  label: "Try again",
                  onPressed: () => submitsave(context)),
        ],
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    loadDataString();
  }

  final wifinamecontroller = TextEditingController();
  final pwcontroller = TextEditingController();

  bool _showPassword = false;

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: "Update prop",
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The prop's ESP32 only has a 2.4GHz radio, so it cannot
              // join a 5GHz network to download the update.
              const NoteBox(
                  'The prop can only join a 2.4GHz WiFi network. If your router has separate 2.4GHz and 5GHz networks, choose the 2.4GHz one (often ending "-2.4G").',
                  icon: Icons.wifi_tethering_error_rounded),
              SectionCard(
                title: 'WiFi details',
                icon: Icons.wifi_rounded,
                subtitle:
                    'The prop joins this network to download its new software.',
                children: [
                  const FieldLabel('NETWORK NAME'),
                  TextFormField(
                      controller: wifinamecontroller,
                      maxLength: wifiMaxLength,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: fieldDecoration(
                        hint: 'e.g. BT-Hub6-ABCD',
                        icon: Icons.router_outlined,
                        suffix: IconButton(
                          icon: const Icon(Icons.wifi_find_rounded,
                              color: AppColors.cyan),
                          tooltip: "Use the phone's current WiFi",
                          onPressed: () => _fillCurrentWifi(showMessage: true),
                        ),
                      ),
                      validator: (value) {
                        value ??= "";
                        if (value.trim().isEmpty) {
                          return 'Enter the network name';
                        }
                        if (!wifiAllowed.hasMatch(value)) {
                          return 'Use normal keyboard characters only';
                        }
                        return null;
                      },
                      onSaved: (String? value) {
                        this._data.wifiname = value ?? "";
                      }),
                  const SizedBox(height: 6),
                  const FieldLabel('PASSWORD'),
                  TextFormField(
                      controller: pwcontroller,
                      maxLength: wifiMaxLength,
                      autocorrect: false,
                      enableSuggestions: false,
                      obscureText: !_showPassword,
                      decoration: fieldDecoration(
                        hint: 'WiFi password',
                        icon: Icons.lock_outline_rounded,
                        suffix: IconButton(
                          icon: Icon(
                              _showPassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: AppColors.mutedText),
                          tooltip:
                              _showPassword ? 'Hide password' : 'Show password',
                          onPressed: () =>
                              setState(() => _showPassword = !_showPassword),
                        ),
                      ),
                      validator: (value) {
                        value ??= "";
                        if (value.trim().isEmpty) {
                          return 'Enter the WiFi password';
                        }
                        if (!wifiAllowed.hasMatch(value)) {
                          return 'Use normal keyboard characters only';
                        }
                        return null;
                      },
                      onSaved: (String? value) {
                        this._data.wifipassword = value ?? "";
                      }),
                ],
              ),
              _progressCard(),
              if (_stage == _UpdateStage.idle)
                PrimaryButton(
                  icon: Icons.system_update_rounded,
                  label: 'Save and update prop',
                  onPressed: () => submitsave(context),
                ),
              const HintText(
                  'The prop restarts when the update finishes. Restart the app afterwards.'),
            ],
          ),
        ),
      ],
    );
  }
}

class _HoopParameters {
  String hoop_name = '';
  String number_leds = '';
}

class HoopParameters extends StatefulWidget {
  //UpdateHoop({Key key, this.bleCharacteristic}) : super(key: key);
  HoopParameters(this.bleCharacteristic);

  final BluetoothCharacteristic? bleCharacteristic;

  @override
  State<StatefulWidget> createState() {
    //  device.discoverServices();

    //  _asyncAction();
    return new HoopParametersState(this.bleCharacteristic);
  }
}

class HoopParametersState extends State<HoopParameters> {
  BluetoothCharacteristic? bleCharacteristic;

  HoopParametersState(this.bleCharacteristic);

  final TextEditingController hoopnameController = TextEditingController();
  final TextEditingController numberledsController = TextEditingController();

  final _formKey = GlobalKey<FormState>();
  final alphanumericspace = RegExp(r'^[a-zA-Z0-9 ]+$');
  final numeric = RegExp(r'^[0-9]+$');
  _HoopParameters _dataP = new _HoopParameters();

  bool power_at_start = true;

  bool _result = false;

  String? prop_type;

  StreamSubscription<String>? _infoSub; // 2.7
  // 2.7 Dragon's upright calibration, from the prop's reply to j? (firmware 2.7.017+):
  // "137°" or "Not done". null: no such line (older firmware, or not a dragon).
  String? _uprightCal; // 2.7
  // 2.7 Dragon's fine adjustment in degrees, from "trim 5 deg" (firmware 2.7.021+).
  // null: no such line (older firmware, or not a dragon), so no slider.
  int? _trim; // 2.7
  int? _trimDrag; // 2.7 the slider's value while it is being dragged (not sent yet)
  DateTime? _trimSentAt; // 2.7 when *dtrim was last sent
  // 2.7 Dragon's number of spokes, from "spokes 3" or "spokes 4" in the reply to j?.
  // null: no such line (older firmware), so it can't be changed and is 3.
  int? _spokes; // 2.7
  int? _spokesPick; // 2.7 chosen on this page, sent by "Save to prop"

  // 2.7 Dragon's spoke wiring, from the "pins: ..." lines in the reply to j?.
  // null: no such line (older firmware, or not a dragon), so no buttons.
  bool? _swap23; // 2.7 spokes 2 and 3 swapped (*dpins)
  bool _swap24 = false; // 2.7 spokes 2 and 4 swapped (*dpins4, 4 spokes only)

  /// 2.7 Reads the lines about swapped spokes: the reply to j? and to the two commands.
  void _readPins(String line) { // 2.7
    final m = RegExp(r'^2-([34]) (swapped|normal), restart$').firstMatch(line); // 2.7 "2-3 swapped, restart"
    if (m != null) { // 2.7
      final bool swapped = m.group(2) == 'swapped'; // 2.7
      setState(() => m.group(1) == '3' ? _swap23 = swapped : _swap24 = swapped); // 2.7
    } else if (line == 'pins: 2-4 swapped' || line == '2-4 swap (4 spk)') { // 2.7
      setState(() => _swap24 = true); // 2.7
    } else if (line == 'pins: 2-3 swapped') { // 2.7
      setState(() => _swap23 = true); // 2.7
    } else if (line == 'pins: 3 spokes' || line == 'pins: 4 spokes') { // 2.7
      setState(() => _swap23 = false); // 2.7
    } // 2.7
  } // 2.7

  /// 2.7 Asks first, because the prop restarts. Each send swaps them over.
  Future<void> _swapPins(String command, String spokes) async { // 2.7
    final bool? yes = await showDialog<bool>( // 2.7
      context: context, // 2.7
      builder: (context) => AlertDialog( // 2.7
        title: Text('Swap spokes $spokes?'), // 2.7
        content: const Text('The prop restarts to use the change, so you will need to reconnect.'), // 2.7
        actions: [ // 2.7
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')), // 2.7
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Swap')), // 2.7
        ], // 2.7
      ), // 2.7
    ); // 2.7
    if (yes != true) return; // 2.7
    bleCharacteristic?.write(command.codeUnits).catchError((e) { // 2.7
      print("Prop settings: could not send $command: $e"); // 2.7
    }); // 2.7
  } // 2.7

  /// 2.7 "Spoke wiring": a button for *dpins and, with 4 spokes, one for *dpins4.
  Widget _pinsCard() { // 2.7
    final bool four = _spokes == 4; // 2.7
    return SectionCard( // 2.7
      title: 'Spoke wiring', // 2.7
      icon: Icons.swap_horiz_rounded, // 2.7
      subtitle: 'For a dragon with two spokes wired the wrong way round.', // 2.7
      children: [ // 2.7
        InfoRow('Spokes 2 and 3', _swap23! ? 'Swapped' : 'Normal'), // 2.7
        SecondaryButton( // 2.7
          icon: Icons.swap_horiz_rounded, // 2.7
          label: 'Swap spokes 2 and 3', // 2.7
          onPressed: () => _swapPins('*dpins', '2 and 3'), // 2.7
        ), // 2.7
        if (four) ...[ // 2.7
          const SizedBox(height: 14), // 2.7
          InfoRow('Spokes 2 and 4', _swap24 ? 'Swapped' : 'Normal'), // 2.7
          SecondaryButton( // 2.7
            icon: Icons.swap_horiz_rounded, // 2.7
            label: 'Swap spokes 2 and 4', // 2.7
            onPressed: () => _swapPins('*dpins4', '2 and 4'), // 2.7
          ), // 2.7
        ], // 2.7
        HintText(four // 2.7
            ? 'With 4 spokes, 2 and 4 is normally the one to swap. Press again to swap back.' // 2.7
            : 'Press again to swap back.'), // 2.7
      ], // 2.7
    ); // 2.7
  } // 2.7

  // 2.7 Dragon's unlit centre and full width in tenths of a mm, from "size 372,4500"
  // in the reply to j?. null: no such line (older firmware), so they can't be changed.
  ({int unlit, int full})? _size; // 2.7
  final TextEditingController _unlitController = TextEditingController(); // 2.7 mm
  final TextEditingController _fullController = TextEditingController(); // 2.7 mm

  /// 2.7 "37.2" as 372, or null if it isn't a number with at most one decimal.
  int? _tenths(String? s) { // 2.7
    final String t = (s ?? '').trim().replaceAll(',', '.'); // 2.7
    return RegExp(r'^\d{1,4}(\.\d)?$').hasMatch(t) ? (double.parse(t) * 10).round() : null; // 2.7
  } // 2.7

  /// 2.7 Dragon: the two sizes the prop needs to draw pictures the right shape.
  List<Widget> _sizeFields() => [ // 2.7
        const SizedBox(height: 14), // 2.7
        const FieldLabel('UNLIT CENTRE (MM)'), // 2.7
        TextFormField( // 2.7
          controller: _unlitController, // 2.7
          keyboardType: const TextInputType.numberWithOptions(decimal: true), // 2.7
          decoration: fieldDecoration(hint: 'e.g. 37.2', icon: Icons.adjust_rounded), // 2.7
          validator: (v) { // 2.7
            final int? n = _tenths(v), full = _tenths(_fullController.text); // 2.7
            if (n == null || n > 3000) return 'Enter 0 to 300 mm'; // 2.7
            if (full != null && n >= full) return 'Must be smaller than the full width'; // 2.7
            return null; // 2.7
          }, // 2.7
        ), // 2.7
        const HintText('The width of the middle that has no LEDs, across the staff from the first LED on one side to the first LED on the other.'), // 2.7
        const SizedBox(height: 14), // 2.7
        const FieldLabel('FULL WIDTH (MM)'), // 2.7
        TextFormField( // 2.7
          controller: _fullController, // 2.7
          keyboardType: const TextInputType.numberWithOptions(decimal: true), // 2.7
          decoration: fieldDecoration(hint: 'e.g. 450', icon: Icons.straighten_rounded), // 2.7
          validator: (v) { // 2.7
            final int? n = _tenths(v); // 2.7
            return n == null || n < 500 || n > 20000 ? 'Enter 50 to 2000 mm' : null; // 2.7
          }, // 2.7
        ), // 2.7
        const HintText('The width of the whole circle of light, to the outside of the last LEDs. The 30-LED dragon is 37.2 and 450.'), // 2.7
      ]; // 2.7

  bool? _passSet; // 2.7 "pass set 1" / "pass set 0" in the reply to j?. null: older firmware, no password

  // 2.7 Dragon's standby pattern (the rainbow it plays when held still), from
  // "rest 1,5,5" in the reply to j?: on or off, seconds still before it starts,
  // sensitivity 1-9. null: no such line (older firmware, or not a dragon).
  ({bool on, int secs, int sens})? _rest; // 2.7
  int? _restSecsDrag, _restSensDrag; // 2.7 slider positions while being dragged (not sent yet)
  DateTime? _restSentAt; // 2.7 when *drest was last sent
  static const List<int> _restSecs = [1, 2, 3, 4, 5, 10, 20, 30, 60]; // 2.7 the middle one is the normal 5 s

  /// 2.7 Sends all three, e.g. "*drest=1,5,5". The prop saves them and replies "rest 1,5,5".
  void _sendRest({bool? on, int? secs, int? sens}) { // 2.7
    final r = _rest; // 2.7
    if (r == null) return; // 2.7
    final n = (on: on ?? r.on, secs: secs ?? r.secs, sens: sens ?? r.sens); // 2.7
    setState(() { // 2.7
      _rest = n; // 2.7
      _restSecsDrag = _restSensDrag = null; // 2.7
    }); // 2.7
    _restSentAt = DateTime.now(); // 2.7
    final String text = '*drest=${n.on ? 1 : 0},${n.secs},${n.sens}'; // 2.7
    bleCharacteristic?.write(text.codeUnits).catchError((e) { // 2.7
      print("Prop settings: could not send $text: $e"); // 2.7
    }); // 2.7
  } // 2.7

  /// 2.7 "Standby pattern": on / off, how long until it starts, how sensitive.
  Widget _restCard() { // 2.7
    final r = _rest; // 2.7
    if (r == null) { // 2.7
      return const SectionCard( // 2.7
        title: 'Standby pattern', // 2.7
        icon: Icons.bedtime_outlined, // 2.7
        children: [HintText("Update the prop's firmware to change the standby pattern.")], // 2.7
      ); // 2.7
    } // 2.7
    int at = _restSecs.indexWhere((s) => s >= r.secs); // 2.7 the nearest position at or above the prop's value
    if (at < 0) at = _restSecs.length - 1; // 2.7
    final int secs = _restSecsDrag == null ? r.secs : _restSecs[_restSecsDrag!]; // 2.7
    final int sens = _restSensDrag ?? r.sens; // 2.7
    Widget ends(String left, String right) => Row( // 2.7 words under a slider
          mainAxisAlignment: MainAxisAlignment.spaceBetween, // 2.7
          children: [ // 2.7
            for (final t in [left, 'Normal', right]) // 2.7
              Text(t, style: const TextStyle(color: AppColors.mutedText, fontSize: 12)), // 2.7
          ], // 2.7
        ); // 2.7
    return SectionCard( // 2.7
      title: 'Standby pattern', // 2.7
      icon: Icons.bedtime_outlined, // 2.7
      subtitle: 'The rainbow the dragon plays when it is held still.', // 2.7
      children: [ // 2.7
        SwitchListTile( // 2.7
          contentPadding: EdgeInsets.zero, // 2.7
          title: const Text('Play it when held still'), // 2.7
          value: r.on, // 2.7
          onChanged: (v) => _sendRest(on: v), // 2.7
        ), // 2.7
        if (r.on) ...[ // 2.7
          InfoRow('Starts after', '$secs ${secs == 1 ? 'second' : 'seconds'}'), // 2.7
          BarSlider( // 2.7
            min: 0, // 2.7
            max: _restSecs.length - 1, // 2.7
            divisions: _restSecs.length - 1, // 2.7
            bars: _restSecs.length, // 2.7
            label: 'Time until standby', // 2.7
            value: at.toDouble(), // 2.7
            onDrag: (v) => setState(() => _restSecsDrag = v.round()), // 2.7
            onChangeEnd: (v) => _sendRest(secs: _restSecs[v.round()]), // 2.7
          ), // 2.7
          ends('Sooner', 'Later'), // 2.7
          const SizedBox(height: 14), // 2.7
          InfoRow('Sensitivity', sens == 5 ? 'Normal' : '$sens of 9'), // 2.7
          BarSlider( // 2.7
            min: 1, // 2.7
            max: 9, // 2.7
            divisions: 8, // 2.7
            bars: 9, // 2.7
            label: 'Sensitivity', // 2.7
            value: r.sens.toDouble(), // 2.7
            onDrag: (v) => setState(() => _restSensDrag = v.round()), // 2.7
            onChangeEnd: (v) => _sendRest(sens: v.round()), // 2.7
          ), // 2.7
          ends('Less', 'More'), // 2.7
          const HintText('More: a small movement brings your pattern back. Less: it takes a bigger movement, so standby comes on more easily.'), // 2.7
        ], // 2.7
        const HintText('Changes are saved on the dragon straight away.'), // 2.7
      ], // 2.7
    ); // 2.7
  } // 2.7

  /// 2.7 Sends the total adjustment, e.g. "*dtrim=-1". The prop replies "trim -1 deg".
  void _sendTrim(int n) { // 2.7
    setState(() { // 2.7
      _trim = n; // 2.7
      _trimDrag = null; // 2.7
    }); // 2.7
    _trimSentAt = DateTime.now(); // 2.7
    bleCharacteristic?.write('*dtrim=$n'.codeUnits).catchError((e) { // 2.7
      print("Prop settings: could not send *dtrim=$n: $e"); // 2.7
    }); // 2.7
  } // 2.7

  /// 2.7 "Picture angle": slider in 1 degree steps, minus / plus, and Reset.
  Widget _trimControls() { // 2.7
    final bool on = _uprightCal != 'Not done'; // 2.7 not calibrated: shown but disabled
    final int v = _trimDrag ?? _trim ?? 0; // 2.7 can be outside the slider's range
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [ // 2.7
      InfoRow('Picture angle', '${v > 0 ? '+' : ''}$v°'), // 2.7
      Row(children: [ // 2.7
        IconButton( // 2.7
          icon: const Icon(Icons.remove_rounded), // 2.7
          tooltip: 'Turn 1° anticlockwise', // 2.7
          onPressed: on && v > -30 ? () => _sendTrim(v - 1) : null, // 2.7
        ), // 2.7
        Expanded( // 2.7
          child: Slider( // 2.7
            value: v.clamp(-30, 30).toDouble(), // 2.7
            min: -30, // 2.7
            max: 30, // 2.7
            divisions: 60, // 2.7 1 degree steps
            onChanged: on ? (d) => setState(() => _trimDrag = d.round()) : null, // 2.7
            onChangeEnd: on // 2.7 sent when let go, and only if it was moved
                ? (d) { // 2.7
                    if (_trimDrag != null) _sendTrim(d.round()); // 2.7
                  } // 2.7
                : null, // 2.7
          ), // 2.7
        ), // 2.7
        IconButton( // 2.7
          icon: const Icon(Icons.add_rounded), // 2.7
          tooltip: 'Turn 1° clockwise', // 2.7
          onPressed: on && v < 30 ? () => _sendTrim(v + 1) : null, // 2.7
        ), // 2.7
      ]), // 2.7
      SecondaryButton( // 2.7
        icon: Icons.restart_alt_rounded, // 2.7
        label: 'Reset', // 2.7
        onPressed: on ? () => _sendTrim(0) : null, // 2.7
      ), // 2.7
    ]); // 2.7
  } // 2.7

  Future<bool> _UpdateHoop() async {
    await Future.delayed(Duration(milliseconds: 250));
    //send.add('b'.toString().codeUnits[0]);
    List<int> send = [];

    send.add(68);
    _dataP.hoop_name.split('').forEach((ch) => send.add(ch.codeUnitAt(0)));
    bleCharacteristic?.write(send);

    send = [];
    send.add(0x6E);
    await Future.delayed(Duration(milliseconds: 250));
    _dataP.number_leds.split('').forEach((ch) => send.add(ch.codeUnitAt(0)));
    bleCharacteristic?.write(send);

    await Future.delayed(Duration(milliseconds: 250));

    return true;
  }

  Future<bool> saveDataString(String nameKey, String data) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    return await preferences.setString(nameKey, data);
  }

  Future<bool> loadDataString() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    await Future.delayed(Duration(milliseconds: 1250));

    _dataP.hoop_name = preferences.getString("hoop_name") ?? "";

    print(_dataP.hoop_name);

    _dataP.number_leds = preferences.getString("number_leds") ?? "";

    hoopnameController.text = _dataP.hoop_name;
    if (!numeric.hasMatch(_dataP.number_leds)) {
      numberledsController.text = "Enter LED count";
    } else {
      numberledsController.text = _dataP.number_leds;
    }

    if (preferences.getString(Constants.POWERATSTART) == "y") {
      power_at_start = true;
    } else {
      power_at_start = false;
    }

    prop_type = preferences.getString(Constants.PROP_TYPE);
    return true;
  }

  Future<bool> _UpdateHoopP() async {
    await Future.delayed(Duration(milliseconds: 250));
    //send.add('b'.toString().codeUnits[0]);
    List<int> send = [];

    send.add(0x68);
    _dataP.hoop_name.split('').forEach((ch) => send.add(ch.codeUnitAt(0)));
    await bleCharacteristic?.write(send);

    send = [];
    send.add(0x6E);
    await Future.delayed(Duration(milliseconds: 250));
    _dataP.number_leds.split('').forEach((ch) => send.add(ch.codeUnitAt(0)));
    await bleCharacteristic?.write(send);

    await Future.delayed(Duration(milliseconds: 250));
    // bleCharacteristic?.write([0x75]);
    send = [];
    if (power_at_start) {
      await bleCharacteristic?.write([0x5B]);
    } else {
      await bleCharacteristic?.write([0x5D]);
    }
    // 2.7 Dragon spokes: before the prop type, because the prop restarts when it gets that
    if ((prop_type ?? Constants.prop_type) == 'd' && // 2.7
        _spokes != null && // 2.7 only firmware that knows the command
        _spokesPick != null && // 2.7
        _spokesPick != _spokes) { // 2.7
      try { // 2.7
        await bleCharacteristic?.write('*dspokes=$_spokesPick'.codeUnits); // 2.7
      } catch (e) { // 2.7
        print("Prop settings: could not send *dspokes=$_spokesPick: $e"); // 2.7
      } // 2.7
      await Future.delayed(Duration(milliseconds: 250)); // 2.7
    } // 2.7
    // 2.7 Dragon size: also before the prop type, if it was changed or the staff isn't the 30-LED one
    final int? unlit = _tenths(_unlitController.text), full = _tenths(_fullController.text); // 2.7
    if ((prop_type ?? Constants.prop_type) == 'd' && _size != null && unlit != null && full != null && // 2.7
        ((unlit: unlit, full: full) != _size || _dataP.number_leds != '30')) { // 2.7 until it is sent, the prop spaces the LEDs as on the 30-LED staff
      try { // 2.7
        await bleCharacteristic?.write('*dsize=$unlit,$full'.codeUnits); // 2.7
      } catch (e) { // 2.7
        print("Prop settings: could not send *dsize=$unlit,$full: $e"); // 2.7
      } // 2.7
      await Future.delayed(Duration(milliseconds: 250)); // 2.7
    } // 2.7
    saveDataString("hoop_name", _dataP.hoop_name.toString());
    Constants.sendData("~" + (prop_type ?? Constants.prop_type), bleCharacteristic);

    return true;
  }

  void submit(BuildContext context) {
    // First validate form.
    if (this._formKey.currentState!.validate()) {
      _formKey.currentState!.save(); // Save our form now.

      saveDataString("hoop_name", _dataP.hoop_name.toString());
      saveDataString("number_leds", _dataP.number_leds.toString());
      if (power_at_start) {
        saveDataString(Constants.POWERATSTART, 'y');
      } else {
        saveDataString(Constants.POWERATSTART, 'n');
      }
      saveDataString(Constants.PROP_TYPE, prop_type ?? Constants.prop_type);

      print('Hoop name: ${_dataP.hoop_name}');
      print('number leds: ${_dataP.number_leds}');

      print("Prop Type  ${prop_type}");

      _UpdateHoopP();
      Navigator.pop(context);
    }
  }

  void _value1Changed(bool? value) =>
      setState(() => power_at_start = value ?? false);

  @override
  void initState() {
    super.initState();
    _result = false;
    loadDataString().then((result) {
      // If we need to rebuild the widget with the resulting data,
      // make sure to use `setState`
      if (!mounted) return;
      setState(() {
        _result = result;
      });
    });
    _infoSub = Constants.propMessages.stream.listen((msg) { // 2.7
      if (!mounted) return; // 2.7
      final line = msg.replaceAll('\u0000', '').trim(); // 2.7
      final upright = RegExp(r'^upright (\d+) deg$').firstMatch(line); // 2.7 "upright 137 deg"
      if (upright != null) { // 2.7
        setState(() => _uprightCal = '${upright.group(1)}°'); // 2.7
      } else if (line == 'upright not set') { // 2.7 other "upright ..." lines are ignored
        setState(() => _uprightCal = 'Not done'); // 2.7
      } // 2.7
      final spokes = RegExp(r'^spokes ([34])$').firstMatch(line); // 2.7 "spokes 4"
      if (spokes != null) { // 2.7
        setState(() => _spokes = int.parse(spokes.group(1)!)); // 2.7
      } // 2.7
      _readPins(line); // 2.7
      final size = Constants.parseDragonSize(line); // 2.7 "size 372,4500"
      if (size != null) { // 2.7
        if (_size == null) { // 2.7 only the first time: later replies must not undo typing
          _unlitController.text = Constants.tenthsText(size.unlit); // 2.7
          _fullController.text = Constants.tenthsText(size.full); // 2.7
        } // 2.7
        setState(() => _size = size); // 2.7
      } // 2.7
      if (line == 'pass set 1' || line == 'pass set 0') { // 2.7
        setState(() => _passSet = line.endsWith('1')); // 2.7
      } // 2.7
      final rest = RegExp(r'^rest ([01]),(\d+),([1-9])$').firstMatch(line); // 2.7 "rest 1,5,5"
      if (rest != null) { // 2.7
        final got = (on: rest.group(1) == '1', secs: int.parse(rest.group(2)!), sens: int.parse(rest.group(3)!)); // 2.7
        // 2.7 A late reply to an earlier change must not undo a newer one
        final bool late = got != _rest && // 2.7
            _restSentAt != null && // 2.7
            DateTime.now().difference(_restSentAt!) < const Duration(seconds: 1); // 2.7
        if (!late) setState(() => _rest = got); // 2.7
      } // 2.7
      final trim = RegExp(r'^trim (-?\d+) deg$').firstMatch(line); // 2.7 "trim -5 deg"
      if (trim != null) { // 2.7
        final int n = int.parse(trim.group(1)!); // 2.7
        // 2.7 Quick presses: a late reply to an earlier press must not undo a newer one
        final bool late = n != _trim && // 2.7
            _trimSentAt != null && // 2.7
            DateTime.now().difference(_trimSentAt!) < const Duration(seconds: 1); // 2.7
        if (!late) setState(() => _trim = n); // 2.7
      } // 2.7
    }); // 2.7
    bleCharacteristic?.write('j?'.codeUnits).catchError((e) { // 2.7 the reply includes the upright line
      print("Prop settings: could not ask the prop for its calibration: $e"); // 2.7
    }); // 2.7
  }

  @override
  void dispose() { // 2.7
    _infoSub?.cancel(); // 2.7
    super.dispose(); // 2.7
  } // 2.7

  static const List<List<String>> _propTypes = [
    ["h", "Hoop"],
    ["3", "Poi 36"],
    ["7", "Poi 72"],
    ["1", "Poi 128HD"],
    ["c", "Contact Poi"],
    ["g", "Pixel Grenades"],
    ["a", "Pixel Handles"],
    ["s", "Pixel Sword"],
    ["d", "Pixel Dragon"],
    ["f", "Pixel Fans"],
  ];

  @override
  Widget build(BuildContext context) {
    if (_result == false) {
      return Scaffold(
        appBar: PagesAppBar(doleading: true, ptitle: "Prop settings"), // was: AppBar(title: const LogoTitle("Prop settings"))  // 2.7
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return SettingsPage(
      title: "Prop settings",
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionCard(
                title: 'Your prop',
                icon: Icons.tune_rounded,
                children: [
                  const FieldLabel('PROP NAME'),
                  TextFormField(
                      controller: hoopnameController,
                      decoration: fieldDecoration(
                          hint: 'e.g. My Hoop', icon: Icons.badge_outlined),
                      validator: (value) {
                        value ??= "";
                        if (value.isEmpty) {
                          return 'Enter a name';
                        }
                        if (!alphanumericspace.hasMatch(value)) {
                          return 'Letters, numbers and spaces only';
                        }
                        return null;
                      },
                      onSaved: (String? value) {
                        this._dataP.hoop_name = value ?? "";
                      }),
                  const SizedBox(height: 14),
                  FieldLabel(prop_type == 'd' ? 'LEDS ON ONE SPOKE' : 'NUMBER OF LEDS'), // 2.7
                  TextFormField(
                      controller: numberledsController,
                      keyboardType: TextInputType.number,
                      decoration: fieldDecoration(
                          hint: '10 to 600', icon: Icons.light_mode_outlined),
                      validator: (value) {
                        value ??= "";
                        if (value.isEmpty || !numeric.hasMatch(value)) {
                          return 'Enter a number between 10 and 600';
                        }
                        final n = int.parse(value);
                        if (n < 10 || n > 600) {
                          return 'Enter a number between 10 and 600';
                        }
                        return null;
                      },
                      onSaved: (String? value) {
                        this._dataP.number_leds = value ?? "";
                      }),
                  if (prop_type == 'd') ...[ // 2.7 only shown when Pixel Dragon is picked
                    const HintText('Count the LEDs on one spoke, for example 30 or 80. Switch the prop off and on after saving.'), // 2.7 was: use 30
                    if (_size != null) // 2.7
                      ..._sizeFields() // 2.7
                    else // 2.7 older firmware: always the 30-LED staff's size
                      const HintText("Update the prop's firmware to set the size of the unlit centre."), // 2.7
                  ], // 2.7
                ],
              ),
              SectionCard(
                title: 'Prop type',
                icon: Icons.category_outlined,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in _propTypes)
                        choiceChip(
                          label: t[1],
                          selected: prop_type == t[0],
                          onTap: () => setState(() => prop_type = t[0]),
                        ),
                    ],
                  ),
                  if (prop_type == 'd') ...[ // 2.7 number of spokes
                    const SizedBox(height: 14), // 2.7
                    const FieldLabel('NUMBER OF SPOKES'), // 2.7
                    if (_spokes != null) // 2.7
                      Wrap( // 2.7
                        spacing: 8, // 2.7
                        runSpacing: 8, // 2.7
                        children: [ // 2.7
                          for (final n in const [3, 4]) // 2.7
                            choiceChip( // 2.7
                              label: '$n spokes', // 2.7
                              selected: (_spokesPick ?? _spokes) == n, // 2.7
                              onTap: () => setState(() => _spokesPick = n), // 2.7
                            ), // 2.7
                        ], // 2.7
                      ) // 2.7
                    else // 2.7 older firmware: always 3
                      const HintText('3 spokes. Update the prop\'s firmware to choose 3 or 4.'), // 2.7
                  ], // 2.7
                  if (_uprightCal != null) // 2.7 dragon only
                    InfoRow('Upright calibration', _uprightCal!), // 2.7
                  if (prop_type == 'd') ...[ // 2.7 only shown when Pixel Dragon is picked
                    const SizedBox(height: 10), // 2.7
                    SecondaryButton( // 2.7 moved here from About prop
                      icon: Icons.explore_outlined, // 2.7
                      label: 'Calibrate dragon', // 2.7
                      onPressed: () { // 2.7 *dup: the prop lights spoke 1 green and measures which way is up
                        bleCharacteristic?.write('*dup'.codeUnits).catchError((e) { // 2.7
                          print("Prop settings: could not send *dup: $e"); // 2.7
                        }); // 2.7
                      }, // 2.7
                    ), // 2.7
                  ], // 2.7
                  if (_trim != null) _trimControls(), // 2.7 dragon on firmware 2.7.021+ only
                ],
              ),
              if (prop_type == 'd' && _swap23 != null) _pinsCard(), // 2.7 dragon only
              if (prop_type == 'd') _restCard(), // 2.7 dragon only
              PropPasswordCard(bleCharacteristic, // 2.7
                  // 2.7 2.7.046 has the password but no way back in if it is forgotten, so there it can only be changed or removed
                  isSet: _passSet == true || Constants.propFirmwareAtLeast(2, 7, 47) ? _passSet : null), // 2.7
              SectionCard(
                title: 'Start-up',
                icon: Icons.power_settings_new_rounded,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show power bars when switched on'),
                    value: power_at_start,
                    onChanged: _value1Changed,
                  ),
                ],
              ),
              PrimaryButton(
                icon: Icons.save_rounded,
                label: 'Save to prop',
                onPressed: () => submit(context),
              ),
              const HintText('Restart the app after saving.'),
            ],
          ),
        ),
      ],
    );
  }
}

class customCommand extends StatefulWidget {
  //UpdateHoop({Key key, this.bleCharacteristic}) : super(key: key);
  customCommand(this.bleCharacteristic);

  final BluetoothCharacteristic? bleCharacteristic;

  @override
  State<StatefulWidget> createState() {
    //  device.discoverServices();

    //  _asyncAction();
    return new customCommandState(this.bleCharacteristic);
  }
}

class customCommandState extends State<customCommand> {
  BluetoothCharacteristic? bleCharacteristic;

  customCommandState(this.bleCharacteristic);

  final TextEditingController hoopnameController = TextEditingController();
  final TextEditingController numberledsController = TextEditingController();

  final _formKey = GlobalKey<FormState>();
  final alphanumericspace = RegExp(r'^[a-zA-Z0-9 ]+$');
  final alphanumericspacequestion = RegExp(r'^[a-zA-Z0-9? ]+$');
  final alphanumericspacequestiongt = RegExp(r'^[a-zA-Z0-9? >]+$');
  final numeric = RegExp(r'^[0-9]+$');
  _HoopParameters _dataP = new _HoopParameters();


  Future<bool> _UpdateHoop() async {
    await Future.delayed(Duration(milliseconds: 250));
    //send.add('b'.toString().codeUnits[0]);
    List<int> send = [];

    send.add(68);
    _dataP.hoop_name.split('').forEach((ch) => send.add(ch.codeUnitAt(0)));
    bleCharacteristic?.write(send);

    send = [];
    send.add(0x6E);
    await Future.delayed(Duration(milliseconds: 250));
    _dataP.number_leds.split('').forEach((ch) => send.add(ch.codeUnitAt(0)));
    bleCharacteristic?.write(send);

    await Future.delayed(Duration(milliseconds: 250));

    return true;
  }

  Future<bool> saveDataString(String nameKey, String data) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    return await preferences.setString(nameKey, data);
  }

  void loadDataString() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    await Future.delayed(Duration(milliseconds: 1250));

    _dataP.hoop_name = preferences.getString("hoop_name") ?? "";

    print(_dataP.hoop_name);

    _dataP.number_leds = preferences.getString("number_leds") ?? "";

    hoopnameController.text = _dataP.hoop_name;
    if (!numeric.hasMatch(_dataP.number_leds)) {
      numberledsController.text = "Enter LED count";
    } else {
      numberledsController.text = _dataP.number_leds;
    }
  }

  Future<bool> _UpdateHoopP() async {
    await Future.delayed(Duration(milliseconds: 250));
    //send.add('b'.toString().codeUnits[0]);
    List<int> send = [];

    _dataP.hoop_name.split('').forEach((ch) => send.add(ch.codeUnitAt(0)));
    bleCharacteristic?.write(send);

    return true;
  }

  void submit() {
    // First validate form.
    if (this._formKey.currentState!.validate()) {
      _formKey.currentState!.save(); // Save our form now.

      _UpdateHoopP();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: "Custom command",
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionCard(
                title: 'Send a command',
                icon: Icons.terminal_rounded,
                subtitle:
                    'Sends text straight to the prop. For testing and advanced use.',
                children: [
                  TextFormField(
                      controller: hoopnameController,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: fieldDecoration(
                          hint: 'Command', icon: Icons.chevron_right_rounded),
                      validator: (value) {
                        value ??= "";
                        if (value.isEmpty) {
                          return 'Enter a command';
                        }
                        if (!alphanumericspacequestiongt.hasMatch(value)) {
                          return 'Letters, numbers, spaces, ? and > only';
                        }
                        return null;
                      },
                      onSaved: (String? value) {
                        this._dataP.hoop_name = value ?? "";
                      }),
                  const SizedBox(height: 14),
                  PrimaryButton(
                    icon: Icons.send_rounded,
                    label: 'Send',
                    onPressed: submit,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class aboutHoop extends StatefulWidget {
  //UpdateHoop({Key key, this.bleCharacteristic}) : super(key: key);
  aboutHoop(this.bleCharacteristic, this.drive_space, this.chipid);

  final BluetoothCharacteristic? bleCharacteristic;
  final int drive_space;
  final String chipid;

  @override
  State<StatefulWidget> createState() {
    //  device.discoverServices();

    //  _asyncAction();
    return new aboutHoopState(
        this.bleCharacteristic, this.drive_space, this.chipid);
  }
}

class aboutHoopState extends State<aboutHoop> {
  BluetoothCharacteristic? bleCharacteristic;
  int drive_space; // 2.7 was final: refreshed from the prop when the page opens
  String chipid;
  aboutHoopState(this.bleCharacteristic, this.drive_space, this.chipid);

  StreamSubscription<String>? _infoSub; // 2.7
  bool _refreshing = false; // 2.7
  int? _leds; // 2.7 dragon only: LEDs per spoke, from "type d, 30 LEDs" in the reply to j?
  ({int unlit, int full})? _size; // 2.7 from "size 372,4500"
  // Full prop software version with build number, e.g. "2.7.002", from the
  // prop's "version 2.7.002" reply to j?. null: no reply (older firmware).
  String? _propVersionFull;
  // 2.7 Dragon's upright calibration, from the same j? reply (firmware 2.7.017+):
  // "137°" or "Not done". null: no such line (older firmware, or not a dragon).
  String? _uprightCal; // 2.7

  // 2.7 Ask the prop for fresh details ("qp": storage, total, pattern count)
  // every time this page opens, as patterns may have been added or deleted.
  @override
  void initState() { // 2.7
    super.initState(); // 2.7
    _infoSub = Constants.propMessages.stream.listen((msg) { // 2.7
      if (!mounted) return; // 2.7
      final line = msg.replaceAll('\u0000', '').trim();
      if (line.startsWith("version ")) { // reply to j?: "version 2.7.002"
        final v = line.substring(8).trim();
        if (v.isNotEmpty) setState(() => _propVersionFull = v);
        return;
      }
      final upright = RegExp(r'^upright (\d+) deg$').firstMatch(line); // 2.7 "upright 137 deg"
      if (upright != null) { // 2.7
        setState(() => _uprightCal = '${upright.group(1)}°'); // 2.7
        return; // 2.7
      } // 2.7
      final leds = RegExp(r'^type d, (\d+) LEDs$').firstMatch(line); // 2.7 "type d, 30 LEDs"
      if (leds != null) { // 2.7
        setState(() => _leds = int.parse(leds.group(1)!)); // 2.7
        return; // 2.7
      } // 2.7
      final size = Constants.parseDragonSize(line); // 2.7
      if (size != null) { // 2.7
        setState(() => _size = size); // 2.7
        return; // 2.7
      } // 2.7
      if (line == 'upright not set') { // 2.7 other "upright ..." lines are ignored
        setState(() => _uprightCal = 'Not done'); // 2.7
        return; // 2.7
      } // 2.7
      if (msg.startsWith("{-s")) { // 2.7 free space
        final int? v = int.tryParse(msg.substring(3).trim()); // 2.7
        if (v != null) setState(() => drive_space = v); // 2.7
      } else if (msg.startsWith("{-d") || msg.startsWith("{-f")) { // 2.7 total / pattern count
        setState(() => _refreshing = false); // 2.7 pages.dart has stored them: redraw
      } // 2.7
    }); // 2.7
    _refreshing = true; // 2.7
    bleCharacteristic?.write([0x71, 0x70]).catchError((e) { // 2.7 'qp' = send prop details
      print("About prop: could not ask the prop for its details: $e"); // 2.7
    }); // 2.7
    // Also ask "j?" (as Diagnostics does): its reply includes "version 2.7.002"
    Future.delayed(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      bleCharacteristic?.write('j?'.codeUnits).catchError((e) {
        print("About prop: could not ask the prop for its version: $e");
      });
    });
    Future.delayed(const Duration(seconds: 5), () { // 2.7 stop showing "checking" if no reply
      if (mounted && _refreshing) setState(() => _refreshing = false); // 2.7
    }); // 2.7
  } // 2.7

  @override
  void dispose() { // 2.7
    _infoSub?.cancel(); // 2.7
    super.dispose(); // 2.7
  } // 2.7

  final TextEditingController hoopnameController = TextEditingController();
  final TextEditingController numberledsController = TextEditingController();

  final _formKey = GlobalKey<FormState>();
  final alphanumericspace = RegExp(r'^[a-zA-Z0-9 ]+$');
  final numeric = RegExp(r'^[0-9]+$');
  _HoopParameters _dataP = new _HoopParameters();

  Future<bool> _UpdateHoop() async {
    await Future.delayed(Duration(milliseconds: 250));
    //send.add('b'.toString().codeUnits[0]);
    List<int> send = [];

    send.add(68);
    _dataP.hoop_name.split('').forEach((ch) => send.add(ch.codeUnitAt(0)));
    bleCharacteristic?.write(send);

    send = [];
    send.add(0x6E);
    await Future.delayed(Duration(milliseconds: 250));
    _dataP.number_leds.split('').forEach((ch) => send.add(ch.codeUnitAt(0)));
    bleCharacteristic?.write(send);

    await Future.delayed(Duration(milliseconds: 250));

    return true;
  }

  Future<bool> saveDataString(String nameKey, String data) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    return await preferences.setString(nameKey, data);
  }

  void loadDataString() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    await Future.delayed(Duration(milliseconds: 1250));

    _dataP.hoop_name = preferences.getString("hoop_name") ?? "";

    print(_dataP.hoop_name);

    _dataP.number_leds = preferences.getString("number_leds") ?? "";

    hoopnameController.text = _dataP.hoop_name;
    if (!numeric.hasMatch(_dataP.number_leds)) {
      numberledsController.text = "Enter LED count";
    } else {
      numberledsController.text = _dataP.number_leds;
    }
  }

  /// Sends 'h' + the default name (saved on the prop without a restart).
  Future<void> _resetPropName() async {
    final List<int> send = [0x68];
    Constants.DEFAULT_PROP_NAME
        .split('')
        .forEach((ch) => send.add(ch.codeUnitAt(0)));
    try {
      await bleCharacteristic?.write(send);
    } catch (e) {
      print(e);
    }
    await Future.delayed(const Duration(milliseconds: 250));
  }

  Future<bool> resetall() async {
    await Future.delayed(Duration(milliseconds: 250));
    //send.add('b'.toString().codeUnits[0]);

    // Put the prop's name back to the default first, so the
    // "Set up your prop" pop-up appears on the next connect.
    await _resetPropName();

    bleCharacteristic?.write([105]);

    final directory = await getApplicationDocumentsDirectory();
    Directory d = Directory(directory.path + "/" + Constants.PATTERN_DIRECTORY);
    if (d.existsSync()) {
      d.deleteSync(recursive: true);
    }
    Directory s =
        Directory(directory.path + "/" + Constants.SEQUENCE_DIRECTORY);
    if (s.existsSync()) {
      s.deleteSync(recursive: true);
    }

    SharedPreferences preferences = await SharedPreferences.getInstance();

    await preferences.remove("files_already_downloaded");
    await preferences.remove("files_list_downloaded");
    await preferences.remove("latest_patterns");
    await preferences.remove(Constants.chipid_patterns_string);
    await preferences.setString(Constants.FIRST_START, "Y");

    await Future.delayed(Duration(milliseconds: 250));

    SystemChannels.platform.invokeMethod('SystemNavigator.pop');
    exit(0);

    return true;
  }

  Future<bool> resetallh() async {
    await Future.delayed(Duration(milliseconds: 250));
    //send.add('b'.toString().codeUnits[0]);

    // Put the prop's name back to the default first, so the
    // "Set up your prop" pop-up appears on the next connect.
    await _resetPropName();

    bleCharacteristic?.write([105]);

    final directory = await getApplicationDocumentsDirectory();
    Directory d =
        Directory(directory.path + "/" + Constants.chipid_patterns_directory);
    if (d.existsSync()) {
      d.deleteSync(recursive: true);
    }
    d.createSync();

    Directory d1 = Directory(directory.path +
        "/" +
        Constants.PATTERN_DIRECTORY +
        "/" +
        Constants.SEQUENCE_DIRECTORY);
    if (d1.existsSync()) {
      d1.deleteSync(recursive: true);
    }
    d1.createSync();

    SharedPreferences preferences = await SharedPreferences.getInstance();

    await preferences.remove(Constants.chipid_patterns_string);

    return true;
  }

  Future<bool> resetallhp() async {
    await Future.delayed(Duration(milliseconds: 250));
    //send.add('b'.toString().codeUnits[0]);

    bleCharacteristic?.write([105]);

    final directory = await getApplicationDocumentsDirectory();
    Directory d =
        Directory(directory.path + "/" + Constants.chipid_patterns_directory);
    if (d.existsSync()) {
      d.deleteSync(recursive: true);
    }
    d.createSync();

    SharedPreferences preferences = await SharedPreferences.getInstance();

    await preferences.remove(Constants.chipid_patterns_string);

    return true;
  }

  void submit() {
    // First validate form.
    // if (this._formKey.currentState!.validate()) {
    //    _formKey.currentState!.save(); // Save our form now.
    showDialog(
      context: context,
      builder: (BuildContext context) {
        // return object of type Dialog
        return AlertDialog(
          title: new Text("Pixel Props"),
          content: new Text(
              "Reset your prop and remove all patterns from the app? The app and prop will both restart."),  // 2.7
          actions: <Widget>[
            // usually buttons at the bottom of the dialog
            new Container(
                child: Row(
              children: [
                FlatButton(
                  child: new Text("OK"),  // 2.7
                  onPressed: () {
                    print("Pressed ok");

                    resetall();

                    Navigator.of(context).pop();

                    return true;
                  },
                ),
                FlatButton(
                  child: new Text("Cancel"),  // 2.7
                  onPressed: () {
                    print("Pressed caNCEL");
                    Navigator.of(context).pop();
                    return false;
                  },
                ),
              ],
            )),
          ],
        );
      },
    );

    // }
  }

  void submitH() {
    // First validate form.
    // if (this._formKey.currentState!.validate()) {
    //    _formKey.currentState!.save(); // Save our form now.
    showDialog(
      context: context,
      builder: (BuildContext context) {
        // return object of type Dialog
        return AlertDialog(
          title: new Text("Pixel Props"),
          content: new Text("Reset your prop?"),  // 2.7
          actions: <Widget>[
            // usually buttons at the bottom of the dialog
            new Container(
                child: Row(
              children: [
                FlatButton(
                  child: new Text("OK"),  // 2.7
                  onPressed: () {
                    print("Pressed ok");

                    resetallh();

                    Navigator.of(context).pop();

                    return true;
                  },
                ),
                FlatButton(
                  child: new Text("Cancel"),  // 2.7
                  onPressed: () {
                    print("Pressed caNCEL");
                    Navigator.of(context).pop();
                    return false;
                  },
                ),
              ],
            )),
          ],
        );
      },
    );

    // }
  }

  void submitHP() {
    // First validate form.
    // if (this._formKey.currentState!.validate()) {
    //    _formKey.currentState!.save(); // Save our form now.
    showDialog(
      context: context,
      builder: (BuildContext context) {
        // return object of type Dialog
        return AlertDialog(
          title: new Text("Pixel Props"),
          content: new Text("Remove all patterns from your prop?"),  // 2.7
          actions: <Widget>[
            // usually buttons at the bottom of the dialog
            new Container(
                child: Row(
              children: [
                FlatButton(
                  child: new Text("OK"),  // 2.7
                  onPressed: () {
                    print("Pressed ok");

                    resetallhp();

                    Navigator.of(context).pop();

                    return true;
                  },
                ),
                FlatButton(
                  child: new Text("Cancel"),  // 2.7
                  onPressed: () {
                    print("Pressed caNCEL");
                    Navigator.of(context).pop();
                    return false;
                  },
                ),
              ],
            )),
          ],
        );
      },
    );

    // }
  }

  String _kb(int bytes) => '${(bytes / 1024).toStringAsFixed(0)} KB';

  @override
  Widget build(BuildContext context) {
    final int total = Constants.propFileSystem > 0 // 2.7 the prop's real size
        ? Constants.propFileSystem // 2.7
        : Constants.FILE_SYSTEM; // 2.7 was always this fixed size
    final int used = (total - drive_space).clamp(0, total);
    final double usedFraction = total > 0 ? used / total : 0;

    return SettingsPage(
      title: "About prop",
      appBar: PagesAppBar(doleading: true, ptitle: "About prop"),
      children: [
        SectionCard(
          title: 'Prop info',
          icon: Icons.info_outline_rounded,
          children: [
            InfoRow('Prop ID', chipid.isEmpty ? '-' : chipid),
            InfoRow('App version',
                '${Constants.VERSIONMAJOR}.${Constants.VERSIONMINOR}'),
            if (_propVersionFull != null) // with build number, e.g. 2.7.002
              InfoRow('Prop software', _propVersionFull!)
            else if (Constants.propvMa != null)
              InfoRow('Prop software',
                  '${Constants.propvMa}.${Constants.propvMi ?? "0"}'),
            if (_uprightCal != null) // 2.7 dragon only
              InfoRow('Upright calibration', _uprightCal!), // 2.7
            if (_leds != null) ...[ // 2.7 dragon only
              InfoRow('LEDs on one spoke', '$_leds'), // 2.7
              if (_size != null) ...[ // 2.7
                InfoRow('Unlit centre', '${Constants.tenthsText(_size!.unlit)} mm'), // 2.7
                InfoRow('Full width', '${Constants.tenthsText(_size!.full)} mm'), // 2.7
              ], // 2.7
            ], // 2.7
          ],
        ),
        SectionCard(
          title: 'Storage',
          icon: Icons.sd_storage_outlined,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: usedFraction,
                minHeight: 10,
                backgroundColor: AppColors.track,
                color: AppColors.cyan,
              ),
            ),
            const SizedBox(height: 8),
            if (_refreshing) // 2.7
              const Text('Checking the prop…', // 2.7
                  style: TextStyle(color: AppColors.mutedText, fontSize: 12.5)), // 2.7
            InfoRow('Used', _kb(used)),
            InfoRow('Free', _kb(drive_space)),
            InfoRow('Total', _kb(total)),
            InfoRow('Patterns', // 2.7
                Constants.propPatternCount >= 0 ? '${Constants.propPatternCount}' : '-'), // 2.7
          ],
        ),
        SectionCard(
          title: 'Reset',
          icon: Icons.restart_alt_rounded,
          subtitle: "You'll be asked to confirm. These can't be undone.",
          children: [
            SecondaryButton(
              icon: Icons.layers_clear_outlined,
              label: 'Remove all patterns from prop',
              onPressed: () async {  // 2.7 offer a backup first
                if (await offerBackupFirst(context,  // 2.7
                    'This removes every pattern from the prop. Your patterns on this phone stay.')) submitHP();  // 2.7
              },  // 2.7
            ),
            const SizedBox(height: 10),
            SecondaryButton(
              icon: Icons.restart_alt_rounded,
              label: 'Reset prop',
              danger: true,
              onPressed: () async {  // 2.7 offer a backup first
                if (await offerBackupFirst(context,  // 2.7
                    'Resetting the prop removes every pattern from it. Your patterns on this phone stay.')) submitH();  // 2.7
              },  // 2.7
            ),
            const SizedBox(height: 10),
            SecondaryButton(
              icon: Icons.delete_forever_outlined,
              label: 'Reset prop and app',
              danger: true,
              onPressed: () async {  // 2.7 offer a backup first: this deletes My Patterns too
                if (await offerBackupFirst(context,  // 2.7
                    'This also deletes My Patterns from this phone, for good.')) submit();  // 2.7
              },  // 2.7
            ),
          ],
        ),
      ],
    );
  }
}

class UploadSequence extends StatefulWidget {
  //UpdateHoop({Key key, this.bleCharacteristic}) : super(key: key);

  @override
  State<StatefulWidget> createState() {
    //  device.discoverServices();

    //  _asyncAction();
    return new UploadSequenceState();
  }
}

class UploadSequenceState extends State<UploadSequence> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController patternnameController = TextEditingController();

  final alphanumericspace = RegExp(r'^[a-zA-Z0-9 ]+$');

  String? patternname;
  File? _image;
  bool okfile = false;

  Future getSequence() async {
    var image;

    // image= await ImagePicker.pickImage(source: ImageSource.gallery);

    //  FileType _pickingType;
    //  String filePath;

    FilePickerResult? result =
        await FilePicker.platform.pickFiles(type: FileType.any);

    if (result != null && result.files.single.path != null) {
      File file = File(result.files.single.path!);

      //  filePath =
      //    await FilePicker.platform.pickFiles(type: FileType.any, fileExtension: "txt");

      String filename = file.path;
      print("Uploading $filename");

      image = new File(filename);

      Uint8List bytes = Uint8List(0);
      await image.readAsBytes().then((value) {
        bytes = Uint8List.fromList(value);
        print('reading of bytes is completed');
      }).catchError((onError) {
        print('Exception Error while reading path:' + onError.toString());
      });
      print("file size is");
      print(bytes.length);

      for (int f = 0; f < bytes.length; f++) {
        int i = bytes.elementAt(f);

        // print ("Byte at $f is $i");

      }

      setState(() {
        _image = image;
      });
    } else {
      // User canceled the picker
    }
  }

  Future copyfile(BuildContext context) async {
/* showDialog(
                                  context: context,
                                  builder: (BuildContext context) {
                                    // return object of type Dialog
                                    return AlertDialog(
                                      title: new Text("Info"),
                                      content: new Text("Starting to copy file"),
                                      actions: <Widget>[
                                        // usually buttons at the bottom of the dialog
                                        new FlatButton(
                                          child: new Text("OK"),  // 2.7
                                          onPressed: () {
                                            print("Pressed ok");
                                            Navigator.of(context).pop();
                                          //  return false;
                                          },
                                        ),
                                      ],
                                    );
                                },
                              );
*/

    final File? image = _image;
    if (image == null) return;
    print(image.lengthSync());

    okfile = true;

    if (image.lengthSync() > Constants.uploadLimitBytes()) { // 2.7 was 30000; ~200 KB on firmware 2.7.009+
      okfile = false;
      showDialog(
        context: context,
        builder: (BuildContext context) {
          // return object of type Dialog
          return AlertDialog(
            title: new Text("Warning"),
            content: new Text(
                "This pattern is over ${(Constants.uploadLimitBytes() / 1000).round()} KB, too big for the prop. Try a smaller one, or save it as an 8-bit BMP."),  // 2.7 limit was always 30 KB
            actions: <Widget>[
              // usually buttons at the bottom of the dialog
              new FlatButton(
                child: new Text("OK"),  // 2.7
                onPressed: () {
                  print("Pressed ok");
                  Navigator.of(context).pop();
                  return false;
                },
              ),
            ],
          );
        },
      );
      return;
    }

    List allFiles = [];

    final directory = await getApplicationDocumentsDirectory();
    String direc = directory.path;

    Directory lp =
        new Directory('$direc/' + Constants.SEQUENCE_DIRECTORY + '/');

    List contents = lp.listSync();
    for (var fileOrDir in contents) {
      if (fileOrDir is Directory) {
        //  print ("is a ");
        // print(fileOrDir.path);
        Directory lf = new Directory('$direc/' +
            Constants.SEQUENCE_DIRECTORY +
            '/' +
            p.basename(fileOrDir.path) +
            "/");
        List filesare = lf.listSync();
        for (var f in filesare) {
          if (f is File) {
            //  print (f);
            allFiles.add(p.basename(f.path));
          }
        }
      }
    }

    if (!allFiles.contains(patternnameController.text + ".seq")) {
      List patternlist = [];

      print("Creating Pattern Lists - finish");

      Directory list_dir =
          new Directory('$direc/' + Constants.SEQUENCE_DIRECTORY + '/');
      /*list_dir.list(recursive: true, followLinks: false)
              .listen((FileSystemEntity entity) {
                print(entity.path);
                File foundpattern=new File(entity.path);
                patternlist.add(foundpattern);
              });
          */
      List contents = list_dir.listSync();
      for (var fileOrDir in contents) {
        if (fileOrDir is File) {
          //   print ("is a file");
          //   print(fileOrDir);
          patternlist.add(fileOrDir);
        } else if (fileOrDir is Directory) {
          //    print ("is a ");
          //  print(fileOrDir.path);
        }
      }

      final directory = await getApplicationDocumentsDirectory();
      print(directory.path);

      direc = directory.path;

      bool doesit = await directory.exists();

      if (!doesit) {
        print("getApplicationDocumentsDirectory Does NOT exist- check");
      }

      String imgDir = direc + "/" + Constants.SEQUENCE_DIRECTORY;

      final Directory imageDir = new Directory(imgDir);

      bool image_dir_exist = await imageDir.exists();

      if (!image_dir_exist) {
        await imageDir.create(recursive: true);
      }
/*
showDialog(
                                  context: context,
                                  builder: (BuildContext context) {
                                    // return object of type Dialog
                                    return AlertDialog(
                                      title: new Text("Info"),
                                      content: new Text("Created pattern folder if not there and now copying."),
                                      actions: <Widget>[
                                        // usually buttons at the bottom of the dialog
                                        new FlatButton(
                                          child: new Text("OK"),  // 2.7
                                          onPressed: () {
                                            print("Pressed ok");
                                            Navigator.of(context).pop();
                                          //  return false;
                                          },
                                        ),
                                      ],
                                    );
                                },
                              );
*/
      directory
          .list(recursive: true, followLinks: false)
          .listen((FileSystemEntity entity) {
        print(entity.path);
      });

      String image_dir_path = imageDir.path;

      String pattern_name = patternnameController.text;

      await image.copy('$image_dir_path/$pattern_name');
/*
      showDialog(
                  context: context,
                  builder: (BuildContext context) {
                    // return object of type Dialog
                    return AlertDialog(
                      title: new Text("Info"),
                      content: new Text("Pattern added to My Patterns."),  // 2.7
                      actions: <Widget>[
                        // usually buttons at the bottom of the dialog
                        new FlatButton(
                          child: new Text("OK"),  // 2.7
                          onPressed: () {
                            print("Pressed ok");
                             Navigator.of(context).pop();
                           
                          },
                        ),
                      ],
                    );
                },
              );
*/
      Navigator.of(context).pop();
    } else {
      okfile = false;
      showDialog(
        context: context,
        builder: (BuildContext context) {
          // return object of type Dialog
          return AlertDialog(
            title: new Text("Warning"),
            content: new Text(
                "There's already a pattern with that name. Please choose a different name."),  // 2.7
            actions: <Widget>[
              // usually buttons at the bottom of the dialog
              new FlatButton(
                child: new Text("OK"),  // 2.7
                onPressed: () {
                  print("Pressed ok");
                  Navigator.of(context).pop();
                  return false;
                },
              ),
            ],
          );
        },
      );
      return;
    }
  }

  Future<bool> _UpdateHoop() async {
    await Future.delayed(Duration(milliseconds: 250));
    //send.add('b'.toString().codeUnits[0]);

    return true;
  }

  Future<bool> saveDataString(String nameKey, String data) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    return await preferences.setString(nameKey, data);
  }

  void loadDataString() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    await Future.delayed(Duration(milliseconds: 1250));
  }

  void submit(BuildContext context) {
    // First validate form.
    if (this._formKey.currentState!.validate()) {
      _formKey.currentState!.save(); // Save our form now.
      copyfile(context);
    }
  }

  void submitsave(BuildContext context) {
    // First validate form.
  }

  @override
  void initState() {
    super.initState();
    loadDataString();
  }

  final wifinamecontroller = TextEditingController();
  final pwcontroller = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: "Add a sequence",
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionCard(
                title: '1. Choose a file',
                icon: Icons.folder_open_rounded,
                subtitle:
                    'Pick a sequence file saved on your phone, e.g. one shared with you.',
                children: [
                  if (_image != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded,
                              color: AppColors.cyan),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(p.basename(_image!.path),
                                overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                    ),
                  SecondaryButton(
                    icon: Icons.upload_file_rounded,
                    label: _image == null
                        ? 'Choose file'
                        : 'Choose a different file',
                    onPressed: getSequence,
                  ),
                ],
              ),
              SectionCard(
                title: '2. Name it',
                icon: Icons.edit_outlined,
                children: [
                  TextFormField(
                      controller: patternnameController,
                      decoration: fieldDecoration(
                          hint: 'Sequence name', icon: Icons.label_outline),
                      validator: (value) {
                        value ??= "";
                        if (value.isEmpty) {
                          return 'Enter a name';
                        }
                        if (!alphanumericspace.hasMatch(value)) {
                          return 'Letters, numbers and spaces only';
                        }
                        return null;
                      },
                      onSaved: (String? value) {
                        patternname = value ?? "";
                      }),
                ],
              ),
              PrimaryButton(
                icon: Icons.playlist_add_rounded,
                label: 'Add to my sequences',
                onPressed: () {
                  if (_image == null) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Choose a file first')));
                    return;
                  }
                  submit(context);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class UploadPattern extends StatefulWidget {
  //UpdateHoop({Key key, this.bleCharacteristic}) : super(key: key);
  UploadPattern(this.bleCharacteristic);

  final BluetoothCharacteristic? bleCharacteristic;

  @override
  State<StatefulWidget> createState() {
    //  device.discoverServices();

    //  _asyncAction();
    return new UploadPatternState(this.bleCharacteristic);
  }
}

class UploadPatternState extends State<UploadPattern> {
  BluetoothCharacteristic? bleCharacteristic;

  UploadPatternState(this.bleCharacteristic);

  final _formKey = GlobalKey<FormState>();
  final TextEditingController patternnameController = TextEditingController();

  final alphanumericspace = RegExp(r'^[a-zA-Z0-9 ]+$');

  String? patternname;
  File? _image;
  bool okfile = false;

  Future getImage(bool camera) async {
    var image;
    if (camera) {
      final XFile? shot =
          await ImagePicker().pickImage(source: ImageSource.camera);
      image = shot == null ? null : File(shot.path);
    } else {
      // image= await ImagePicker.pickImage(source: ImageSource.gallery);


      // filePath = await FilePicker.getFilePath(
      //     type: FileType.image, fileExtension: ".bmp");

      FilePickerResult? result =
          await FilePicker.platform.pickFiles(type: FileType.image);

      if (result != null && result.files.single.path != null) {
        File file = File(result.files.single.path!);

        //  filePath =
        //    await FilePicker.platform.pickFiles(type: FileType.any, fileExtension: "txt");

        String filename = file.path;
        print("Uploading $filename");

        image = new File(filename);

        Uint8List bytes = Uint8List(0);
        await image.readAsBytes().then((value) {
          bytes = Uint8List.fromList(value);
          print('reading of bytes is completed');
        }).catchError((onError) {
          print('Exception Error while reading path:' + onError.toString());
        });
        print("file size is");
        print(bytes.length);

        for (int f = 0; f < bytes.length; f++) {
          int i = bytes.elementAt(f);

          // print ("Byte at $f is $i");

        }
      }
    }

    setState(() {
      _image = image;
    });
  }

  /// 2.7 Dragon only. Pattern files for the dragon are stored a quarter turn round
  /// (the prop turns them back), so an ordinary picture has to be turned first.
  /// The app can't tell which it is, so it asks. Gives back the turned picture
  /// as a BMP; 'asis' to copy the file unchanged; null if cancelled or unreadable.
  Future<Object?> _dragonTurn(File image) async { // 2.7
    if (Constants.prop_type.replaceAll('\u0000', '').trim() != 'd') return 'asis'; // 2.7
    final Uint8List bytes = await image.readAsBytes(); // 2.7
    if (dragonAnimFrameCount(bytes) != null) return 'asis'; // 2.7 a dragon animation file: already made for it
    if (!mounted) return null; // 2.7
    final String? kind = await showDialog<String>( // 2.7
      context: context, // 2.7
      builder: (BuildContext c) => AlertDialog( // 2.7
        title: const Text('What kind of picture is it?'), // 2.7
        content: const Text( // 2.7
            'Ordinary picture: it looks the right way up on your phone. It will be turned to suit the dragon.\n\n' // 2.7
            'Made for the dragon: it was saved, shared or backed up from this app. It is added as it is.'), // 2.7
        actions: [ // 2.7
          TextButton( // 2.7
              onPressed: () => Navigator.of(c).pop(), // 2.7
              child: const Text('Cancel')), // 2.7
          TextButton( // 2.7
              onPressed: () => Navigator.of(c).pop('asis'), // 2.7
              child: const Text('Made for the dragon')), // 2.7
          TextButton( // 2.7
              onPressed: () => Navigator.of(c).pop('turn'), // 2.7
              child: const Text('Ordinary picture')), // 2.7
        ], // 2.7
      ), // 2.7
    ); // 2.7
    if (kind != 'turn') return kind; // 2.7 'asis' or null
    final pic = await decodePicture(bytes); // 2.7
    if (pic == null) { // 2.7
      if (mounted) { // 2.7
        ScaffoldMessenger.of(context).showSnackBar( // 2.7
            const SnackBar(content: Text('Could not read that picture.'))); // 2.7
      } // 2.7
      return null; // 2.7
    } // 2.7
    // 2.7 Same size, pixel for pixel, unless it is bigger than 480: then shrunk
    // (the dragon only shows 71 x 71). The editor's file layout does the turn.
    final int big = pic.w > pic.h ? pic.w : pic.h; // 2.7
    final double s = big > 480 ? 480 / big : 1; // 2.7
    final int w = (pic.w * s).round().clamp(1, 480).toInt(); // 2.7
    final int h = (pic.h * s).round().clamp(1, 480).toInt(); // 2.7
    return encodePatternBmp(gridFromCrop(pic, h, w, 0, 0, 1, 1)); // 2.7
  } // 2.7

  Future copyfile(BuildContext context) async {
/* showDialog(
                                  context: context,
                                  builder: (BuildContext context) {
                                    // return object of type Dialog
                                    return AlertDialog(
                                      title: new Text("Info"),
                                      content: new Text("Starting to copy file"),
                                      actions: <Widget>[
                                        // usually buttons at the bottom of the dialog
                                        new FlatButton(
                                          child: new Text("OK"),  // 2.7
                                          onPressed: () {
                                            print("Pressed ok");
                                            Navigator.of(context).pop();
                                          //  return false;
                                          },
                                        ),
                                      ],
                                    );
                                },
                              );
*/

    final File? image = _image;
    if (image == null) return;
    print(image.lengthSync());

    okfile = true;

    if (image.lengthSync() > Constants.uploadLimitBytes()) { // 2.7 was 30000; ~200 KB on firmware 2.7.009+
      okfile = false;
      showDialog(
        context: context,
        builder: (BuildContext context) {
          // return object of type Dialog
          return AlertDialog(
            title: new Text("Warning"),
            content: new Text(
                "This pattern is over ${(Constants.uploadLimitBytes() / 1000).round()} KB, too big for the prop. Try a smaller one, or save it as an 8-bit BMP."),  // 2.7 limit was always 30 KB
            actions: <Widget>[
              // usually buttons at the bottom of the dialog
              new FlatButton(
                child: new Text("OK"),  // 2.7
                onPressed: () {
                  print("Pressed ok");
                  Navigator.of(context).pop();
                  return false;
                },
              ),
            ],
          );
        },
      );
      return;
    }

    List allFiles = [];

    final directory = await getApplicationDocumentsDirectory();
    String direc = directory.path;

    Directory lp = new Directory('$direc/' + Constants.PATTERN_DIRECTORY + '/');

    List contents = lp.listSync();
    for (var fileOrDir in contents) {
      if (fileOrDir is Directory) {
        //  print ("is a ");
        // print(fileOrDir.path);
        Directory lf = new Directory('$direc/' +
            Constants.PATTERN_DIRECTORY +
            '/' +
            p.basename(fileOrDir.path) +
            "/");
        List filesare = lf.listSync();
        for (var f in filesare) {
          if (f is File) {
            //  print (f);
            allFiles.add(p.basename(f.path));
          }
        }
      }
    }

    if (!allFiles.contains(patternnameController.text + ".bmp")) {
      final Object? turned = await _dragonTurn(image); // 2.7 dragon: ordinary picture, or made for it?
      if (turned == null) { // 2.7 cancelled: nothing added
        okfile = false; // 2.7
        return; // 2.7
      } // 2.7
      List patternlist = [];

      print("Creating Pattern Lists - finish");

      Directory list_dir =
          new Directory('$direc/' + Constants.PATTERN_DIRECTORY + '/');
      /*list_dir.list(recursive: true, followLinks: false)
              .listen((FileSystemEntity entity) {
                print(entity.path);
                File foundpattern=new File(entity.path);
                patternlist.add(foundpattern);
              });
          */
      List contents = list_dir.listSync();
      for (var fileOrDir in contents) {
        if (fileOrDir is File) {
          //   print ("is a file");
          //   print(fileOrDir);
          patternlist.add(fileOrDir);
        } else if (fileOrDir is Directory) {
          //    print ("is a ");
          //  print(fileOrDir.path);
        }
      }

      final directory = await getApplicationDocumentsDirectory();
      print(directory.path);

      direc = directory.path;

      bool doesit = await directory.exists();

      if (!doesit) {
        print("getApplicationDocumentsDirectory Does NOT exist- check");
      }

      String imgDir = direc +
          "/" +
          Constants.PATTERN_DIRECTORY +
          "/" +
          Constants.MY_PATTERNS;

      final Directory imageDir = new Directory(imgDir);

      bool image_dir_exist = await imageDir.exists();

      if (!image_dir_exist) {
        await imageDir.create(recursive: true);
      }
/*
showDialog(
                                  context: context,
                                  builder: (BuildContext context) {
                                    // return object of type Dialog
                                    return AlertDialog(
                                      title: new Text("Info"),
                                      content: new Text("Created pattern folder if not there and now copying."),
                                      actions: <Widget>[
                                        // usually buttons at the bottom of the dialog
                                        new FlatButton(
                                          child: new Text("OK"),  // 2.7
                                          onPressed: () {
                                            print("Pressed ok");
                                            Navigator.of(context).pop();
                                          //  return false;
                                          },
                                        ),
                                      ],
                                    );
                                },
                              );
*/
      directory
          .list(recursive: true, followLinks: false)
          .listen((FileSystemEntity entity) {
        print(entity.path);
      });

      String image_dir_path = imageDir.path;

      String pattern_name = patternnameController.text;

      if (turned is Uint8List) { // 2.7 turned for the dragon
        await File('$image_dir_path/$pattern_name.bmp').writeAsBytes(turned, flush: true); // 2.7
      } else { // 2.7
      await image.copy('$image_dir_path/$pattern_name.bmp');
      } // 2.7
/*
      showDialog(
                  context: context,
                  builder: (BuildContext context) {
                    // return object of type Dialog
                    return AlertDialog(
                      title: new Text("Info"),
                      content: new Text("Pattern added to My Patterns."),  // 2.7
                      actions: <Widget>[
                        // usually buttons at the bottom of the dialog
                        new FlatButton(
                          child: new Text("OK"),  // 2.7
                          onPressed: () {
                            print("Pressed ok");
                             Navigator.of(context).pop();
                           
                          },
                        ),
                      ],
                    );
                },
              );
*/
      Navigator.of(context).pop();
    } else {
      okfile = false;
      showDialog(
        context: context,
        builder: (BuildContext context) {
          // return object of type Dialog
          return AlertDialog(
            title: new Text("Warning"),
            content: new Text(
                "There's already a pattern with that name. Please choose a different name."),  // 2.7
            actions: <Widget>[
              // usually buttons at the bottom of the dialog
              new FlatButton(
                child: new Text("OK"),  // 2.7
                onPressed: () {
                  print("Pressed ok");
                  Navigator.of(context).pop();
                  return false;
                },
              ),
            ],
          );
        },
      );
      return;
    }
  }

  Future<bool> _UpdateHoop() async {
    await Future.delayed(Duration(milliseconds: 250));
    //send.add('b'.toString().codeUnits[0]);

    return true;
  }

  Future<bool> saveDataString(String nameKey, String data) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    return await preferences.setString(nameKey, data);
  }

  void loadDataString() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    await Future.delayed(Duration(milliseconds: 1250));
  }

  void submit(BuildContext context) {
    // First validate form.
    if (this._formKey.currentState!.validate()) {
      _formKey.currentState!.save(); // Save our form now.
      copyfile(context);
    }
  }

  void submitsave(BuildContext context) {
    // First validate form.
  }

  @override
  void initState() {
    super.initState();
    loadDataString();
  }

  final wifinamecontroller = TextEditingController();
  final pwcontroller = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: "Add a pattern",
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionCard(
                title: '1. Choose an image',
                icon: Icons.photo_library_outlined,
                subtitle: 'A BMP image from your phone, up to ${(Constants.uploadLimitBytes() / 1000).round()} KB.', // 2.7 was always 30 KB
                children: [
                  if (_image != null)
                    Container(
                      height: 150,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(_image!, fit: BoxFit.contain),
                      ),
                    ),
                  SecondaryButton(
                    icon: Icons.image_search_rounded,
                    label: _image == null
                        ? 'Choose image'
                        : 'Choose a different image',
                    onPressed: () => getImage(false),
                  ),
                ],
              ),
              SectionCard(
                title: '2. Name it',
                icon: Icons.edit_outlined,
                children: [
                  TextFormField(
                      controller: patternnameController,
                      decoration: fieldDecoration(
                          hint: 'Pattern name', icon: Icons.label_outline),
                      validator: (value) {
                        value ??= "";
                        if (value.isEmpty) {
                          return 'Enter a name';
                        }
                        if (!alphanumericspace.hasMatch(value)) {
                          return 'Letters, numbers and spaces only';
                        }
                        return null;
                      },
                      onSaved: (String? value) {
                        patternname = value ?? "";
                      }),
                ],
              ),
              PrimaryButton(
                icon: Icons.add_photo_alternate_outlined,
                label: 'Add to My Patterns',
                onPressed: () {
                  if (_image == null) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Choose an image first')));
                    return;
                  }
                  submit(context);
                },
              ),
              const HintText(
                  'You can then send it to your prop from the My Patterns folder.'),
            ],
          ),
        ),
      ],
    );
  }
}

class Multiprop extends StatefulWidget {
  //UpdateHoop({Key key, this.bleCharacteristic}) : super(key: key);
  Multiprop(this.bleCharacteristic);

  final BluetoothCharacteristic? bleCharacteristic;

  @override
  State<StatefulWidget> createState() {
    //  device.discoverServices();

    //  _asyncAction();
    return new MultipropState(this.bleCharacteristic);
  }
}

class MultipropState extends State<Multiprop> {
  BluetoothCharacteristic? bleCharacteristic;

  MultipropState(this.bleCharacteristic);

  String ble_name = "";
  final _formKey = GlobalKey<FormState>();
  final TextEditingController bleController = TextEditingController();
  bool multi_on = true;

  Future<bool> saveDataString(String nameKey, String data) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    return await preferences.setString(nameKey, data);
  }

  void loadDataString() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    await Future.delayed(Duration(milliseconds: 550));

    ble_name = preferences.getString("multipropname") ?? "";

    print(ble_name);

    if (preferences.getString("connect_to_prop") == "y") {
      multi_on = true;
    } else {
      multi_on = false;
    }

    bleController.text = ble_name;

    if (mounted) setState(() {});
  }

  void submit(BuildContext context) {
    // First validate form.
    if (this._formKey.currentState!.validate()) {
      _formKey.currentState!.save(); // Save our form now.
      if (multi_on) {
        saveDataString("multipropname", ble_name);
        saveDataString("runmulti", "y");
        saveDataString("connect_to_prop", "y");
        Constants.sendData(";" + ble_name, bleCharacteristic);
        //Constants.sendData(":"+"y",  bleCharacteristic);
      } else {
        saveDataString("multipropname", ble_name);
        saveDataString("runmulti", "n");
        saveDataString("connect_to_prop", "n");
        Constants.sendData(":" + ble_name, bleCharacteristic);
      }

      Navigator.of(context).pop();
    }
  }

  void _multichanged(bool? value) => setState(() => multi_on = value ?? false);

  @override
  void initState() {
    super.initState();
    loadDataString();
  }

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: "Multi-prop",
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionCard(
                title: 'Link props',
                icon: Icons.hub_outlined,
                subtitle:
                    'Props can connect to a master prop over Bluetooth and run in sync with it.',
                children: [
                  const FieldLabel('PROP TO CONNECT TO'),
                  TextFormField(
                      controller: bleController,
                      decoration: fieldDecoration(
                          hint: 'Name of the master prop',
                          icon: Icons.bluetooth_rounded),
                      validator: (value) {
                        value ??= "";
                        if (!Constants.alphanumericspace.hasMatch(value)) {
                          return 'Letters, numbers and spaces only';
                        }
                        return null;
                      },
                      onSaved: (String? value) {
                        ble_name = value ?? "";
                      }),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Connect to this prop'),
                    subtitle: const Text('Turn on for props that follow'),
                    value: multi_on,
                    onChanged: _multichanged,
                  ),
                ],
              ),
              const NoteBox(
                  'On the master prop (the one the others connect to), leave "Connect to this prop" off. If it\'s on, the connection is likely to fail.',
                  icon: Icons.warning_amber_rounded),
              PrimaryButton(
                icon: Icons.save_rounded,
                label: 'Save to prop',
                onPressed: () => submit(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Where a prop software update has got to.
enum _UpdateStage { idle, waiting, downloading, finishing, done, failed, noReply } // 2.7 added finishing
