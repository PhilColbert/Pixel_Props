import 'package:flutter/material.dart';
import 'package:PixelProps/app_theme.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:path/path.dart' as p;
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/constants.dart' as Constants;
import 'dart:io';
import 'dart:convert';

class PlayerDisplay extends StatefulWidget {
  PlayerDisplay(List this.sequenceList, this.current_sequence_filename,
      this.bleCharacteristic);

  final List sequenceList;
  final String current_sequence_filename;
  final BluetoothCharacteristic? bleCharacteristic;

  @override
  _PlayerDisplay createState() => _PlayerDisplay(
      sequenceList, current_sequence_filename, bleCharacteristic);
}

class _PlayerDisplay extends State<PlayerDisplay> {
  _PlayerDisplay(this.sequenceList, this.current_sequence_filename,
      this.bleCharacteristic);
  List sequenceList;
  String current_sequence_filename;
  BluetoothCharacteristic? bleCharacteristic;
  String? powerV;
  String? powerP;

  String? pattern_name;
  bool runloop = true;

  Future<void> updatePatternTimer() async {
    String? p = "";

    do {
      p = await Constants.loadDataString("pattern_name");

      if (p != pattern_name) {
        print("updating pattern name " + (p ?? ""));

        await Future.delayed(Duration(milliseconds: Constants.sequenceupdate));

        if (runloop && mounted) {
          setState(() {
            pattern_name = p;
          });
          pattern_name = p;
        }
      }
    } while (runloop);
  }

  Future<void> updateSequenceList() async {
    //await Future.delayed(Duration(milliseconds: Constants.sequenceupdate));
    print("updating sequence pattern_name");

    pattern_name = await Constants.loadDataString("pattern_name");

    /*  File seq=File(Constants.myApplicationDocumentsDirectory+"/"+Constants.SEQUENCE_DIRECTORY+"/"+current_sequence_filename);

   //  File seq=File(current_sequence_filename);
      var sl1= json.decode(seq.readAsStringSync());

      print (sl1.runtimeType);
      print (sl1);


      sequenceList=[];

      for (int i=0;i<sl1.length;i++)
      {
      sequenceList.add(sl1[i]);
      }

*/

    updatePatternTimer();

    if (mounted) setState(() {});
  }

  BoxDecoration myBoxDecoration() {
    return BoxDecoration(
      border: Border.all(),
    );
  }

  @override
  void initState() {
    super.initState();

    updateSequenceList();
  }

  @override
  void dispose() {
    // Additional disposal code
    runloop = false;
    print("Stopping player loop");
    super.dispose();
  }

  String _label(dynamic raw) {
    String n = raw.toString();
    if (n.startsWith("!")) n = n.substring(1);
    // Built-in patterns are stored as "!05name": drop the 2-digit prefix.
    if (n.length > 2 && int.tryParse(n.substring(0, 2)) != null) {
      n = n.substring(2);
    }
    return n.replaceAll("_", " ");
  }

  Widget _thumb(dynamic path, double w, double h) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Image.file(
        File(Constants.myApplicationDocumentsDirectory +
            "/" +
            Constants.PATTERN_DIRECTORY +
            "/" +
            path.toString()),
        width: w,
        height: h,
        fit: BoxFit.cover,
        errorBuilder: (c, e, st) => SizedBox(
            width: w,
            height: h,
            child: const Icon(Icons.image_not_supported_outlined,
                color: AppColors.mutedText, size: 18)),
      ),
    );
  }

  Widget _chip(IconData icon, String text) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: AppColors.mutedText),
        const SizedBox(width: 4),
        Text(text,
            style: const TextStyle(fontSize: 12, color: AppColors.text)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (pattern_name == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(
                width: 36, height: 36, child: CircularProgressIndicator()),
            const SizedBox(height: 18),
            Text("Waiting for the prop",
                style: heading(size: 18, colour: AppColors.text)),
            const SizedBox(height: 6),
            const Text("The prop will report which pattern is playing.",
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.mutedText)),
          ]),
        ),
      );
    }

    int current = 0;
    for (int i = 0; i < sequenceList.length; i++) {
      if (sequenceList.elementAt(i)[0] == pattern_name) current = i;
    }
    final now = sequenceList.isEmpty ? null : sequenceList.elementAt(current);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Now playing.
        if (now != null)
          Card(
            margin: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: AppColors.cyan),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                _thumb(now[1], 72, 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('NOW PLAYING',
                          style: TextStyle(
                              color: AppColors.cyan,
                              fontSize: 11,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(_label(now[0]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: heading(size: 17, colour: AppColors.text)),
                      const SizedBox(height: 6),
                      Row(children: [
                        _chip(Icons.timer_outlined, Constants.seqTimeText(now[2], "s")),
                        _chip(Icons.brightness_6_outlined, "${now[3]}"),
                        _chip(Icons.speed_rounded, "${now[4]}"),
                      ]),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 8, 18, 6),
          child: Text('PLAY LIST · TAP A PATTERN TO JUMP TO IT',
              style: TextStyle(
                  color: AppColors.mutedText,
                  fontSize: 11.5,
                  letterSpacing: 0.6,
                  fontWeight: FontWeight.w500)),
        ),
        // The play list fills whatever space is left, so nothing overflows.
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 16),
            itemCount: sequenceList.length,
            itemBuilder: (context, i) {
              final row = sequenceList.elementAt(i);
              final bool playing = i == current;
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Material(
                  color: playing ? AppColors.cyanDim : AppColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(
                        color: playing ? AppColors.cyan : AppColors.border),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () =>
                        Constants.sendData("x" + i.toString(), bleCharacteristic),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 7),
                      child: Row(children: [
                        SizedBox(
                          width: 26,
                          child: playing
                              ? const Icon(Icons.play_arrow_rounded,
                                  color: AppColors.cyan, size: 20)
                              : Text("${i + 1}",
                                  style: const TextStyle(
                                      color: AppColors.mutedText,
                                      fontSize: 12)),
                        ),
                        _thumb(row[1], 44, 28),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(_label(row[0]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 14,
                                  color: playing
                                      ? AppColors.cyan
                                      : AppColors.text,
                                  fontWeight: playing
                                      ? FontWeight.w600
                                      : FontWeight.w400)),
                        ),
                        Text("${Constants.seqTimeText(row[2], "s")} · ${row[3]} · ${row[4]}",
                            style: const TextStyle(
                                color: AppColors.mutedText, fontSize: 12)),
                      ]),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class SequencePlayer extends StatefulWidget {
  //UpdateHoop({Key key, this.bleCharacteristic}) : super(key: key);

  SequencePlayer(this.current_sequence_filename, this.sequenceList,
      this.bleCharacteristic);

  final String current_sequence_filename;
  final List sequenceList;
  final BluetoothCharacteristic? bleCharacteristic;

  @override
  State<StatefulWidget> createState() {
    //  device.discoverServices();

    //  _asyncAction();
    return new SequencePlayerState(this.current_sequence_filename,
        this.sequenceList, this.bleCharacteristic);
  }
}

class SequencePlayerState extends State<SequencePlayer> {
  SequencePlayerState(this.current_sequence_filename, this.sequenceList,
      this.bleCharacteristic);

  String current_sequence_filename;
  List sequenceList;
  BluetoothCharacteristic? bleCharacteristic;

  Color previous_colour = AppColors.orange;
  Color refresh_colour = AppColors.orange;
  Color pause_colour = AppColors.orange;
  Color stop_colour = AppColors.orange;
  Color play_arrow_colour = AppColors.cyan;
  Color skip_next_colour = AppColors.orange;

  String seqback = "sc";
  String seqrestart = "sr";
  String seqpause = "sp";
  String seqstop = "ss";
  String seqplay = "sa";
  String seqforward = "sf";

  String playstate = "play";

  Future<bool> sendcommand(String command) async {
    sendData(command);

    await Future.delayed(Duration(milliseconds: 500));
    if (!mounted) return false;
    setState(() {
      if (playstate == "play") {
        previous_colour = AppColors.orange;
        refresh_colour = AppColors.orange;
        pause_colour = AppColors.orange;
        stop_colour = AppColors.orange;
        play_arrow_colour = AppColors.cyan;
        skip_next_colour = AppColors.orange;
      }
      if (playstate == "pause") {
        previous_colour = AppColors.orange;
        refresh_colour = AppColors.orange;
        pause_colour = AppColors.cyan;
        stop_colour = AppColors.orange;
        play_arrow_colour = AppColors.orange;
        skip_next_colour = AppColors.orange;
      }
      if (playstate == "stop") {
        previous_colour = AppColors.orange;
        refresh_colour = AppColors.orange;
        pause_colour = AppColors.orange;
        stop_colour = AppColors.cyan;
        play_arrow_colour = AppColors.orange;
        skip_next_colour = AppColors.orange;
      }
    });
    return true;
  }

  Future<bool> sendData(String data) async {
    List<int> send = [];

    for (int f = 0; f < data.length; f++) {
      send.add(data.codeUnitAt(f));
    }

    await bleCharacteristic?.write(send);

    return true;
  }

  @override
  void initState() {
    super.initState();
  }

  /// Round transport button; [active] shows it lit (cyan).
  Widget _control(IconData icon, String tip, bool active, VoidCallback onTap,
      {bool big = false}) {
    final double size = big ? 64 : 48;
    return Tooltip(
      message: tip,
      child: Material(
        color: active
            ? AppColors.cyan
            : (big ? AppColors.orange : AppColors.surfaceRaised),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon,
                size: big ? 36 : 26,
                color: (active || big) ? AppColors.onAccent : AppColors.orange),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool playing = playstate == "play";
    return Scaffold(
      appBar: PagesAppBar(doleading: true, ptitle: "Sequence player"),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              margin: const EdgeInsets.fromLTRB(10, 10, 10, 4),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                child: Column(children: [
                  Row(children: [
                    const Icon(Icons.queue_music_rounded,
                        color: AppColors.orange, size: 26),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('SEQUENCE',
                              style: TextStyle(
                                  color: AppColors.mutedText,
                                  fontSize: 11.5,
                                  letterSpacing: 0.8,
                                  fontWeight: FontWeight.w500)),
                          Text(p.basename(current_sequence_filename),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  heading(size: 18, colour: AppColors.text)),
                        ],
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _control(Icons.skip_previous_rounded, 'Previous pattern',
                          previous_colour == AppColors.cyan, () {
                        setState(() => previous_colour = AppColors.cyan);
                        sendcommand(seqback);
                      }),
                      _control(Icons.replay_rounded, 'Restart sequence',
                          refresh_colour == AppColors.cyan, () {
                        setState(() => refresh_colour = AppColors.cyan);
                        sendcommand(seqrestart);
                      }),
                      _control(
                          playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          playing ? 'Pause' : 'Play',
                          false, () {
                        setState(() =>
                            playstate = playing ? "pause" : "play");
                        sendcommand(playing ? seqpause : seqplay);
                      }, big: true),
                      _control(Icons.stop_rounded, 'Stop',
                          playstate == "stop", () {
                        setState(() => playstate = "stop");
                        sendcommand(seqstop);
                      }),
                      _control(Icons.skip_next_rounded, 'Next pattern',
                          skip_next_colour == AppColors.cyan, () {
                        setState(() => skip_next_colour = AppColors.cyan);
                        sendcommand(seqforward);
                      }),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                      playstate == "play"
                          ? "Playing"
                          : (playstate == "pause" ? "Paused" : "Stopped"),
                      style: TextStyle(
                          color: playstate == "play"
                              ? AppColors.cyan
                              : AppColors.mutedText,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500)),
                ]),
              ),
            ),
            Expanded(
              child: PlayerDisplay(this.sequenceList,
                  this.current_sequence_filename, this.bleCharacteristic),
            ),
          ],
        ),
      ),
    );
  }
}
