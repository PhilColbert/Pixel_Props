import 'package:flutter/material.dart';
import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/ui_kit.dart';
import 'package:PixelProps/compat.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/configs.dart';
import 'package:PixelProps/sequences.dart';
import 'package:PixelProps/player.dart';
import 'package:PixelProps/image_editor.dart';
import 'package:PixelProps/pattern_bmp.dart' as pbmp show dragonBmp8; // Poi 128: send as 8-bit
import 'package:PixelProps/preview_cache.dart';
import 'package:PixelProps/pattern_backup.dart';  // 2.7
import 'package:PixelProps/diagnostics.dart';  // 2.7
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'dart:typed_data';
import 'package:PixelProps/progress_dialog.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'dart:convert';
import 'dart:math' as math; // 2.7 upload piece size
import 'package:PixelProps/constants.dart' as Constants;
import 'package:PixelProps/drag_list.dart';
import 'package:PixelProps/image_lab.dart'; // Image Lab card and page
import 'package:PixelProps/bar_slider.dart'; // 2.7 green 3D bar sliders (Settings)
import 'package:PixelProps/pattern_search.dart'; // 2.7 Patterns > Search
import 'package:PixelProps/prop_password.dart'; // 2.7 connection password
import 'package:PixelProps/pattern_card.dart'; // 2.7 the card for one pattern
import 'package:PixelProps/pattern_rename.dart'; // 2.7 rename in My Patterns
import 'package:PixelProps/live_motion.dart'; // 2.7 Live Motion card and page (Custom)
import 'package:PixelProps/pixel_jam.dart'; // 2.7 Pixel Jam card and page (Custom)
import 'package:PixelProps/fire_dragon.dart'; // 2.7 Fire Dragon card and page (Custom, dragon only)
import 'package:PixelProps/advanced_sequences.dart'; // 2.7 Advanced sequences page (Sequences)
import 'package:PixelProps/voice.dart'; // 2.7 Voice: speak and listen (Settings > Voice)
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:http_parser/http_parser.dart';
import 'package:intl/intl.dart';
import 'package:back_button_interceptor/back_button_interceptor.dart';

class Pages extends StatefulWidget {
  Pages({Key? key, this.device, required this.connect, this.ready}) : super(key: key); // 2.7 ready

  final BluetoothDevice? device;
  final bool connect;
  final Future<void>? ready; // 2.7 finishes when any old connection has been dropped and the new one started

  /// add connnection to char here and hten load page.
// make sure its loaded before page ?

  @override
  State<StatefulWidget> createState() {
    //  device.discoverServices();

    //  _asyncAction();
    return new _PagesState(this.device, this.connect);
  }
}

class _PagesState extends State<Pages> {
  _PagesState(this.device, this.connect);

  var _result;
  bool connect;
  bool found_patterns = false;
  bool found_folders = false;
  bool found_sequences = false;
  bool display_sequence = false;
  String current_sequence_filename = "";
  var current_sequence_json;
  BluetoothDevice? device;
  BluetoothCharacteristic? bleCharacteristic;
  BluetoothCharacteristic? bleCharacteristicRX;
  StreamSubscription<List<int>>? _rxSubscription;

  // Watching the Bluetooth link to the prop.
  StreamSubscription<BluetoothConnectionState>? _connSub;
  bool _propConnected = false;

  // 2.7 A prop with a password answers "pass needed" until it gets the right one.
  PropPasswordGate? _passwordGate; // 2.7
  PropPasswordGate _newPasswordGate(BluetoothDevice dev) => PropPasswordGate( // 2.7
        propId: dev.remoteId.str, // 2.7
        send: (text) async => await bleCharacteristic?.write(text.codeUnits), // 2.7
        ask: (wrong) async => mounted // 2.7
            ? await askPropPassword(context, // 2.7
                propName: dev.platformName.isNotEmpty ? dev.platformName : 'This prop', // 2.7
                wrong: wrong) // 2.7
            : null, // 2.7
        onOpen: () { // 2.7 unlocked: ask for the prop's details again
          bleCharacteristic?.write([0x71, 0x70]).catchError((e) { // 2.7 'qp'
            print("Couldn't ask for prop details: $e"); // 2.7
          }); // 2.7
        }, // 2.7
        onCancel: () { // 2.7
          if (!mounted) return; // 2.7
          if (_result == null) { // 2.7 still connecting: the same as "Cancel and try again"
            Navigator.of(context).pop(); // 2.7
          } else { // 2.7 after a reconnect: shows "Prop disconnected" with its Reconnect button
            dev.disconnect().catchError((e) => print("Couldn't disconnect: $e")); // 2.7
          } // 2.7
        }, // 2.7
      ); // 2.7

  // First-time setup: a prop whose name, LED count and type are all still
  // the firmware's defaults hasn't been set up, so offer the Prop setup page
  // once per connect. If any of them has been changed, carry on as normal.
  bool _needsSetup = false; // name and LED count are both defaults
  bool _setupOffered = false;
  bool _defaultName = false;
  bool _disconnectDialogOpen = false;
  bool _reconnecting = false;
  late Directory list_dir;
  int drive_space = 0;
  String chipid = "";
  bool patternSwitch = true;
  List patternlist = [];
  List folderlist = [];
  List sequencelist = [];
  List<String> patterns_on_hoop = [];
  String currentPatternDirectory = "";
  String myApplicationDocumentsDirectory = "";
  DragAndDropList? sequenceddl;
  late File currentSeqFile;
  bool failed_to_boot = false;
  bool leds_on = true;
  var prop_power;
  bool no_pattern_directory = true;
  List<String> _propListIncoming = []; // 2.7 pattern names arriving from the prop
  int _propListExpected = -1; // 2.7 how many the prop said it would send

  String _timev = "10";
  String _bright = "5";
  String _speedAll = "100%"; // "Speed" button: speed for every pattern
  //private
  late ScrollController _controller;
  double _rowlistposition = 0;
  String sequenceJson = "";

  Color currentColor = Colors.amber;

  void changeColor(Color color) => setState(() => currentColor = color);

  List<dynamic> sequenceRow = [];
  List<List> sequence = [];
  List brightness = [];
  List timeDB = [];
  List pattern_speed = [];
  List brightnessvalues = [];
  List sequencerowDisplay = [];
  List textFieldsTime = [];
  List tFieldTime = [];
  List<TextEditingController> timeControllerList = [];
  String? dbval;

//      final _formKey = GlobalKey<FormState>();
  static GlobalKey<FormState> _formKey = new GlobalKey<FormState>();

  int _currentIndex = 0;

  final TextEditingController myController = TextEditingController();

  double _sliderValue = 5.0;
  // 2.7 the brightness slider's level, for new patterns in a sequence (was always 5)
  String get _sliderLevel => math.min(_sliderValue.toInt(), Constants.maxBrightness()).toString(); // 2.7
  String _lastPattern = ""; // 2.7 Voice: the last pattern played (next / previous / speed)
  double _speedValue = 20.0;

  void _scrollListener() {
    _rowlistposition = _controller.offset;

    print(_controller.offset);

    if (_controller.offset >= _controller.position.maxScrollExtent &&
        !_controller.position.outOfRange) {
      print("reach the bottom");
    }

    if (_controller.offset <= _controller.position.minScrollExtent &&
        !_controller.position.outOfRange) {
      print("reach the top");
    }
  }

  void onTabTapped(int index) {
    setState(() {
      _currentIndex = index;
      print(_currentIndex);
      // found_sequences=false;
      display_sequence = false;
    });
  }

  Future<String?> loadDataString(String nameKey) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    await Future.delayed(Duration(milliseconds: 500));

    return preferences.getString(nameKey);
  }

  Future<bool> saveDataString(String nameKey, String data) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    return await preferences.setString(nameKey, data);
  }

  Future<int?> loadDataInt(String nameKey) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    await Future.delayed(Duration(milliseconds: 1250));
    return preferences.getInt(nameKey);
  }

  Future<bool> saveDataInt(String nameKey, int data) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    return await preferences.setInt(nameKey, data);
  }

  Future<List<String>> loadStringList(String nameKey) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    await Future.delayed(Duration(milliseconds: 250));

    return preferences.getStringList(nameKey) ?? <String>[];
  }

  Future<bool> saveStringList(String nameKey, List<String> data) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    return await preferences.setStringList(nameKey, data);
  }

  void _errorwaitingBLEChars(var e) {
    print("_errorwaitingBLEChars");
  }

  Future<bool> _waitingBLEChars() async {
    //  while(true)
    // {
    print("setting notify value>>>>>>>>>>>>>>>>>>>>>>>");
    final BluetoothCharacteristic? rx = bleCharacteristicRX;
    if (rx == null) {
      _errorwaitingBLEChars("RX characteristic not found");
      return false;
    }
    try {
      await rx.setNotifyValue(true).timeout(new Duration(seconds: 1),
          onTimeout: () {
        print("<<<<<<<<<<<<<<<<RsetNotifyValue timeout->>>>>>>>>>>>>>");
        return false;
      });
    } catch (e) {
      _errorwaitingBLEChars(e);
      return false;
    }

    //await bleCharacteristicRX.setNotifyValue(true);
    print("setting  value listen>>>>>>>>>>>>>>>>>>>>>>");
    _rxSubscription?.cancel();
    if (device != null) _passwordGate = _newPasswordGate(device!); // 2.7 a new connection starts locked
    _rxSubscription = rx.onValueReceived.listen((value) {
      { // 2.7 Live Motion angles, 25 a second: only its page uses them, not the log
        final String angle = String.fromCharCodes(value); // 2.7
        if (isLiveAngleLine(angle)) { // 2.7
          Constants.propMessages.add(angle); // 2.7
          return; // 2.7
        } // 2.7
      } // 2.7
      print(new String.fromCharCodes(value));
      String vString = String.fromCharCodes(value);
      Constants.addPropLog(vString.replaceAll('\u0000', '').trimRight()); // every line, for the Diagnostics terminal
      Constants.propMessages.add(vString);
      { // 2.7 firmware build, from the reply to j?: "version 2.7.007"
        final m = RegExp(r'version\s+(\d+\.\d+\.\d+)') // 2.7 anywhere in the packet, extra text ignored
            .firstMatch(vString.replaceAll('\u0000', ''));
        final int topBefore = Constants.maxBrightness(); // 2.7
        if (m != null) Constants.propFirmware = m.group(1); // 2.7 e.g. "2.7.009"
        if (mounted && topBefore != Constants.maxBrightness()) setState(() {}); // 2.7 redraw the Brightness slider as 1 to 7
      } // 2.7
      { // 2.7 dragon: unlit centre and full width
        final size = Constants.parseDragonSize(vString.replaceAll('\u0000', '').trim()); // 2.7 "size 372,4500"
        if (size != null) Constants.dragonSizeMm = size; // 2.7
      } // 2.7
      { // 2.7 gyro or slider: decides whether the Sequence page shows Speed
        final String s = vString.replaceAll('\u0000', '').trim(); // 2.7
        if (s == 'using gyro' || s == 'using slider' || s == 'gyro on, no reply') { // 2.7
          final bool before = Constants.dragonOnGyro(); // 2.7
          Constants.propSpinFrom = s == 'using slider' ? 'slider' : 'gyro'; // 2.7
          if (s == 'gyro on, no reply') Constants.propGyroMissing = true; // 2.7
          if (mounted && before != Constants.dragonOnGyro()) setState(() {}); // 2.7
        } // 2.7
      } // 2.7
      if (_passwordGate?.handle(vString) ?? false) return; // 2.7 connection password
      if (isDiagnosticsLine(vString)) return; // 2.7 gyro readings and their replies: only the Diagnostics page uses them
      if (vString.replaceAll('\u0000', '').trimLeft().startsWith("ft ")) return; // Image Lab replies: only the Image Lab page uses them
      if (vString.replaceAll('\u0000', '').trimLeft().startsWith("fd ")) return; // 2.7 Fire Dragon replies: only its page uses them
      if (vString.replaceAll('\u0000', '').trimLeft().startsWith("live ")) return; // 2.7 Live Motion replies: only its page uses them
      if (vString.replaceAll('\u0000', '').trimLeft().startsWith("jam ")) return; // 2.7 Pixel Jam replies: only its page uses them
      String vMa, vMi;

      if (vString.startsWith("@")) {
        print("Change pattern");
        if (vString.indexOf("]") < 1) {
          print("****************** MTU FAILURE - waiting for next pattern");
        } else {
          print(vString);
          var decoded;
          decoded = json.decode(vString.substring(1));
          print("pat name");
          print(decoded[0]);
          saveDataString("pattern_name", decoded[0]);
        }
      }

      if (vString.startsWith("{-h")) {
        saveDataString("hoop_name", vString.substring(3));
        Constants.propUploadLimit = null; // a new prop-info reply: forget the last prop's limit  // 2.7
        _defaultName =
            vString.substring(3).trim() == Constants.DEFAULT_PROP_NAME;
      }

      if (vString.startsWith("{-b")) {
        saveDataString("brightness", vString.substring(3));
        Constants.brightness =
            _sliderValue = double.parse(vString.substring(3));
        if (_sliderValue > 7) { // 2.7 was 5; the slider itself stops at the prop's top level
          _sliderValue = 7.0; // 2.7
        }
        Constants.brightness = double.parse(vString.substring(3));
      }

      if (vString.startsWith("{-u")) { // the prop's biggest upload in bytes  // 2.7
        Constants.propUploadLimit = int.tryParse(vString.substring(3).trim());  // 2.7
      }  // 2.7
      if (vString.startsWith("{-n")) {
        Constants.offlineLeds = null; // a real prop: use its own LED count
        Constants.imageLabSupported = null; // check this prop's firmware afresh
        Constants.propFirmware = null; // 2.7 asked again with j? (see {-i)
        Constants.dragonSizeMm = null; // 2.7 asked by the same j?
        Constants.propSpinFrom = null; // 2.7 asked by the same j?
        Constants.propGyroMissing = false; // 2.7
        saveDataString("number_leds", vString.substring(3));
        _needsSetup = _defaultName &&
            vString.substring(3).trim() == Constants.DEFAULT_NUMBER_LEDS;
      }

      if (vString.startsWith("{-v")) {
        saveDataString("versionMajor", vString.substring(3));
        Constants.propvMa = vString.substring(3);

        /*     if (vMa!=Constants.VERSIONMAJOR.toString())
          {
                showDialog(
                                  context: context,
                                  builder: (BuildContext context) {
                                    // return object of type Dialog
                                    return AlertDialog(
                                      title: new Text("Warning"),
                                      content: new Text("The app and the prop are on different software versions. Update the prop so they match."),  // 2.7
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
          }*/
      }

      if (vString.startsWith("{-m")) {
        saveDataString("versionMinor", vString.substring(3));
        Constants.propvMi = vString.substring(3);

        if (Constants.propvMi != Constants.VERSIONMINOR.toString() ||
            Constants.propvMa != Constants.VERSIONMAJOR.toString()) {
          showDialog(
            context: context,
            builder: (BuildContext context) {
              // return object of type Dialog
              return AlertDialog(
                title: new Text("Warning"),
                //        content: new Text("The app and the prop are on different software versions. Update the prop so they match."), // \nApp version:" + Constants.VERSIONMAJOR.toString()+  // 2.7
                //        "." + Constants.VERSIONMINOR.toString() + "\nHoop Version:" + vMa + "." + vMi),
                content: Text(
                    'App and Prop software versions different - please update .\n\nApp version: ${Constants.VERSIONMAJOR.toString()}.${Constants.VERSIONMINOR.toString()}\n\nProp Version ${Constants.propvMa}.${Constants.propvMi}'),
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
        }
      }

      if (vString.startsWith("{-s")) {
        drive_space = int.tryParse(vString.substring(3)) ?? 0;

        saveDataInt("spaceleft", drive_space);
      }
      if (vString.startsWith("{-d")) { // 2.7 the prop's storage size
        final int t = int.tryParse(vString.substring(3).trim()) ?? 0; // 2.7
        if (t > 0) Constants.propFileSystem = t; // 2.7
      } // 2.7
      if (vString.startsWith("{-f")) { // 2.7 number of patterns stored
        Constants.propPatternCount = int.tryParse(vString.substring(3).trim()) ?? -1; // 2.7
      } // 2.7
      if (vString.startsWith("{-x")) { // 2.7 prop full: the pattern was not saved
        final int limit = int.tryParse(vString.substring(3).trim()) ?? Constants.MAX_PROP_PATTERNS; // 2.7
        Constants.propPatternCount = limit; // 2.7
        if (mounted) { // 2.7
          ScaffoldMessenger.of(context).showSnackBar(SnackBar( // 2.7
              content: Text("The prop is full ($limit patterns) - that pattern was not saved. Delete some and try again."))); // 2.7
        } // 2.7
      } // 2.7
      if (vString.startsWith("{-l")) { // 2.7 the prop's real pattern list starts
        _propListExpected = int.tryParse(vString.substring(3).trim()) ?? -1; // 2.7
        _propListIncoming = []; // 2.7
      } // 2.7
      if (vString.startsWith("{-w")) { // 2.7 some names, each starting with /
        _propListIncoming.addAll(vString.substring(3).split("/").where((s) => s.isNotEmpty)); // 2.7
      } // 2.7
      if (vString.startsWith("{-e")) { // 2.7 list finished
        _usePropList(int.tryParse(vString.substring(3).trim()) ?? -1); // 2.7
      } // 2.7
      if (vString.startsWith("{-i")) {
        chipid = vString.substring(3);
        saveDataString("chipid", vString.substring(3));
        no_pattern_directory = false;
        Future.delayed(const Duration(seconds: 1), () { // 2.7 firmware build (j? replies "version 2.7.007")
          if (mounted && connect) {
            bleCharacteristic?.write('j?'.codeUnits).catchError((e) {
              print("Could not ask the prop for its version: $e");
            });
          }
        });
        Future.delayed(const Duration(seconds: 6), _maybeOfferSamples); // 2.7 first connection: offer the samples
      }
      if (vString.startsWith("{-ps")) {
        String ppS = vString.substring(4, vString.indexOf(":"));

        print("incoming ps " + vString.substring(4));

        double pp = double.tryParse(ppS) ?? 0;
        pp = pp * (1.16);

        int l = pp.toString().length;
        if (l > 4) l = 4;
        prop_power = pp.toString().substring(0, l);
        saveDataString("prop_power", prop_power.toString());
        print(">---------prop power" + prop_power.toString());
        drive_space =
            int.tryParse(vString.substring(vString.indexOf(":") + 1)) ?? 0;
        saveDataString(
            "spaceleft", vString.substring(vString.indexOf(":") + 1));
        print("prop spaceleft");
        print(vString.substring(vString.indexOf(":") + 1));
      }
      if (vString.startsWith("{-t")) {
        Constants.prop_type = vString.substring(3);
        saveDataString("prop_type", vString.substring(3));

        if (Constants.prop_type == Constants.HOOPCHAR) {
          Constants.defaultspeed = Constants.HOOP_SPEED;
        }
        if (Constants.prop_type == Constants.POI36CHAR) {
          Constants.defaultspeed = Constants.POI36_SPEED;
        }
        if (Constants.prop_type == Constants.POI72CHAR) {
          Constants.defaultspeed = Constants.POI72_SPEED;
        }
        if (Constants.prop_type == Constants.POI128CHAR) {
          Constants.defaultspeed = Constants.POI128_SPEED;
        }
        if (Constants.prop_type == Constants.SWORDCHAR) {
          Constants.defaultspeed = Constants.SWORD_SPEED;
        }

        // no_pattern_directory=false;
      }
      // Prop type comes after the name, LED count and pattern list, so all
      // the setup details have been saved by now.
      if (vString.startsWith("{-t") &&
          _needsSetup &&
          vString.substring(3).trim() == Constants.DEFAULT_PROP_TYPE &&
          !_setupOffered) {
        _setupOffered = true;
        Future.delayed(const Duration(milliseconds: 600), _offerFirstSetup);
      }
      if (vString.startsWith("{-a")) {
        Constants.multipropname = vString.substring(3);
        saveDataString("multipropname", vString.substring(3));
      }
      if (vString.startsWith("{->")) {
        Constants.connect_to_prop = "y";
        saveDataString("connect_to_prop", "y");
      }
      if (vString.startsWith("{-<")) {
        Constants.connect_to_prop = "n";
        saveDataString("connect_to_prop", "n");
      }
    });
    //  }
    return true;
  }

  Future<bool> listPatternFiles(String currentPatternDirectory) async {
    if (!found_patterns) {
      final directory = await getApplicationDocumentsDirectory();
      String direc = directory.path;

      if (currentPatternDirectory == Constants.PATTERNS_ON_HOOP) {
        list_dir =
            new Directory('$direc' + '/' + Constants.chipid_patterns_directory);
      } else {
        list_dir = new Directory('$direc' +
            '/' +
            Constants.PATTERN_DIRECTORY +
            '/$currentPatternDirectory');
      }

      patternlist = [];

      print("Creating Pattern Lists - in folder :- " + list_dir.path);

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
          if (currentPatternDirectory == Constants.PATTERNS_ON_HOOP && // 2.7 only what is on the prop
              !patterns_on_hoop.contains(p.basename(fileOrDir.path).split(".").first)) continue; // 2.7
          //     print ("is a file");
          //     print(fileOrDir);
          patternlist.add(fileOrDir);
        } else if (fileOrDir is Directory) {
          //     print ("is a ");
          //     print(fileOrDir.path);
        }
      }
    }

    setState(() {
      int pl = patternlist.length;

      print("Patterns length in function = $pl");
      found_patterns = true;
    });
    await Future.delayed(Duration(seconds: 2));
    found_patterns = false;

    return true;
  }

  Future<bool> listSequenceFiles() async {
    if (!found_sequences) {
      // This is called from build(); wait until the current frame has
      // finished before calling setState, otherwise Flutter rejects it and
      // the sequence list never appears.
      await Future.delayed(Duration.zero);
      if (!mounted || found_sequences) return true;
/*
        current_sequence_filename= await loadDataString(Constants.CURRENT_SEQUENCE);

        final directory = await getApplicationDocumentsDirectory();
        myApplicationDocumentsDirectory=directory.path;
        list_dir= new Directory('$myApplicationDocumentsDirectory'+"/"+Constants.SEQUENCE_DIRECTORY);


        currentSeqFile= new File('$myApplicationDocumentsDirectory'+"/"+Constants.SEQUENCE_DIRECTORY+"/"+current_sequence_filename);
                
        String sequenceJson=currentSeqFile.readAsStringSync();

      current_sequence_json = json.decode(sequenceJson);


      // current_sequence_json= json.decode(Constants.SAMPLE_SEQUENCE_JSON);

        sequencelist = [];

        print ("Listing Sequence Files and creating current sequence into memory>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>");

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
      //      print ("is a file");
    //        print(fileOrDir);
            sequencelist.add(fileOrDir);
          } else if (fileOrDir is Directory) {
    //        print ("is a ");
    //        print(fileOrDir.path);
          }
        }


     

      
                    var jsonData1;
               
                    List<int> currentVal=[];
         
                    
               //    TextFormField timeOn= new TextFormField(initialValue: "10",textAlign: TextAlign.center ,);

                    sequence = new  List();

                    for (int i=0;i<current_sequence_json.length;i++)
                    {
                            jsonData1=current_sequence_json[i];
                        //    brightnessvalues.add(jsonData1["brightness"]);
                            currentVal.add(i);

                        //  timeControllerList.add( new TextEditingController(text:jsonData1["time"]));
                      
                    //  tFieldTime.add(new TextField());


                     //     textFieldsTime.add(new TextFormField(
                         //   controller:timeControllerList[i],
                   //      controller:timeControllerList[i],
                    //         onChanged:(String v) {print("WTF");},
                     //       textAlign: TextAlign.center,
                            
                      //      onSaved: (String value) {print("WTF!!!!"); })
                    
                         //            );
                        



                         print("time");
print ( jsonData1["time"]);
dbval='5';
                     
                         sequenceRow = [];
                           sequenceRow.add(jsonData1["file"]);
                           sequenceRow.add(jsonData1["lfile"]);
                           sequenceRow.add(jsonData1["time"]);
                           sequenceRow.add(jsonData1["brightness"]);
                           sequence.add(sequenceRow);
 
     
                    }
*/

      setState(() {
        int pl = sequencelist.length;

        print("Sequence List files = $pl");
        found_sequences = true;
      });
      //   await Future.delayed(Duration(seconds: 2));
      //  found_sequences=false;

      return true;
    }
    return true;
  }

  void erroronblechar(var e) {
    print("ERRORRRRORORORO on BLE CHAR");
  }

  bool isNumeric(String str) {
    for (int i = 0; i < str.length; i++) {
      if (str.substring(0, 1) == "1" ||
          str.substring(0, 1) == "2" ||
          str.substring(0, 1) == "3" ||
          str.substring(0, 1) == "4" ||
          str.substring(0, 1) == "5" ||
          str.substring(0, 1) == "6" ||
          str.substring(0, 1) == "7" ||
          str.substring(0, 1) == "8" ||
          str.substring(0, 1) == "9" ||
          str.substring(0, 1) == "0") {
      } else {
        return false;
      }
    }
    return true;
  }

  Future<bool> ListPatternDirectories() async {
    if (!found_folders) {
      final directory = await getApplicationDocumentsDirectory();
      String direc = directory.path;
      list_dir =
          new Directory('$direc' + '/' + Constants.PATTERN_DIRECTORY + '/');

      folderlist = [];

      print("Creating Pattern Lists - finish");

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
          //     print ("is a file");
          //     print(fileOrDir);
          // patternlist.add(fileOrDir);
        } else if (fileOrDir is Directory &&
            p.basename(fileOrDir.path) != "sequences") {
          //      print ("is a Directory");
          // print(fileOrDir.path);
          //  print(p.basename(fileOrDir.path));
          folderlist.add(fileOrDir.path);
        }
      }
    }

    setState(() {
      int pl = folderlist.length;

      print("folderlist length in function = $pl");
      found_folders = true;
    });

    // this waits for the folder list to be created and then sets it again for next time in.
    await Future.delayed(Duration(seconds: 2));
    found_folders = false;

    return true;
  }

  Future<String> _asyncAction() async {
    // await Future.delayed(Duration(seconds: 1));

    ProgressDialog pr;
    //  pr = new ProgressDialog(context);
    pr = new ProgressDialog(context,
        type: ProgressDialogType.Download,
        isDismissible: false,
        showLogs: true);

    pr.hide().then((isHidden) {
      print(isHidden);
    });

    print(
        "Listing Sequence Files and creating current sequence into memory>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>");

    final directory = await getApplicationDocumentsDirectory();

    Constants.myApplicationDocumentsDirectory = directory.path;

    myApplicationDocumentsDirectory = directory.path;

    String? savedSequence = await loadDataString(Constants.CURRENT_SEQUENCE);

    if (savedSequence == null) {
      current_sequence_filename = Constants.SAMPLE_SEQUENCE_FILENAME;
      currentSeqFile = new File('$myApplicationDocumentsDirectory' +
          "/" +
          Constants.SEQUENCE_DIRECTORY +
          "/" +
          p.basename(current_sequence_filename));
      sequenceJson = Constants.SAMPLE_SEQUENCE_JSON;
    } else {
      current_sequence_filename = savedSequence;
      currentSeqFile = new File('$myApplicationDocumentsDirectory' +
          "/" +
          Constants.SEQUENCE_DIRECTORY +
          "/" +
          p.basename(current_sequence_filename));

      sequenceJson = currentSeqFile.existsSync()
          ? currentSeqFile.readAsStringSync()
          : Constants.SAMPLE_SEQUENCE_JSON;
    }

    list_dir = new Directory('$myApplicationDocumentsDirectory' +
        "/" +
        Constants.SEQUENCE_DIRECTORY);

    current_sequence_json = json.decode(sequenceJson);

    sequencelist = [];

    List contents = list_dir.listSync();
    for (var fileOrDir in contents) {
      if (fileOrDir is File) {
        sequencelist.add(fileOrDir);
      }
    }

    var jsonData1;

    List<int> currentVal = [];

    sequence = [];

    for (int i = 0; i < current_sequence_json.length; i++) {
      jsonData1 = current_sequence_json[i];

      currentVal.add(i);

      sequenceRow = [];
      //  sequenceRow.add(jsonData1["file"]);
      //sequenceRow.add(jsonData1["lfile"]);
      //sequenceRow.add(jsonData1["time"]);
      //sequenceRow.add(jsonData1["brightness"]);
      sequenceRow.add(jsonData1[0]);
      sequenceRow.add(jsonData1[1]);
      sequenceRow.add(jsonData1[2]);
      sequenceRow.add(jsonData1[3]);
      sequenceRow.add(jsonData1[4]);
      sequence.add(sequenceRow);
    }
    if (connect) {
      var now = new DateTime.now();

      if (Constants.debug1) {
        pr.style(
            message: 'Hoop services :' + now.millisecondsSinceEpoch.toString(),
            borderRadius: 10.0,
            backgroundColor: AppColors.surface,
            progressWidget: CircularProgressIndicator(),
            elevation: 10.0,
            progress: 0.0,
            maxProgress: 100.0,
            progressTextStyle: TextStyle(
                color: AppColors.text,
                fontSize: 13.0,
                fontWeight: FontWeight.w400),
            messageTextStyle: TextStyle(
                color: AppColors.text,
                fontSize: 10.0,
                fontWeight: FontWeight.w600));

        pr.show();
      }
      print(
          "Listing Blue tooth services>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>");

      final BluetoothDevice dev = device!;

      // connect() was started on the previous screen; wait for it to finish
      // before asking for services.
      if (widget.ready != null) await widget.ready; // 2.7 not until an old connection is gone, or it would be taken for the new one
      if (!mounted) return "left"; // 2.7 cancelled: leave the next attempt alone
      try {
        await dev.connectionState
            .where((st) => st == BluetoothConnectionState.connected)
            .first
            .timeout(Duration(seconds: 10));
      } catch (e) {
        print("connection wait timed out - trying services anyway");
      }

      List<BluetoothService> services = [];
      for (int attempt = 1; attempt <= 5 && services.isEmpty; attempt++) {
        if (!mounted) return "left"; // 2.7 cancelled
        try {
          services = await dev.discoverServices().timeout(Duration(seconds: 3));
        } catch (e) {
          print("cant find services - attempt $attempt failed: $e");
          await Future.delayed(Duration(milliseconds: 500));
        }
      }
      if (services.isEmpty) {
        print("cant find services - Failed!");
        failed_to_boot = true;
      }

      //   services.forEach((service) => print(service.deviceId.id));
      if (failed_to_boot) return "Listing Blue tooth services failure";

      final Guid uartService = Guid("6e400001-b5a3-f393-e0a9-e50e24dcca9e");
      final Guid uartTx = Guid("6e400002-b5a3-f393-e0a9-e50e24dcca9e");
      final Guid uartRx = Guid("6e400003-b5a3-f393-e0a9-e50e24dcca9e");

      services.forEach((service) {
        print(service.characteristics.length);

        service.characteristics.forEach((serv) {
          print("serviceUuid - " + serv.serviceUuid.toString());

          print("uuid - " + serv.uuid.toString());

          if (serv.uuid == uartTx && serv.serviceUuid == uartService) {
            print("found the TX uuid*******************");
            bleCharacteristic = serv;
          }

          if (serv.uuid == uartRx && serv.serviceUuid == uartService) {
            print("found the RX uuid*******************");
            bleCharacteristicRX = serv;
          }
        });
      });

      if (Constants.debug1) {
        pr.update(
          //progress: (((f/segments)/147)*100).round().toDouble(),
          message: "Checking for patterns on prop",
          progressWidget: Container(
              padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
          maxProgress: 100.0,
          progressTextStyle: TextStyle(
              color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
          messageTextStyle: TextStyle(
              color: AppColors.text, fontSize: 10.0, fontWeight: FontWeight.w600),
        );
      }

      // print ("patterns held in shared_prefs");
      //   patterns_on_hoop.forEach((d)=>print(d));

      // request hoop params.

      // setup blechar listener

      if (Constants.debug1) {
        pr.update(
          //progress: (((f/segments)/147)*100).round().toDouble(),
          message: "Getting device mtu",
          progressWidget: Container(
              padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
          maxProgress: 100.0,
          progressTextStyle: TextStyle(
              color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
          messageTextStyle: TextStyle(
              color: AppColors.text, fontSize: 10.0, fontWeight: FontWeight.w600),
        );
      }

      // Set MTUs here.

      Constants.MTU =
          await Constants.loadDataInt(Constants.BLE_MTU_KEY) ?? Constants.INITIAL_BLE_MTU; // 2.7 was "ble_mtu"
      Constants.ble_upload_packet_size =
          await Constants.loadDataInt(Constants.BLE_MTU_MAX_DATA_KEY) ?? // 2.7 was "ble_mtu_max_data"
              Constants.INITIAL_BLE_MTU_MAX_DATA;

      print("MTUS");
      print(Constants.MTU);
      print(Constants.ble_upload_packet_size);

      int mtu = dev.mtuNow;
      print("Mtu is $mtu");

      if (Platform.isAndroid) {
        print("REquest Mtu change---------------");
        try {
          await dev.requestMtu(Constants.MTU).timeout(new Duration(seconds: 3),
              onTimeout: () {
            print("<<<<<<<<<<<<<<<<<<<<<MTUTIME OUT>>>>>>>>>>>>>>>>>>>>>>>>>>");
            return mtu;
          });
        } catch (e) {
          print("MTU request failed: $e");
        }
      }

      if (Constants.debug1) {
        pr.update(
          //progress: (((f/segments)/147)*100).round().toDouble(),
          message: "Setting BLE Call backs",
          progressWidget: Container(
              padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
          maxProgress: 100.0,
          progressTextStyle: TextStyle(
              color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
          messageTextStyle: TextStyle(
              color: AppColors.text, fontSize: 10.0, fontWeight: FontWeight.w600),
        );
      }
      await Future.delayed(Duration(seconds: 1));
      print("Setup BLE call back----------------");
      try {
        bool ok = await _waitingBLEChars()
            .timeout(new Duration(seconds: 2), onTimeout: () => false);
        if (!ok) failed_to_boot = true;
      } catch (e) {
        erroronblechar(e);
        failed_to_boot = true;
      }

      //   services.forEach((service) => print(service.deviceId.id));
      if (failed_to_boot) return "Setup BLE call back- failure";

      if (Constants.debug1) {
        pr.update(
          //progress: (((f/segments)/147)*100).round().toDouble(),
          message: "Requesting Prop Info",
          progressWidget: Container(
              padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
          maxProgress: 100.0,
          progressTextStyle: TextStyle(
              color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
          messageTextStyle: TextStyle(
              color: AppColors.text, fontSize: 10.0, fontWeight: FontWeight.w600),
        );
      }

      print(
          "REquest Prop info------------"); //  await Future.delayed(Duration(seconds:1));
      try {
        await bleCharacteristic
            ?.write([0x71, 0x70]).timeout(new Duration(seconds: 1),
                onTimeout: () {
          print("<<<<<<<<<<<<<<<<REquest Prop info->>>>>>>>>>>>>>");
        });
      } catch (e) {
        erroronblechar(e);
      }

      if (Constants.debug1) {
        pr.hide().then((isHidden) {
          print(isHidden);
        });
      }

      while (no_pattern_directory) {
        if (!mounted) return "left"; // 2.7 cancelled: this used to keep running until the app was closed
        await Future.delayed(Duration(milliseconds: 10));
      }

      print("Creating prop directory " + chipid);

      Constants.chipid_patterns_directory = chipid;

      if (!Directory(directory.path + "/" + Constants.chipid_patterns_directory)
          .existsSync()) {
        new Directory(
                directory.path + "/" + Constants.chipid_patterns_directory)
            .createSync();
      }

      Constants.chipid_patterns_string = chipid;

      // find what patterns are on hoop from shared prefs list
      //   patterns_on_hoop = await loadStringList("patterns_on_hoop");
      patterns_on_hoop = await loadStringList(Constants.chipid_patterns_string);

      _watchConnection(dev);
    }
    print(
        "<<<<<<<<<<<<<<<<<<<<<returning true to load page.>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>");

    return "boot";
  }

  // 2.7 The prop sent its real pattern list: use it instead of the app's own record.
  // 2.7 If any part went missing on the way, the old list is kept.
  Future<void> _usePropList(int sent) async { // 2.7
    final names = List<String>.from(_propListIncoming); // 2.7
    final expected = _propListExpected; // 2.7
    _propListExpected = -1; // 2.7
    if (sent < 0 || names.length != sent || sent != expected) { // 2.7
      print("Prop pattern list incomplete: got ${names.length}, prop sent $sent of $expected - keeping the old list"); // 2.7
      return; // 2.7
    } // 2.7
    print("Prop pattern list: ${names.length} patterns"); // 2.7
    patterns_on_hoop = names; // 2.7
    Constants.propPatternCount = names.length; // 2.7
    if (chipid.isNotEmpty) { // 2.7
      await saveStringList(chipid, names); // 2.7 same key the app loads when it connects
      await _copyMissingPropPatterns(names); // 2.7
    } // 2.7
    if (mounted) setState(() {}); // 2.7
  } // 2.7
  // 2.7 Patterns on the prop that this phone has no copy of in the prop's folder
  // 2.7 (for example sent from another phone): if the same name is anywhere in the
  // 2.7 phone's pattern folders, copy it in so it shows on the Patterns on Prop page.
  Future<void> _copyMissingPropPatterns(List<String> names) async { // 2.7
    try { // 2.7
      final docs = (await getApplicationDocumentsDirectory()).path; // 2.7
      final propDir = Directory(docs + "/" + chipid); // 2.7 same folder as chipid_patterns_directory
      if (!propDir.existsSync()) propDir.createSync(); // 2.7
      final have = <String>{}; // 2.7
      for (final f in propDir.listSync()) { // 2.7
        if (f is File) have.add(p.basename(f.path).split(".").first); // 2.7
      } // 2.7
      final missing = names.where((n) => !have.contains(n)).toSet(); // 2.7
      if (missing.isEmpty) return; // 2.7
      final lib = Directory(docs + "/" + Constants.PATTERN_DIRECTORY); // 2.7
      if (!lib.existsSync()) return; // 2.7
      for (final f in lib.listSync(recursive: true)) { // 2.7
        if (missing.isEmpty) break; // 2.7
        if (f is! File) continue; // 2.7
        final n = p.basename(f.path).split(".").first; // 2.7
        if (missing.remove(n)) f.copySync(propDir.path + "/" + p.basename(f.path)); // 2.7
      } // 2.7
      if (missing.isNotEmpty) print("No phone copy of: $missing"); // 2.7
    } catch (e) { // 2.7
      print("Copying prop patterns failed: $e"); // 2.7
    } // 2.7
  } // 2.7
  // 2.7 Patterns > Search. The results do the same things as a folder's rows.
  void _openSearch() { // 2.7
    Navigator.of(context).push(MaterialPageRoute( // 2.7
        builder: (_) => PatternSearchPage( // 2.7
              isConnected: () => connect, // 2.7
              onProp: (n) => patterns_on_hoop.contains(n), // 2.7
              play: (n) { // 2.7
                run_pattern(n); // 2.7
                leds_on = true; // 2.7
              }, // 2.7
              setOnProp: (f, on) async { // 2.7
                if (on) { // 2.7
                  await upload_pattern(f); // 2.7
                  return; // 2.7
                } // 2.7
                final String n = p.basename(f.path).split(".").first; // 2.7
                await bleCharacteristic?.write([99, ...n.codeUnits]); // 2.7 'c' + name: take it off the prop
                patterns_on_hoop.remove(n); // 2.7
                saveStringList(Constants.chipid_patterns_string, patterns_on_hoop); // 2.7
                await remove_file_from_patterns_on_hoop(n); // 2.7
              }, // 2.7
              addToSequence: (n, folder) { // 2.7 the same row as the folder pages add
                sequence.add( // 2.7
                    [n, folder + "/" + n + ".bmp", "10", _sliderLevel, Constants.defaultspeed]); // 2.7
                Constants.sequence_changed = true; // 2.7
              }, // 2.7
            ))); // 2.7
  } // 2.7

  // 2.7 Asks before deleting a pattern (the bin on a pattern row). In My
  // 2.7 Patterns the phone copy is the only one, so it offers a backup first.
  Future<void> _confirmDelete(File pattern) async { // 2.7
    final String name = p.basenameWithoutExtension(pattern.path); // 2.7
    final bool mine = currentPatternDirectory == Constants.MY_PATTERNS; // 2.7
    final choice = await showDialog<String>( // 2.7
      context: context, // 2.7
      builder: (context) => AlertDialog( // 2.7
        title: const Text('Delete pattern?'), // 2.7
        content: Text(mine // 2.7
            ? 'Delete "$name" from this phone and the prop? It can\'t be got back unless you have a backup.' // 2.7
            : 'Delete "$name" from this phone and the prop?'), // 2.7
        actions: [ // 2.7
          TextButton( // 2.7
              onPressed: () => Navigator.of(context).pop(), // 2.7
              child: const Text('Cancel')), // 2.7
          if (mine) // 2.7
            TextButton( // 2.7
                onPressed: () => Navigator.of(context).pop('backup'), // 2.7
                child: const Text('Back up first')), // 2.7
          TextButton( // 2.7
              onPressed: () => Navigator.of(context).pop('delete'), // 2.7
              child: const Text('Delete', // 2.7
                  style: TextStyle(color: Color(0xFFFF6B6B)))), // 2.7
        ], // 2.7
      ), // 2.7
    ); // 2.7
    if (!mounted) return; // 2.7
    if (choice == 'backup') { // 2.7
      await backUpMyPatterns(context); // 2.7
      if (mounted) _confirmDelete(pattern); // 2.7 then ask again
      return; // 2.7
    } // 2.7
    if (choice == 'delete') delete_pattern(pattern); // 2.7
  } // 2.7

  // 2.7 Renames a pattern in My Patterns, and in the sequences that use it.
  // 2.7 The prop has no rename command, so if the pattern is on the connected
  // 2.7 prop it is sent again under the new name, then the old one is removed.
  Future<void> _renamePattern(File pattern) async { // 2.7
    final String old = p.basename(pattern.path).split(".").first; // 2.7 the name on the card and on the prop
    final String folder = pattern.parent.path; // 2.7
    final bool onProp = connect && patterns_on_hoop.contains(old); // 2.7
    final String? name = await askNewPatternName( // 2.7
      context, // 2.7
      old: old, // 2.7
      message: onProp // 2.7
          ? 'This pattern is on the prop, so it will be sent again with the new name and the old one removed. ' // 2.7
              'If a sequence on the prop uses it, press Run on prop again afterwards.' // 2.7
          : 'Sequences on this phone that use it are updated too. ' // 2.7
              'A prop that already has this pattern keeps the old name.', // 2.7
      problem: (n) { // 2.7
        final bool onlyCase = n.toLowerCase() == old.toLowerCase(); // 2.7 "cat" -> "Cat" is the same file on some phones
        if (!onlyCase && File("$folder/$n.bmp").existsSync()) { // 2.7
          return 'My Patterns already has a pattern called "$n".'; // 2.7
        } // 2.7
        if (connect && patterns_on_hoop.contains(n)) { // 2.7
          return 'The prop already has a pattern called "$n".'; // 2.7
        } // 2.7
        return null; // 2.7
      }, // 2.7
    ); // 2.7
    if (name == null || !mounted) return; // 2.7

    final Directory seqs = Directory( // 2.7
        (await getApplicationDocumentsDirectory()).path + "/" + Constants.SEQUENCE_DIRECTORY); // 2.7
    final File renamed; // 2.7
    try { // 2.7
      renamed = await pattern.rename("$folder/$name.bmp"); // 2.7
      if (renameInSequence(sequence, Constants.MY_PATTERNS, old, name)) { // 2.7
        Constants.sequence_changed = true; // 2.7 the prop's copy still has the old name
      } // 2.7
      renameInSavedSequences(seqs, Constants.MY_PATTERNS, old, name); // 2.7
    } catch (e) { // 2.7
      _renameMessage('Could not rename: $e'); // 2.7
      return; // 2.7
    } // 2.7
    if (!mounted) return; // 2.7
    final int at = patternlist.indexWhere((f) => f.path == pattern.path); // 2.7
    setState(() { // 2.7 show the new name
      if (at >= 0) patternlist[at] = renamed; // 2.7
    }); // 2.7

    if (!onProp) { // 2.7
      _renameMessage('Renamed to "$name"'); // 2.7
      return; // 2.7
    } // 2.7
    _uploadSentAll = false; // 2.7
    try { // 2.7
      await upload_pattern(renamed); // 2.7
    } catch (e) { // 2.7
      print("Rename: upload failed: $e"); // 2.7
      _uploadSentAll = false; // 2.7
    } // 2.7
    if (!_uploadSentAll || !connect || !patterns_on_hoop.contains(name)) { // 2.7 keep the old one on the prop
      patterns_on_hoop.removeWhere((n) => n == name); // 2.7 a part-sent upload is still listed: take it off
      saveStringList(Constants.chipid_patterns_string, patterns_on_hoop); // 2.7
      if (old.toLowerCase() != name.toLowerCase()) await remove_file_from_patterns_on_hoop(name); // 2.7
      _renameMessage('Renamed on this phone, but the prop still has it as "$old".'); // 2.7
      return; // 2.7
    } // 2.7
    try { // 2.7
      await bleCharacteristic?.write([99, ...old.codeUnits]); // 2.7 'c' + name: take the old one off the prop
      patterns_on_hoop.removeWhere((n) => n == old); // 2.7
      saveStringList(Constants.chipid_patterns_string, patterns_on_hoop); // 2.7
      if (old.toLowerCase() != name.toLowerCase()) { // 2.7 only the case changed: may be the file just saved
        await remove_file_from_patterns_on_hoop(old); // 2.7
      } // 2.7
      if (Constants.propPatternCount > 0) Constants.propPatternCount--; // 2.7 upload_pattern counted the new one
      if (renameInSequence(sequence, chipid, old, name)) Constants.sequence_changed = true; // 2.7 rows added from Patterns on Prop
      renameInSavedSequences(seqs, chipid, old, name); // 2.7
      _renameMessage('Renamed to "$name", on the prop too'); // 2.7
    } catch (e) { // 2.7
      _renameMessage('"$name" is on the prop, but the old "$old" could not be removed: $e'); // 2.7
    } // 2.7
    if (mounted) setState(() {}); // 2.7
  } // 2.7

  void _renameMessage(String text) { // 2.7
    if (!mounted) return; // 2.7
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text))); // 2.7
  } // 2.7

  Future<bool> delete_pattern(File pattern) async {
    String filename = pattern.path;
    print("Deleting $filename");

    filename = p.basename(filename);

    pattern.delete();

    List<int> send = [];
    send.add(99);
    for (int f = 0; f < filename.length; f++) {
      send.add(filename.codeUnitAt(f));
    }

    await bleCharacteristic?.write(send);

    patterns_on_hoop.remove(filename);
    saveStringList(Constants.chipid_patterns_string, patterns_on_hoop);

    if (mounted) setState(() {});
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

  Future run_pattern(String filename, {int? bright, String? speed}) async { // 2.7 bright, speed: only voice commands pass these
    List jsonList = [];

    jsonList.add(filename);
    jsonList.add("dirpat");
    jsonList.add(10);
    jsonList.add(bright?.toDouble() ?? Constants.brightness); // 2.7 was always Constants.brightness (kept as a double, same as before)
    jsonList.add(speed ?? Constants.defaultspeed); // 2.7 was always Constants.defaultspeed

//      jsonList.add("p");

    print(jsonList);

    String tosend = json.encode(jsonList);

    List<int> send = [];
    send.add(64);
    for (int f = 0; f < tosend.length; f++) {
      send.add(tosend.codeUnitAt(f));
    }
    bleCharacteristic?.write(send);
    _lastPattern = filename; // 2.7 Voice
    final num b = bright ?? Constants.brightness; // 2.7 Voice
    Voice.say("Playing ${_spokenName(filename)}, brightness ${b.toInt()}, " // 2.7 Voice
        "speed ${(speed ?? Constants.defaultspeed).replaceAll('%', ' percent')}"); // 2.7 Voice
  }

  // 2.7 Firmware 2.7.007: only !00fabricbl is built in. These 19 sample
  // 2.7 pictures (assets/images/bmp) are uploaded as files instead, under these
  // 2.7 names (no .bmp): the firmware plays an old "!NNname" entry from "/name".
  static const List<String> _sampleNames = [
    'spiral', 'mooncake', 'SM_sine', 'a62', 'burst_blue_sun', 'flake1',
    'sacred_honeycomb_teal', 'zbears2', 'chaser_sparkle',
    'science_rbw_waveform', 'greek_rainbow_01', 'element_flames_blue_2',
    'flower_of_life_rainbow_1', 'arrow_blue_green', 'burst_flower_rbw',
    'cretan_meander_rbw', 'element_lightning_sunset', 'snowfall',
    'stars_grad_sunset_sparkle',
  ];
  String _samplesAskedFor = ""; // 2.7 the prop asked about on this connection

  // 2.7 True for firmware 2.7.007 or later, or when the build isn't known.
  bool _onlyFabricBuiltIn() {
    final String? v = Constants.propFirmware;
    if (v == null) return true;
    final parts = v.split('.').map((x) => int.tryParse(x.trim()) ?? 0).toList();
    while (parts.length < 3) parts.add(0);
    if (parts[0] != 2) return parts[0] > 2;
    if (parts[1] != 7) return parts[1] > 7;
    return parts[2] >= 7;
  }

  // 2.7 Sequence times: "Custom" lets any time be typed. Fractions of a second
  // 2.7 need firmware 2.7.041 or later; older firmware reads whole seconds only.
  static const List<String> _seqTimeChoices = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '15', '20', '30']; // 2.7 the times in the list
  static const String _seqTimeCustom = '__custom'; // 2.7 the "Custom" entry

  bool _seqTimeFractions() { // 2.7 true for firmware 2.7.041 or later; false when the build isn't known
    final String? v = Constants.propFirmware;
    if (v == null) return false;
    final parts = v.split('.').map((x) => int.tryParse(x.trim()) ?? 0).toList();
    while (parts.length < 3) parts.add(0);
    if (parts[0] != 2) return parts[0] > 2;
    if (parts[1] != 7) return parts[1] > 7;
    return parts[2] >= 41;
  }

  // 2.7 "1.50" -> "1.5", "2.0" -> "2". Null if not a time this prop can play.
  static String? _cleanSeqTime(String text, bool fractions) {
    final double? v = double.tryParse(text.trim());
    if (v == null || v.isNaN || v.isInfinite) return null;
    final double r = (v * 1000).round() / 1000; // whole milliseconds
    if (!fractions && r != r.roundToDouble()) return null;
    if (r < (fractions ? 0.1 : 1) || r > 3600) return null;
    String t = r.toStringAsFixed(3);
    t = t.replaceFirst(RegExp(r'0+$'), '');
    if (t.endsWith('.')) t = t.substring(0, t.length - 1);
    return t;
  }

  // 2.7 Asks for a time in seconds. Returns it as text, or null on Cancel.
  Future<String?> _askSeqTime(String current) {
    final bool fractions = _seqTimeFractions();
    final TextEditingController c = TextEditingController(
        text: _cleanSeqTime(current, fractions) ?? '');
    String? error;
    return showDialog<String>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          void done() {
            final String? t = _cleanSeqTime(c.text, fractions);
            if (t == null) {
              setState(() => error = fractions
                  ? 'Enter 0.1 to 3600 seconds'
                  : 'Enter 1 to 3600 whole seconds');
              return;
            }
            Navigator.of(context).pop(t);
          }
          return AlertDialog(
            title: const Text("Custom time"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(fractions
                    ? "Seconds to play the pattern, for example 0.25, 1.5 or 45."
                    : "Whole seconds to play the pattern, for example 45. "
                        "Fractions of a second need prop firmware 2.7.041 or later."),
                const SizedBox(height: 12),
                TextField(
                  controller: c,
                  autofocus: true,
                  keyboardType: TextInputType.numberWithOptions(decimal: fractions),
                  decoration: fieldDecoration(hint: 'Seconds')
                      .copyWith(errorText: error, suffixText: 's'),
                  onSubmitted: (_) => done(),
                ),
              ],
            ),
            actions: <Widget>[
              FlatButton(
                child: const Text("Cancel"),
                onPressed: () => Navigator.of(context).pop(),
              ),
              FlatButton(
                child: const Text("OK"),
                onPressed: done,
              ),
            ],
          );
        },
      ),
    );
  }

  bool _samplesWrongType() { // 2.7 dragon and fans use other pictures
    final t = Constants.prop_type.replaceAll('\u0000', '').trim();
    return t == 'd' || t == 'f';
  }

  String _samplesKey() => // 2.7 remembered per prop on this phone
      "samples_offered_" +
      chipid.replaceAll('\u0000', '').split(RegExp(r'[\r\n]')).first.trim(); // 2.7 first line only, so the key is the same every time

  // 2.7 First connection to a prop: offer the sample patterns and sequence.
  Future<void> _maybeOfferSamples() async {
    if (!mounted || !connect || chipid.trim().isEmpty) return;
    if (_samplesWrongType() || _needsSetup) return; // set-up pop-up first
    if (_samplesAskedFor == chipid) return;
    _samplesAskedFor = chipid;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_samplesKey()) == true) return;
    if (!mounted) return;
    await prefs.setBool(_samplesKey(), true); // 2.7 asked once per prop, whatever the answer
    final String? choice = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext c) => AlertDialog(
        title: const Text('Upload sample sequence and patterns?'),
        content: const Text(
            'This prop has only one built-in pattern. Upload the 19 sample patterns and a sample sequence?\n\n'
            "You won't be asked again for this prop. You can do it later from Settings › Upload sample patterns."), // 2.7
        actions: [
          TextButton( // 2.7 "Never for this prop" and "Not now" are one button now: it only asks once
              onPressed: () => Navigator.of(c).pop('later'),
              child: const Text('Not now')),
          FilledButton(
              onPressed: () => Navigator.of(c).pop('upload'),
              child: const Text('Upload')),
        ],
      ),
    );
    if (choice == 'upload' && mounted) {
      await _uploadSamples(withSequence: true); // 2.7 already remembered above
    }
  }

  // 2.7 Settings > Upload sample patterns.
  Future<void> _askUploadSamples() async {
    if (!connect) {
      Constants.pleaseconnect(context);
      return;
    }
    if (_samplesWrongType()) return;
    final int missing =
        _sampleNames.where((n) => !patterns_on_hoop.contains(n)).length;
    final String? choice = await showDialog<String>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        title: const Text('Upload sample patterns'),
        content: Text((missing == 0
                ? 'All 19 sample patterns are already on the prop.'
                : '$missing of the 19 sample patterns are not on the prop yet.') +
            '\n\nThe sample sequence replaces the sequence on the prop.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(c).pop(),
              child: const Text('Cancel')),
          if (missing > 0)
            TextButton(
                onPressed: () => Navigator.of(c).pop('patterns'),
                child: const Text('Patterns only')),
          FilledButton(
              onPressed: () => Navigator.of(c).pop('both'),
              child: Text(missing > 0 ? 'Patterns and sequence' : 'Send the sequence')),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    if (await _uploadSamples(withSequence: choice == 'both')) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_samplesKey(), true); // don't offer them again
    }
  }

  // 2.7 The phone's copy of what it last sent to this prop under [name].
  Future<File> _sentCopy(String name) async => File( // 2.7
      (await getApplicationDocumentsDirectory()).path + // 2.7
          "/" + Constants.chipid_patterns_directory + "/" + name + ".bmp"); // 2.7

  // 2.7 Fire Dragon: is the app's animation different from the one last sent to
  // 2.7 this prop? Also true if this phone has no copy (sent from another phone),
  // 2.7 as there is then no way to tell.
  Future<bool> _fireChanged(String name) async { // 2.7
    try { // 2.7
      final File copy = await _sentCopy(name); // 2.7
      if (!copy.existsSync()) return true; // 2.7
      final Uint8List old = copy.readAsBytesSync(); // 2.7
      final ByteData data = await rootBundle.load('assets/images/$name.bmp'); // 2.7
      if (old.length != data.lengthInBytes) return true; // 2.7
      for (int i = 0; i < old.length; i++) { // 2.7
        if (old[i] != data.getUint8(i)) return true; // 2.7
      } // 2.7
      return false; // 2.7
    } catch (e) { // 2.7
      print("Fire Dragon: could not compare $name: $e"); // 2.7
      return false; // 2.7
    } // 2.7
  } // 2.7

  bool _uploadSentAll = false; // 2.7 set by upload_pattern: every piece of the last upload went

  // 2.7 Fire Dragon: sends one animation from the app's assets (assets/images)
  // 2.7 by the normal upload path. True when the prop has it.
  Future<bool> _uploadFire(String name) async { // 2.7
    final String docs = (await getApplicationDocumentsDirectory()).path; // 2.7
    final Directory tmp = Directory(docs + "/" + Constants.TMP_DIRECTORY); // 2.7
    if (!tmp.existsSync()) tmp.createSync(recursive: true); // 2.7
    final File f = File(tmp.path + "/" + name + ".bmp"); // 2.7 the prop name is the file name without .bmp
    final ByteData data = await rootBundle.load('assets/images/$name.bmp'); // 2.7
    f.writeAsBytesSync( // 2.7
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)); // 2.7
    await Future.delayed(const Duration(milliseconds: 500)); // 2.7 same gap as the samples
    final File copy = await _sentCopy(name); // 2.7
    final Uint8List? before = copy.existsSync() ? copy.readAsBytesSync() : null; // 2.7
    _uploadSentAll = false; // 2.7
    try { // 2.7
      await upload_pattern(f); // 2.7
    } finally { // 2.7
      try { // 2.7
        f.deleteSync(); // 2.7
      } catch (_) {} // 2.7
      if (!_uploadSentAll) { // 2.7 didn't all go: put the old copy back, so it is offered again
        try { // 2.7
          if (before != null) { // 2.7
            copy.writeAsBytesSync(before); // 2.7
          } else if (copy.existsSync()) { // 2.7
            copy.deleteSync(); // 2.7
          } // 2.7
        } catch (_) {} // 2.7
      } // 2.7
    } // 2.7
    if (patterns_on_hoop.where((n) => n == name).length > 1) { // 2.7 replaced: list it once
      patterns_on_hoop.remove(name); // 2.7
      saveStringList(Constants.chipid_patterns_string, patterns_on_hoop); // 2.7
    } // 2.7
    return _uploadSentAll && patterns_on_hoop.contains(name); // 2.7 was: only contains
  } // 2.7

  // 2.7 Fire Dragon: one sequence row for an animation, the same form as adding
  // 2.7 from Patterns on Prop. The brightness is the Settings slider's.
  List _fireRow(String name, String time) => // 2.7
      [name, chipid + "/" + name + ".bmp", time, _sliderLevel, Constants.defaultspeed]; // 2.7

  // 2.7 The picture for a sequence row. Rows added from Patterns on Prop or Fire
  // 2.7 Dragon use the phone's copy of what is on the prop, which is in another folder.
  File _sequenceThumb(dynamic path) { // 2.7
    final File f = File("$myApplicationDocumentsDirectory/${Constants.PATTERN_DIRECTORY}/$path"); // 2.7
    if (f.existsSync()) return f; // 2.7
    final File sent = File("$myApplicationDocumentsDirectory/$path"); // 2.7
    return sent.existsSync() ? sent : f; // 2.7
  } // 2.7

  void _addFireToSequence(String name) { // 2.7
    sequence.add(_fireRow(name, "10")); // 2.7
    Constants.sequence_changed = true; // 2.7
    if (mounted) setState(() {}); // 2.7
  } // 2.7

  // 2.7 Fire Dragon: puts a sequence with only this animation, played for good, on
  // 2.7 the prop, which plays its sequence at every switch-on. The sequence on
  // 2.7 screen and the ones saved on the phone are not touched.
  Future<bool> _startWithFire(String name) async { // 2.7
    final Directory tmp = Directory( // 2.7
        (await getApplicationDocumentsDirectory()).path + "/" + Constants.TMP_DIRECTORY); // 2.7
    if (!tmp.existsSync()) tmp.createSync(recursive: true); // 2.7
    final File seq = File(tmp.path + "/sequence.tmp"); // 2.7
    seq.writeAsStringSync(json.encode([_fireRow(name, Constants.SEQ_FOREVER)])); // 2.7
    final bool sent = await upload_sequence(seq); // 2.7
    if (sent) Constants.sequence_changed = true; // 2.7 the one on screen is not the one on the prop
    return sent && connect; // 2.7
  } // 2.7

  // 2.7 Uploads the sample pictures the prop hasn't got (normal upload path,
  // 2.7 one at a time with progress), then the sample sequence if asked.
  // 2.7 Stops if one can't be saved (prop full). True when all went.
  Future<bool> _uploadSamples({required bool withSequence}) async {
    final String docs = (await getApplicationDocumentsDirectory()).path;
    final Directory tmp = Directory(docs + "/" + Constants.TMP_DIRECTORY);
    if (!tmp.existsSync()) tmp.createSync(recursive: true);
    final List<String> todo =
        _sampleNames.where((n) => !patterns_on_hoop.contains(n)).toList();
    for (int k = 0; k < todo.length; k++) {
      if (!mounted || !connect) return false;
      final String name = todo[k];
      final File f = File(tmp.path + "/" + name + ".bmp"); // the prop name is the file name without .bmp
      try {
        final ByteData data = await rootBundle.load('assets/images/bmp/$name.bmp');
        f.writeAsBytesSync(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      } catch (e) {
        print("Sample pattern $name not in the app: $e");
        continue;
      }
      await Future.delayed(const Duration(milliseconds: 500)); // same gap as Run on prop
      _uploadBatch = " (sample ${k + 1} of ${todo.length})";
      await upload_pattern(f);
      _uploadBatch = "";
      try {
        f.deleteSync();
      } catch (_) {}
      if (!patterns_on_hoop.contains(name)) { // not saved: stop here
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  'Sample upload stopped: "$name" could not be saved on the prop (${k} of ${todo.length} sent).')));
        }
        return false;
      }
    }
    if (withSequence && mounted && connect) {
      final File seq = File(tmp.path + "/sequence.tmp");
      seq.writeAsStringSync(
          json.encode(json.decode(Constants.SAMPLE_SEQUENCE_JSON))); // same form as Run on prop
      await Future.delayed(const Duration(milliseconds: 500));
      await upload_sequence(seq);
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(todo.isEmpty
              ? (withSequence ? 'Sample sequence sent.' : 'The sample patterns are already on the prop.')
              : 'Sent ${todo.length} sample patterns' +
                  (withSequence ? ' and the sample sequence.' : '.'))));
      setState(() {});
    }
    return true;
  }

  // 2.7 A line of help above the cards (Patterns on Prop page)
  Widget _patternsHint(String text) => Padding( // 2.7
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 4), // 2.7
      child: Align( // 2.7
          alignment: Alignment.centerLeft, // 2.7
          child: Text(text, // 2.7
              style: const TextStyle(color: AppColors.mutedText, fontSize: 12)))); // 2.7

  // 2.7 Voice: a pattern name as it should be said ("!03Cloud_5" -> "Cloud 5")
  String _spokenName(String f) {
    String n = p.basename(f);
    if (n.toLowerCase().endsWith('.bmp')) n = n.substring(0, n.length - 4);
    if (n.startsWith('!')) {
      n = n.substring(1);
      if (n.length > 2 && isNumeric(n.substring(0, 2))) n = n.substring(2);
    }
    return n.replaceAll('_', ' ');
  }

  // 2.7 Voice: listen for one spoken command (mic button) and do it
  Future<void> _voiceCommand() async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(const SnackBar(
        content: Text('Listening... say a command'),
        duration: Duration(seconds: 8)));
    final heard = await Voice.listenOnce();
    if (!mounted) return;
    messenger.hideCurrentSnackBar();
    if (heard == null || heard.trim().isEmpty) {
      messenger.showSnackBar(const SnackBar(
          content: Text("Didn't catch that. Tap the mic and try again.")));
      Voice.say("Sorry, I didn't catch that");
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text('Heard: "$heard"')));
    final c = VoiceCommand.parse(heard, patterns_on_hoop);
    switch (c.kind) {
      case 'quiet':
        await Voice.setSpeak(false);
        return;
      case 'talk':
        await Voice.setSpeak(true);
        Voice.say("OK, I'll talk to you");
        return;
      case 'unknown':
        Voice.say("Sorry, I don't know that command");
        return;
      case 'notFound':
        Voice.say("I can't find a pattern called ${c.wanted} on the prop");
        return;
      case 'what':
        Voice.say(_lastPattern.isEmpty
            ? "Nothing has been played yet"
            : "The last pattern was ${_spokenName(_lastPattern)}");
        return;
    }
    if (!connect) {
      Voice.say("Connect to a prop first");
      Constants.pleaseconnect(context);
      return;
    }
    switch (c.kind) {
      case 'lightsOff': // same as the LEDs on/off switch
        leds_on = false;
        bleCharacteristic?.write([0x6F]);
        Voice.say('Lights off');
        break;
      case 'lightsOn':
        leds_on = true;
        bleCharacteristic?.write([0x5F]);
        Voice.say('Lights on');
        break;
      case 'next':
      case 'previous':
        if (patterns_on_hoop.isEmpty) {
          Voice.say('There are no patterns on the prop');
          break;
        }
        final int n = patterns_on_hoop.length;
        int i = patterns_on_hoop.indexOf(_lastPattern);
        if (c.kind == 'next') {
          i = (i + 1) % n;
        } else {
          i = i <= 0 ? n - 1 : i - 1;
        }
        run_pattern(patterns_on_hoop[i]);
        leds_on = true;
        break;
      case 'play':
        run_pattern(c.pattern!,
            bright: c.brightness,
            speed: c.speed == null ? null : '${c.speed}%');
        leds_on = true;
        break;
      case 'bright': // same as the Brightness slider
        _sliderValue = c.brightness!.toDouble();
        sendData("b${c.brightness}");
        Voice.say('Brightness ${c.brightness}');
        break;
      case 'speed': // play the last pattern again at this speed
        if (_lastPattern.isEmpty) {
          Voice.say('Play a pattern first, then change its speed');
          break;
        }
        run_pattern(_lastPattern, bright: c.brightness, speed: '${c.speed}%');
        leds_on = true;
        break;
    }
    if (mounted) setState(() {});
  }

  Future<bool> remove_file_from_patterns_on_hoop(String file) async {
    final directory = await getApplicationDocumentsDirectory();

    //   File f = new File(directory.path+"/"+Constants.PATTERN_DIRECTORY+"/"+Constants.PATTERNS_ON_HOOP+"/"+p.basename(file)+".bmp");

    File f = new File(directory.path +
        "/" +
        Constants.chipid_patterns_directory +
        "/" +
        p.basename(file) +
        ".bmp");

    if (f.existsSync()) f.deleteSync();
    return true;
  }

  Future<bool> upload_pattern_async(File pattern) async {
    return upload_pattern(pattern);
  }

  // 2.7 Android: ask for fast Bluetooth timing (short gaps between packets)
  // 2.7 while a pattern is sent, then back to balanced. iPhones ignore this.
  Future<void> _uploadPriority(bool fast) async { // 2.7
    final BluetoothDevice? dev = device; // 2.7
    if (!Platform.isAndroid || dev == null) return; // 2.7
    try { // 2.7
      await dev.requestConnectionPriority( // 2.7
          connectionPriorityRequest: // 2.7
              fast ? ConnectionPriority.high : ConnectionPriority.balanced); // 2.7
    } catch (e) { // 2.7
      print("Connection priority request failed: $e"); // 2.7 upload still works, just slower
    } // 2.7
  } // 2.7

  Future<bool> upload_pattern(File pattern) async { // 2.7 counts the upload, so Live Motion keeps quiet
    Constants.patternUploads++; // 2.7
    try { // 2.7
      return await _uploadPattern(pattern); // 2.7
    } finally { // 2.7
      Constants.patternUploads--; // 2.7
    } // 2.7
  } // 2.7

  Future<bool> _uploadPattern(File pattern) async { // 2.7 was upload_pattern
    Uint8List? dragonBytes; // 2.7 dragon: the pattern fitted to the dragon size
    if (Constants.prop_type == 'd') { // 2.7
      dragonBytes = await dragonPatternBytes(context, pattern); // 2.7 asks how to fit if it isn't dragon size
      if (dragonBytes == null) return false; // 2.7 cancelled or unreadable: nothing sent
    } // 2.7
    ProgressDialog pr;
    //  pr = new ProgressDialog(context);
    pr = new ProgressDialog(context,
        type: ProgressDialogType.Download, isDismissible: true, showLogs: true);

    pr.style(
        message: 'Preparing Pattern Upload...',
        borderRadius: 10.0,
        backgroundColor: AppColors.surface,
        progressWidget: CircularProgressIndicator(),
        elevation: 10.0,
        progress: 0.0,
        maxProgress: 100.0,
        progressTextStyle: TextStyle(
            color: AppColors.text, fontSize: 10.0, fontWeight: FontWeight.w400),
        messageTextStyle: TextStyle(
            color: AppColors.text, fontSize: 11.0, fontWeight: FontWeight.w600));

    pr.show();

    await Future.delayed(Duration(milliseconds: Constants.s10delay));

    /* pr.update(
             message: "Preparing Pattern \n",
            progressWidget: Container(
              padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
            maxProgress: 100.0,
            progressTextStyle: TextStyle(
              color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
            messageTextStyle: TextStyle(
              color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w600),
            );
*/

    String filename = pattern.path;
    print("Uploading $filename");

    String filenameb = p.basename(pattern.path);
    if (filenameb.indexOf(".") > 0) {
      filenameb = filenameb.substring(0, filenameb.indexOf("."));
    }

    Uint8List bytes = Uint8List(0);
    await pattern.readAsBytes().then((value) {
      bytes = Uint8List.fromList(value);
      print('reading of bytes is completed');
    }).catchError((onError) {
      print(
          'Exception Error while reading data from path:' + onError.toString());
      pr.update(
        message: "Error Cant find Pattern \n" +
            p.basename(pattern.path) +
            "please close and try again",
        progressWidget: Container(
            padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
        maxProgress: 100.0,
        progressTextStyle: TextStyle(
            color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
        messageTextStyle: TextStyle(
            color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w600),
      );
    });
    if (dragonBytes != null) bytes = dragonBytes; // 2.7 dragon: send the fitted version
    // Poi 128 (type '1'): send BMP patterns as 8-bit, like the dragon: about a
    // third of the 24-bit size, so 128 x 128 fits the prop's 30 KB buffer.
    // Exact colours up to 256, otherwise reduced to 256. The file on the phone
    // is not changed. If it can't be converted, the original is sent as before.
    if (Constants.prop_type == '1' &&
        dragonBytes == null &&
        bytes.length > 2 &&
        bytes[0] == 0x42 && bytes[1] == 0x4D) { // "BM": BMP files only
      final Uint8List? b8 = await pbmp.dragonBmp8(bytes);
      if (b8 != null) {
        print("Poi 128: sending as 8-bit, ${bytes.length} -> ${b8.length} bytes");
        bytes = b8;
      }
    }
    print("file size is");
    print(bytes.length);

    // need to check for space on drive first.
    // 2.7 ...and that the prop isn't already holding the most patterns it keeps
    // (replacing a pattern that is already on it is fine).
    final bool alreadyOnProp = patterns_on_hoop.contains(filenameb); // 2.7
    final bool propFull = !alreadyOnProp && // 2.7
        Constants.propPatternCount >= Constants.MAX_PROP_PATTERNS; // 2.7

    if (drive_space > bytes.length && !propFull) { // 2.7 was: if (drive_space > bytes.length)
      pr.update(
        message: "Checking Connection \n",
        progressWidget: Container(
            padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
        maxProgress: 100.0,
        progressTextStyle: TextStyle(
            color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
        messageTextStyle: TextStyle(
            color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w600),
      );

      final BluetoothDevice? dev = device;
      int mtu = dev?.mtuNow ?? 23;
      print("Mtu is $mtu");

      if (Platform.isAndroid && dev != null) {
        print("REquest Mtu change---------------");
        await dev.requestMtu(Constants.MTU).timeout(new Duration(seconds: 3),
            onTimeout: () {
          print("<<<<<<<<<<<<<<<<<<<<<MTUTIME OUT>>>>>>>>>>>>>>>>>>>>>>>>>>");
          pr.update(
            message: "MTU Change fail - please try again \n",
            progressWidget: Container(
                padding: EdgeInsets.all(8.0),
                child: CircularProgressIndicator()),
            maxProgress: 100.0,
            progressTextStyle: TextStyle(
                color: AppColors.text,
                fontSize: 13.0,
                fontWeight: FontWeight.w400),
            messageTextStyle: TextStyle(
                color: AppColors.text,
                fontSize: 13.0,
                fontWeight: FontWeight.w600),
          );
          return mtu;
        }).catchError((e) {
          print("MTU request failed: $e");
          return mtu;
        });
      }

      await Future.delayed(Duration(milliseconds: Constants.s10delay));

      pr.update(
        message: "Uploading Pattern Name \n",
        progressWidget: Container(
            padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
        maxProgress: 100.0,
        progressTextStyle: TextStyle(
            color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
        messageTextStyle: TextStyle(
            color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w600),
      );

      List<int> uploadname = [];

      uploadname.add(63);
      for (int f = 0; f < filenameb.length; f++) {
        uploadname.add(filenameb.codeUnitAt(f));
      }

      await bleCharacteristic
          ?.write(uploadname)
          .timeout(new Duration(seconds: 3), onTimeout: () {
        pr.update(
          message:
              " Pattern Name failed to update \n- please close and try again\n",
          progressWidget: Container(
              padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
          maxProgress: 100.0,
          progressTextStyle: TextStyle(
              color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
          messageTextStyle: TextStyle(
              color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w600),
        );

        pr.hide().then((isHidden) {
          print(isHidden);
        });

        showDialog(
          context: context,
          builder: (BuildContext context) {
            // return object of type Dialog
            return AlertDialog(
              title: new Text("Warning"),
              content: new Text(
                  "Pattern Name failed to update \n- please close and try again\n"),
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
      }).catchError((onError) {
        print('Exception Error while uploading name:' + onError.toString());
        pr.hide().then((isHidden) {
          print(isHidden);
        });
        showDialog(
          context: context,
          builder: (BuildContext context) {
            // return object of type Dialog
            return AlertDialog(
              title: new Text("Warning"),
              content: new Text(
                  "Couldn't send the pattern: the prop stopped answering over Bluetooth. Move closer, restart the app and reconnect."),  // 2.7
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
      });

//   pr.hide().then((isHidden) {
      ///             print(isHidden);
      //           });
//return true;

      String bytessize = bytes.length.toString();

      await Future.delayed(Duration(milliseconds: Constants.s10delay));

      pr.update(
        message: "Uploading Pattern Size \n",
        progressWidget: Container(
            padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
        maxProgress: 100.0,
        progressTextStyle: TextStyle(
            color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
        messageTextStyle: TextStyle(
            color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w600),
      );

      List<int> filesize = [];

      filesize.add(62);
      for (int f = 0; f < bytessize.length; f++) {
        filesize.add(bytessize.codeUnitAt(f));
      }

      await bleCharacteristic?.write(filesize).timeout(new Duration(seconds: 3),
          onTimeout: () {
        pr.update(
          message:
              " Pattern size failed to update - please close and try again\n",
          progressWidget: Container(
              padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
          maxProgress: 100.0,
          progressTextStyle: TextStyle(
              color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
          messageTextStyle: TextStyle(
              color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w600),
        );

        pr.hide().then((isHidden) {
          print(isHidden);
        });

        showDialog(
          context: context,
          builder: (BuildContext context) {
            // return object of type Dialog
            return AlertDialog(
              title: new Text("Warning"),
              content: new Text(
                  "Couldn't send the pattern: the prop stopped answering over Bluetooth. Move closer, restart the app and reconnect."),  // 2.7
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
      }).catchError((onError) {
        print('Exception Error while uploading size:' + onError.toString());
        pr.hide().then((isHidden) {
          print(isHidden);
        });
        showDialog(
          context: context,
          builder: (BuildContext context) {
            // return object of type Dialog
            return AlertDialog(
              title: new Text("Warning"),
              content: new Text(
                  "Couldn't send the pattern: the prop stopped answering over Bluetooth. Move closer, restart the app and reconnect."),  // 2.7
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
      });

      await Future.delayed(Duration(milliseconds: Constants.s10delay));

      //  int divs=147;

      await _uploadPriority(true); // 2.7 faster Bluetooth timing while the pattern is sent (Android)
      try { // 2.7 (finally below puts the timing back, even if sending fails)
      final int mtuNow = device?.mtuNow ?? 23; // 2.7 what the phone and prop agreed
      final int divs = math.min(Constants.ble_upload_packet_size, math.max(20, mtuNow - 3)); // 2.7 never more than fits in one write; was ble_upload_packet_size
      final Stopwatch sendTime = Stopwatch()..start(); // 2.7 for the "upload:" line in Diagnostics
      bool sentAll = bleCharacteristic != null; // 2.7 false if the last piece fails
      int lastShown = -1; // 2.7 progress shown so far, in percent

      int segments = bytes.length ~/ divs;
      int remainder = bytes.length % divs;

      print("segments is $segments,remainder is $remainder");

      //  final mtu = await device.mtu.first;

      int fileplace = 0;
      List<int> send = [];
      // send.add(62);
      int f = 0;
      for (f = 0; f < bytes.length; f++) {
        //int i=bytes.elementAt(f);
        //  print ("Byte at $f is $i");

        if (fileplace >= divs) {
          await bleCharacteristic?.write(send);
          send = [];
          fileplace = 1;
          send.add(bytes.elementAt(f));
          final int pct = (((f / segments) / divs) * 100).round(); // 2.7
          if (pct - lastShown >= 5) { // 2.7 redraw the progress every 5%, not after every piece
          lastShown = pct; // 2.7
          pr.update(
            progress: pct.toDouble(), // 2.7
            message: "Uploading Pattern" + _uploadBatch + "\n" + p.basename(pattern.path), // 2.7 adds e.g. (2 of 5)
            progressWidget: Container(
                padding: EdgeInsets.all(8.0),
                child: CircularProgressIndicator()),
            maxProgress: 100.0,
            progressTextStyle: TextStyle(
                color: AppColors.text,
                fontSize: 13.0,
                fontWeight: FontWeight.w400),
            messageTextStyle: TextStyle(
                color: AppColors.text,
                fontSize: 13.0,
                fontWeight: FontWeight.w600),
          );
          } // 2.7
        } else {
          send.add(bytes.elementAt(f));
          //print ("Adding Byte $i at $fileplace");
          fileplace++;
        }
      }

      // send remainder
      //   send.add(bytes.elementAt(f));
      await bleCharacteristic?.write(send).timeout(new Duration(seconds: 3),
          onTimeout: () {
        sentAll = false; // 2.7
        pr.update(
          message: " Pattern failed to upload - please close and try again\n",
          progressWidget: Container(
              padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
          maxProgress: 100.0,
          progressTextStyle: TextStyle(
              color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
          messageTextStyle: TextStyle(
              color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w600),
        );
      }).catchError((onError) {
        sentAll = false; // 2.7
        print('Exception Error while uploading name:' + onError.toString());
        pr.hide().then((isHidden) {
          print(isHidden);
        });
        showDialog(
          context: context,
          builder: (BuildContext context) {
            // return object of type Dialog
            return AlertDialog(
              title: new Text("Warning"),
              content:
                  new Text("Pattern bytes failed - bluetooth out of range."),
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
      });
      sendTime.stop(); // 2.7
      _uploadSentAll = sentAll; // 2.7
      if (sentAll) { // 2.7 e.g. "upload: 26638 bytes in 3.1 s, 8.4 KB/s, pieces of 147"
        final double secs = math.max(1, sendTime.elapsedMilliseconds) / 1000; // 2.7
        Constants.addPropLog("upload: ${bytes.length} bytes in ${secs.toStringAsFixed(1)} s, " // 2.7
            "${(bytes.length / 1024 / secs).toStringAsFixed(1)} KB/s, pieces of $divs"); // 2.7
      } // 2.7
      } finally { // 2.7
        await _uploadPriority(false); // 2.7 back to normal Bluetooth timing
      } // 2.7

      pr.update(
        message: "Pattern Uploaded Successfully\n",
        progressWidget: Container(
            padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
        maxProgress: 100.0,
        progressTextStyle: TextStyle(
            color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
        messageTextStyle: TextStyle(
            color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w600),
      );

      final directory = await getApplicationDocumentsDirectory();
      //     pattern.copySync(directory.path+"/"+Constants.PATTERN_DIRECTORY+"/"+Constants.PATTERNS_ON_HOOP+"/"+p.basename(pattern.path));
      pattern.copySync(directory.path +
          "/" +
          Constants.chipid_patterns_directory +
          "/" +
          p.basename(pattern.path));

      print(directory.path +
          "/" +
          Constants.chipid_patterns_directory +
          "/" +
          p.basename(pattern.path));

      patterns_on_hoop.add(filenameb);
      if (!alreadyOnProp && Constants.propPatternCount >= 0) Constants.propPatternCount++; // 2.7 keep the count current
      // copy file over to patterns on hoop.

      saveStringList(Constants.chipid_patterns_string, patterns_on_hoop);

      pr.hide().then((isHidden) {
        print(isHidden);
      });
      setState(() {});
    } else {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          // return object of type Dialog
          return AlertDialog(
            title: new Text("Warning"),
            content: new Text(propFull // 2.7
                ? "The prop is full (${Constants.MAX_PROP_PATTERNS} patterns). Delete some patterns and try again." // 2.7
                : "There's no space left on the prop. Remove some patterns and try again."),  // 2.7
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
    }

    if (mounted) setState(() {});
    return true;
  }

  /// 2.7 A dragon on its gyro is connected: Speed is hidden, and sent as 100%.
  bool get _speedHidden => connect && Constants.dragonOnGyro(); // 2.7

  Future load_sequence() async {
    List jsonList = [];
    List jsonListRow = [];

// switch percent for 0-20 for pattern speed.

    print(json.encode(sequence));

    /// Show progress of pattern being uploaded and upload pattern here
    ///
    /// Need to check for which patterns arent on the hoop and then drive space and upload.
    ///
    jsonList = [];
    jsonListRow = [];

    for (int i = 0; i < sequence.length; i++) {
      //   print ("i is");
      //         print (i);
      ////          print ("sequence[i].length");
      //      print (sequence[i].length);
      Map jsonListRow = new Map();

      for (int j = 0; j < sequence[i].length; j++) {
        //   print ("j is");
        //   print (j);
        switch (j) {

          //     sequenceRow.add(jsonData1["file"]);
          //     sequenceRow.add(jsonData1["lfile"]);
          //     sequenceRow.add(jsonData1["time"]);
          //     sequenceRow.add(jsonData1["brightness"]);
          //     sequence.add(sequenceRow);
          case 0:
            jsonListRow[0] = sequence[i][0];
            break;
          case 1:
            jsonListRow[1] = sequence[i][1];
            break;
          case 2:
            jsonListRow[2] = sequence[i][2];
            break;
          case 3:
            jsonListRow[3] = sequence[i][3];
            break;
          case 4:
            jsonListRow[4] = sequence[i][4];
            break;
        }
        //print(sequence[i][j]);
      }
      jsonList.add(jsonListRow);
    }
    print(json.encode(sequence));
    // dont save before upload!         currentSeqFile.writeAsStringSync(json.encode(sequence));
    File tmp_sequence = File(myApplicationDocumentsDirectory +
        "/" +
        Constants.TMP_DIRECTORY +
        "/" +
        "sequence.tmp");
    final bool wholeSecondsOnly = !_seqTimeFractions(); // 2.7 older firmware reads whole seconds only
    bool roundedTimes = false; // 2.7
    final List toSend = [ // 2.7 a copy; the sequence itself keeps its own speeds and times
      for (final List r in sequence) // 2.7
        [for (int k = 0; k < r.length; k++) (_speedHidden && k == 4) ? "100%" : r[k]] // 2.7 speeds go as 100% when hidden, as before
    ]; // 2.7
    if (wholeSecondsOnly) { // 2.7
      for (final List r in toSend) { // 2.7
        final double? t = r.length > 2 ? double.tryParse('${r[2]}') : null; // 2.7
        if (t != null && t != t.roundToDouble()) { // 2.7 e.g. 1.5 -> 2, 0.25 -> 1
          r[2] = '${math.max(1, t.round())}'; // 2.7
          roundedTimes = true; // 2.7
        } // 2.7
      } // 2.7
    } // 2.7
    if (roundedTimes && mounted) { // 2.7
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar( // 2.7
          content: Text("This prop's firmware plays whole seconds only, so times " // 2.7
              "with fractions were rounded. Update the firmware to 2.7.041 or later."), // 2.7
          duration: Duration(seconds: 6))); // 2.7
    } // 2.7
    tmp_sequence.writeAsStringSync(json.encode(toSend)); // 2.7 was: the sequence, or a copy with speeds at 100%
    Voice.say("Sending sequence " // 2.7 Voice
        "${current_sequence_filename.isEmpty ? '' : p.basenameWithoutExtension(current_sequence_filename).replaceAll('_', ' ')}, "
        "${sequence.length} ${sequence.length == 1 ? 'pattern' : 'patterns'}");
    upload_sequence(tmp_sequence);
  }

  Future pattandseq(List patterns_to_upload) async {
    await load_all_patterns(patterns_to_upload);
    await Future.delayed(Duration(milliseconds: 500));
    Constants.sequence_changed = false;
    await load_sequence();
  }

  String _uploadBatch = ""; // 2.7 e.g. " (2 of 5)" while several patterns are sent together

  Future load_all_patterns(List patterns_to_up) async {
    List files_list_downloaded = [];
    files_list_downloaded =
        await loadStringList(Constants.files_list_downloaded);

    final List<String> notFound = [];
    for (int pattern = 0; pattern < patterns_to_up.length; pattern++) {
      print("looking for ");
      print(patterns_to_up.elementAt(pattern));
      bool uploaded = false;

      for (int i = 0; i < files_list_downloaded.length; i++) {
        //  print (p.basename(files_list_downloaded.elementAt(i)));

        if (p.basename(files_list_downloaded.elementAt(i)) ==
            patterns_to_up.elementAt(pattern) + ".bmp") {
          // print("***************************");
          //    print (files_list_downloaded.elementAt(i));
          final directory = await getApplicationDocumentsDirectory();

          File toUpload = new File(directory.path +
              "/" +
              Constants.PATTERN_DIRECTORY +
              "/" +
              files_list_downloaded.elementAt(i));
          print(toUpload.path);

          await Future.delayed(Duration(milliseconds: 500));
          _uploadBatch = patterns_to_up.length > 1 ? " (${pattern + 1} of ${patterns_to_up.length})" : ""; // 2.7
          await upload_pattern(toUpload);
          _uploadBatch = ""; // 2.7
          uploaded = true;

          break;
        }
      }

      // Not a downloaded pattern (e.g. one from My Patterns or the image
      // editor): use the file the sequence row points at.
      if (!uploaded) {
        final File? own = await _sequencePatternFile(patterns_to_up.elementAt(pattern));
        if (own != null) {
          print("uploading " + own.path);
          await Future.delayed(Duration(milliseconds: 500));
          _uploadBatch = patterns_to_up.length > 1 ? " (${pattern + 1} of ${patterns_to_up.length})" : ""; // 2.7
          await upload_pattern(own);
          _uploadBatch = ""; // 2.7
        } else {
          notFound.add(patterns_to_up.elementAt(pattern).toString());
        }
      }
    }

    if (notFound.isNotEmpty && mounted) {
      await showDialog(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: const Text("Patterns not found"),
          content: Text(
              "These patterns couldn't be found on your phone, so they weren't sent to the prop:\n\n" +
                  notFound.join("\n")),
          actions: <Widget>[
            FlatButton(
              child: const Text("OK"),  // 2.7
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );
    }
  }

  /// The pattern file for the sequence row named [name]: its path is
  /// relative to the patterns folder (or, for patterns on the prop, to the
  /// app's documents folder). Falls back to searching the patterns folder.
  Future<File?> _sequencePatternFile(String name) async {
    final directory = await getApplicationDocumentsDirectory();
    final String patternsDir =
        directory.path + "/" + Constants.PATTERN_DIRECTORY;
    for (final row in sequence) {
      if (row[0].toString() != name) continue;
      final String rel = row[1].toString();
      for (final String path in [patternsDir + "/" + rel, directory.path + "/" + rel]) {
        final f = File(path);
        if (f.existsSync()) return f;
      }
    }
    final dir = Directory(patternsDir);
    if (dir.existsSync()) {
      for (final e in dir.listSync(recursive: true)) {
        if (e is File && p.basename(e.path) == name + ".bmp") return e;
      }
    }
    return null;
  }

  Future<bool> upload_file(File uploadfile) async {
    var formData = FormData();
    Dio dio = new Dio();

    formData.files.add(MapEntry(
        "upfile",
        await MultipartFile.fromFile(uploadfile.path,
            filename: p.basename(uploadfile.path))));

    var response = await dio.post('http://www.ledhoop.co.uk/post_image.php',
        data: formData);
    print("resp is");
    print(response);

    showDialog(
      context: context,
      builder: (BuildContext context) {
        // return object of type Dialog
        return AlertDialog(
          title: new Text("Thanks"),
          content: new Text(
              "Your pattern has been sent. It will be checked and added to the pattern store soon."),  // 2.7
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
    return true;
  }

  Future<bool> upload_sequence(File sequence) async {
    String filename = sequence.path;
    print("Uploading $filename");

    String filenameb = p.basename(sequence.path);
    if (filenameb.indexOf(".") > 0) {
      filenameb = filenameb.substring(0, filenameb.indexOf("."));
    }

    Uint8List bytes = Uint8List(0);
    await sequence.readAsBytes().then((value) {
      bytes = Uint8List.fromList(value);
      print('reading of bytes is completed');
    }).catchError((onError) {
      print(
          'Exception Error while reading data from path:' + onError.toString());
    });
    print("file size is");
    print(bytes.length);

    // need to check for space on drive first.
    // 2.7 Not enough room left on the prop to save the sequence: say so and
    // 2.7 offer to go and remove a pattern first. A file takes at least one 4 KB block.
    final int seqNeeds = bytes.length + 4096; // 2.7
    if (drive_space < seqNeeds && mounted) { // 2.7
      final String? choice = await showDialog<String>( // 2.7
        context: context,
        barrierDismissible: false,
        builder: (BuildContext c) => AlertDialog(
          title: const Text("The prop's storage is full"),
          content: Text(
              "There isn't room on the prop to save this sequence "
              "(about ${(seqNeeds / 1024).ceil()} KB needed, ${drive_space ~/ 1024} KB free).\n\n"
              "Remove a pattern from the prop first: Patterns › Patterns on Prop, "
              "then switch a pattern off or delete it. Then press Run on prop again."),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(c).pop('anyway'),
                child: const Text('Send anyway')),
            TextButton(
                onPressed: () => Navigator.of(c).pop('cancel'),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.of(c).pop('remove'),
                child: const Text('Remove a pattern')),
          ],
        ),
      ); // 2.7
      if (choice != 'anyway') { // 2.7
        Constants.sequence_changed = true; // 2.7 not on the prop yet
        if (choice == 'remove' && mounted) { // 2.7 open Patterns on Prop
          onTabTapped(0);
          currentPatternDirectory = Constants.PATTERNS_ON_HOOP;
          setState(() {});
        }
        return false; // 2.7
      } // 2.7
    } // 2.7

    ProgressDialog pr;
    //  pr = new ProgressDialog(context);
    pr = new ProgressDialog(context,
        type: ProgressDialogType.Download,
        isDismissible: false,
        showLogs: true);

    pr.style(
        message: 'Preparing Sequence...',
        borderRadius: 10.0,
        backgroundColor: AppColors.surface,
        progressWidget: CircularProgressIndicator(),
        elevation: 10.0,
        progress: 0.0,
        maxProgress: 100.0,
        progressTextStyle: TextStyle(
            color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
        messageTextStyle: TextStyle(
            color: AppColors.text, fontSize: 15.0, fontWeight: FontWeight.w600));

    pr.show();

    await Future.delayed(Duration(milliseconds: 50)); // 2.7 was Constants.s10delay (500 ms): just lets the dialog appear

    String bytessize = bytes.length.toString();

    List<int> filesize = [];

    filesize.add(61);
    for (int f = 0; f < bytessize.length; f++) {
      filesize.add(bytessize.codeUnitAt(f));
    }

    await bleCharacteristic?.write(filesize).timeout(new Duration(seconds: 3),
        onTimeout: () {
      pr.update(
        message: " Sequence failed to update\n",
        progressWidget: Container(
            padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
        maxProgress: 100.0,
        progressTextStyle: TextStyle(
            color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
        messageTextStyle: TextStyle(
            color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w600),
      );
      pr.hide().then((isHidden) {
        print(isHidden);
      });

      showDialog(
        context: context,
        builder: (BuildContext context) {
          // return object of type Dialog
          return AlertDialog(
            title: new Text("Warning"),
            content: new Text(
                "Couldn't send the sequence: the prop stopped answering over Bluetooth. Move closer, restart the app and reconnect."),  // 2.7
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
    }).catchError((onError) {
      print('Exception Error while uploading sequence:' + onError.toString());
      pr.hide().then((isHidden) {
        print(isHidden);
      });
      showDialog(
        context: context,
        builder: (BuildContext context) {
          // return object of type Dialog
          return AlertDialog(
            title: new Text("Warning"),
            content: new Text(
                "Couldn't send the sequence: the prop stopped answering over Bluetooth. Move closer, restart the app and reconnect."),  // 2.7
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
    });

    await Future.delayed(Duration(milliseconds: 100)); // 2.7 was 500 + 2000 ms; the prop is ready once it has confirmed the size

    final int mtuNow = device?.mtuNow ?? 23; // 2.7 what the phone and prop agreed
    final int divs = math.min(147, // 2.7 sequences: never more than 147; was ble_upload_packet_size
        math.min(Constants.ble_upload_packet_size, math.max(20, mtuNow - 3))); // 2.7

    int segments = bytes.length ~/ divs;
    int remainder = bytes.length % divs;

    print("segments is $segments,remainder is $remainder");

    //  final mtu = await device.mtu.first;

    int fileplace = 0;
    List<int> send = [];
    // send.add(62);
    int f = 0;
    for (f = 0; f < bytes.length; f++) {
      //int i=bytes.elementAt(f);
      //  print ("Byte at $f is $i");

      if (fileplace >= divs) {
        await bleCharacteristic?.write(send).timeout(new Duration(seconds: 3),
            onTimeout: () {
          pr.update(
            message: " Sequence failed to write - timeout\n",
            progressWidget: Container(
                padding: EdgeInsets.all(8.0),
                child: CircularProgressIndicator()),
            maxProgress: 100.0,
            progressTextStyle: TextStyle(
                color: AppColors.text,
                fontSize: 13.0,
                fontWeight: FontWeight.w400),
            messageTextStyle: TextStyle(
                color: AppColors.text,
                fontSize: 13.0,
                fontWeight: FontWeight.w600),
          );
          pr.hide().then((isHidden) {
            print(isHidden);
          });

          showDialog(
            context: context,
            builder: (BuildContext context) {
              // return object of type Dialog
              return AlertDialog(
                title: new Text("Warning"),
                content: new Text(
                    "Couldn't send the sequence: the prop stopped answering over Bluetooth. Move closer, restart the app and reconnect."),  // 2.7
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
        }).catchError((onError) {
          print(
              'Exception Error while uploading sequence:' + onError.toString());
          pr.hide().then((isHidden) {
            print(isHidden);
          });
          showDialog(
            context: context,
            builder: (BuildContext context) {
              // return object of type Dialog
              return AlertDialog(
                title: new Text("Warning"),
                content: new Text(
                    "Couldn't send the sequence: the prop stopped answering over Bluetooth. Move closer, restart the app and reconnect."),  // 2.7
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
        });

        send = [];
        fileplace = 1;
        send.add(bytes.elementAt(f));
        pr.update(
          progress: (((f / segments) / divs) * 100).round().toDouble(),
          message: "Uploading Sequence.....",
          progressWidget: Container(
              padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
          maxProgress: 100.0,
          progressTextStyle: TextStyle(
              color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
          messageTextStyle: TextStyle(
              color: AppColors.text, fontSize: 15.0, fontWeight: FontWeight.w600),
        );
      } else {
        send.add(bytes.elementAt(f));
        //print ("Adding Byte $i at $fileplace");
        fileplace++;
      }
    }

    // send remainder
    //   send.add(bytes.elementAt(f));
    await bleCharacteristic?.write(send);

    pr.hide().then((isHidden) {
      print(isHidden);
    });
    return true;
  }

  _navigateAndDisplaySelection(
      BuildContext context, List send, String sequence_file_name) async {
    // Navigator.push returns a Future that completes after calling
    // Navigator.pop on the Selection Screen.
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
          builder: (context) => LoadSaveSequence(send, sequence_file_name)),
    );

    if (result != null) {
      current_sequence_filename = p.basename(result);

      File seq = File(result);
      var sl1 = json.decode(seq.readAsStringSync());

      print(sl1.runtimeType);
      print(sl1);

      sequence = [];

      for (int i = 0; i < sl1.length; i++) {
        sequence.add(sl1[i]);
      }

      setState(() {});
    }
  }

  /// The file the current sequence is saved in (the same one Save writes).
  File _sequenceFile() => File(myApplicationDocumentsDirectory +
      "/" +
      Constants.SEQUENCE_DIRECTORY +
      "/" +
      p.basename(current_sequence_filename));

  /// True if the sequence on screen differs from its saved file.
  bool _sequenceUnsaved() {
    try {
      if (myApplicationDocumentsDirectory == "") return false; // not loaded yet
      final f = _sequenceFile();
      String? savedJson;
      if (f.existsSync()) {
        savedJson = f.readAsStringSync();
      } else if (p.basename(current_sequence_filename) ==
          p.basename(Constants.SAMPLE_SEQUENCE_FILENAME)) {
        savedJson = Constants.SAMPLE_SEQUENCE_JSON; // the built-in sample
      }
      if (savedJson == null) return sequence.isNotEmpty; // new, never saved
      return json.encode(json.decode(savedJson)) != json.encode(sequence);
    } catch (_) {
      return false; // can't tell: don't stop the user leaving
    }
  }

  /// Before leaving this page or the app: if the sequence has unsaved
  /// changes, asks Save / Don't save / Cancel. True = go ahead and leave.
  Future<bool> _okToLeaveSequence() async {
    if (!_sequenceUnsaved() || !mounted) return true;
    final name = p.basename(current_sequence_filename);
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Save this sequence first?'),
        content: Text(
            'The sequence "$name" has changes that are not saved. If you leave without saving, they will be lost.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop('cancel'),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.of(context).pop('discard'),
              child: const Text("Don't save")),
          TextButton(
              onPressed: () => Navigator.of(context).pop('save'),
              child: const Text('Save')),
        ],
      ),
    );
    if (choice == 'discard') return true;
    if (choice != 'save') return false;
    try {
      // Same as Save on the Load / save sequences page
      _sequenceFile().writeAsStringSync(json.encode(sequence));
      await saveDataString(Constants.CURRENT_SEQUENCE, _sequenceFile().path); // 2.7 the one to open next time
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not save the sequence: $e')));
      }
      return false;
    }
  }

  bool myInterceptor(bool stopDefaultButtonEvent, RouteInfo info) {
    if (stopDefaultButtonEvent) return false; // already handled (the image editor asks about saving)
    print("BACK BUTTON!"); // Do some stuff.
    print(currentPatternDirectory);
    /*  if (currentPatternDirectory!="" && _currentIndex==0)
   {
    //Navigator.of(context).pop();
    currentPatternDirectory="";
   // setState(() {
       
    //  });
     // return true;

   }
   else
   {
     */
    if (currentPatternDirectory == "" && _currentIndex == 0) {
      if (ModalRoute.of(context)?.isCurrent ?? false) {
        // Leaving this page: ask about an unsaved sequence first
        _okToLeaveSequence().then((ok) {
          if (ok && mounted) Navigator.of(context).pop();
        });
        return true;
      }
      Navigator.of(context).pop();
      //   currentPatternDirectory="";
      // setState(() {

      //  });
    }
    //}
/*
  if (_currentIndex>0)
  {
      _currentIndex=0;
     // setState(() {
     //  return true;
     // });
  }
*/
    return true;
  }

  @override
  void initState() {
    // This is the proper place to make the async calls
    // This way they only get called once

    // During development, if you change this code,
    // you will need to do a full restart instead of just a hot reload

    // You can't use async/await here,
    // We can't mark this method as async because of the @override

    _controller = ScrollController(initialScrollOffset: 0);
    Voice.load(); // 2.7 Voice: read the Speak / Listen switches
    _controller.addListener(_scrollListener);
    //ScrollController();

    super.initState();
    BackButtonInterceptor.add(myInterceptor);

    _asyncAction().then((result) {
      // If we need to rebuild the widget with the resulting data,
      // make sure to use `setState`
      if (!mounted) return;
      setState(() {
        _currentIndex = 0;
        _result = result;
      });
    });
  }

  /// Listen for the prop dropping off Bluetooth (out of range, switched off,
  /// flat battery) and tell the user.
  void _watchConnection(BluetoothDevice dev) {
    _propConnected = true;
    _connSub?.cancel();
    _connSub = dev.connectionState.listen((state) {
      if (!mounted) return;
      if (state == BluetoothConnectionState.connected) {
        if (!_propConnected) setState(() => _propConnected = true);
      } else if (state == BluetoothConnectionState.disconnected &&
          _propConnected) {
        setState(() => _propConnected = false);
        _samplesAskedFor = ""; // 2.7 "Not now": ask again on the next connection
        if (!_reconnecting && !Constants.updateInProgress) _showDisconnectedDialog(); // 2.7 not while an update is finishing
      }
    });
  }

  /// Pop-up for a prop that hasn't been set up yet (still named "my Prop").
  void _offerFirstSetup() {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Set up your prop'),
          content: const Text(
              "This prop hasn't been set up yet. Give it a name, and choose "
              'the prop type and number of LEDs.'),
          actions: [
            FlatButton(
              child: const Text('Later'),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            RaisedButton(
              child: const Text('Set up now'),
              color: AppColors.orange,
              textColor: AppColors.onAccent,
              onPressed: () {
                Navigator.of(dialogContext).pop();
                Navigator.of(context).push(MaterialPageRoute(
                    builder: (context) => HoopParameters(bleCharacteristic)));
              },
            ),
          ],
        );
      },
    );
  }

  void _showDisconnectedDialog() {
    if (_disconnectDialogOpen || !mounted) return;
    _disconnectDialogOpen = true;
    final String name =
        (device?.platformName.isNotEmpty ?? false) ? device!.platformName : "the prop";
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(children: const [
          Icon(Icons.bluetooth_disabled_rounded,
              color: Color(0xFFFF6B6B), size: 26),
          SizedBox(width: 10),
          Expanded(child: Text("Prop disconnected")),
        ]),
        content: Text(
            "Lost the Bluetooth connection to $name. It may be out of range, switched off or out of battery."),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text("OK"),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              _reconnect();
            },
            icon: const Icon(Icons.bluetooth_searching_rounded),
            label: const Text("Reconnect"),
          ),
        ],
      ),
    ).whenComplete(() => _disconnectDialogOpen = false);
  }

  /// Try to get the prop back: reconnect, find its services again and
  /// restart listening for its messages.
  Future<void> _reconnect() async {
    final BluetoothDevice? dev = device;
    if (dev == null || _reconnecting) return;
    _reconnecting = true;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
        const SnackBar(content: Text("Reconnecting to the prop…")));
    try {
      await dev.connect(
          autoConnect: false, timeout: const Duration(seconds: 12));
      final services = await dev.discoverServices();
      final Guid uartService = Guid("6e400001-b5a3-f393-e0a9-e50e24dcca9e");
      final Guid uartTx = Guid("6e400002-b5a3-f393-e0a9-e50e24dcca9e");
      final Guid uartRx = Guid("6e400003-b5a3-f393-e0a9-e50e24dcca9e");
      for (final service in services) {
        for (final ch in service.characteristics) {
          if (ch.serviceUuid != uartService) continue;
          if (ch.uuid == uartTx) bleCharacteristic = ch;
          if (ch.uuid == uartRx) bleCharacteristicRX = ch;
        }
      }
      await _waitingBLEChars();
      if (!mounted) return;
      setState(() => _propConnected = true);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
          const SnackBar(content: Text("Prop reconnected")));

      // Ask for the prop's details again (as on first connect), so a prop
      // that was just reset, and so is back to "my Prop", gets the
      // "Set up your prop" pop-up.
      _needsSetup = false;
      _defaultName = false;
      _setupOffered = false;
      try {
        await bleCharacteristic?.write([0x71, 0x70]); // 'qp' = send prop details
      } catch (e) {
        print("Couldn't ask for prop details: $e");
      }
    } catch (e) {
      print("Reconnect failed: $e");
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(const SnackBar(
          content: Text(
              "Couldn't reconnect. Check the prop is on and close by, then try again.")));
    } finally {
      _reconnecting = false;
    }
  }

  /// 2.7 A pattern row inside a folder, as a card. The row is: name, picture,
  /// the "On prop" switch (not on every page), then the action buttons.
  Widget _tidyPatternRow(Widget w) { // 2.7
    if (w is! Row || w.children.length < 2) return w; // 2.7
    final kids = w.children; // 2.7
    bool deletes(Widget k) => k is GestureDetector && k.child is PatternActionIcon && (k.child as PatternActionIcon).danger; // 2.7
    final buttons = [for (final k in kids.skip(2)) if (k is! Switch) k]; // 2.7
    return PatternCard( // 2.7
      name: kids[0], // 2.7
      picture: kids[1], // 2.7
      onProp: kids.whereType<Switch>().firstOrNull, // 2.7
      actions: [...buttons.where((k) => !deletes(k)), ...buttons.where(deletes)], // 2.7 Delete always last
    ); // 2.7
  } // 2.7

  /// Small icon-over-label button used on the sequences page.
  Widget _seqAction(IconData icon, String label, VoidCallback onTap) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(
          color: AppColors.surfaceRaised,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: AppColors.orange, size: 22),
                  const SizedBox(height: 4),
                  // Room for two lines on every tile so they stay the same
                  // height (e.g. "Load / Save").
                  SizedBox(
                    height: 30,
                    child: Center(
                      child: Text(label,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          style: heading(size: 11.5, colour: AppColors.text)
                              .copyWith(height: 1.15)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    BackButtonInterceptor.remove(myInterceptor);
    _rxSubscription?.cancel();
    _connSub?.cancel();
    if (connect && _result != "boot") { // 2.7 connecting failed or was cancelled: don't leave it half open
      device?.disconnect(queue: false).catchError((e) { // 2.7
        print("Couldn't drop the failed connection: $e"); // 2.7
      }); // 2.7
    } // 2.7
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    //List<BluetoothService> services = _asyncAction();
    // _asyncAction();

    WidgetsBinding.instance.addPostFrameCallback((_) {});
    // ScrollController _controller = new ScrollController( initialScrollOffset: _rowlistposition);

    if (_result == null) {
      // This is what we show while we're connecting / loading.
      final String propLabel = (connect &&
              device != null &&
              device!.platformName.isNotEmpty)
          ? device!.platformName
          : "your prop";
      return Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 180,
                    height: 180,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        const SpinKitRipple(
                          color: AppColors.cyan,
                          size: 180,
                          borderWidth: 4,
                        ),
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.surface,
                            border: Border.all(color: AppColors.cyan, width: 2),
                          ),
                          child: Icon(
                              connect
                                  ? Icons.bluetooth_searching_rounded
                                  : Icons.hourglass_top_rounded,
                              color: AppColors.cyan,
                              size: 38),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    connect ? "Connecting to $propLabel" : "Getting things ready",
                    textAlign: TextAlign.center,
                    style: heading(size: 24, colour: AppColors.text),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    connect
                        ? "Reading the prop's settings and patterns. This usually takes a few seconds."
                        : "Loading your patterns and sequences.",
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: AppColors.mutedText, fontSize: 15, height: 1.4),
                  ),
                  const SizedBox(height: 40),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text("Cancel and try again"),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.orange,
                      side: const BorderSide(color: AppColors.orange),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                      textStyle: heading(size: 15),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      if (_result == "boot") {
        //  bool isSwitched = true;

        Widget _tabbedPages1(dynamic bleCharacteristic, int _currentIndex) {
          List<Widget> rowlist = [];

          switch (_currentIndex) {
            case 0:
              {
                if (currentPatternDirectory == "") {
                  _rowlistposition = 0;
                  print("setting offset to 0");

                  ListPatternDirectories();

                  if (found_folders == false) {
                    return Container(
                      decoration: BoxDecoration(color: AppColors.background),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '''     Building Pattern Folders

                ''',
                              style: TextStyle(
                                  fontSize: 14,
                                  fontStyle: FontStyle.normal,
                                  color: AppColors.text),
                            ),
                            SpinKitFadingCircle(
                              color: AppColors.orange,
                              size: 50.0,
                            )
                          ],
                        ),
                      ),
                    );
                  } else {
                    List folderlist = [];
                    List contents = list_dir.listSync();
                    for (var fileOrDir in contents) {
                      if (fileOrDir is Directory &&
                          p.basename(fileOrDir.path) != "sequences") {
                        //            print ("is a ");
                        //          print(fileOrDir.path);
                        print(fileOrDir.path);
                        folderlist.add(fileOrDir);
                      }
                    }

                    rowlist.add(Card( // 2.7 search every folder by name
                      child: ListTile( // 2.7
                        leading: const Icon(Icons.search_rounded, // 2.7
                            color: AppColors.cyan, size: 32), // 2.7
                        title: const Text('Search', // 2.7
                            style: TextStyle(fontSize: 16)), // 2.7
                        subtitle: const Text('Find a pattern by name'), // 2.7
                        trailing: const Icon(Icons.chevron_right_rounded, // 2.7
                            color: AppColors.mutedText), // 2.7
                        onTap: _openSearch, // 2.7
                      ), // 2.7
                    )); // 2.7

                    for (int i = 0; i < folderlist.length; i++) {
                      String directoryName = p.basename(folderlist[i].path);

                      // Special folders get their own icon; the rest a folder.
                      IconData folderIcon = Icons.folder_rounded;
                      Color folderColour = AppColors.orange;
                      if (directoryName == Constants.MY_PATTERNS) {
                        folderIcon = Icons.star_rounded;
                        folderColour = AppColors.cyan;
                      } else if (directoryName ==
                          Constants.PATTERNS_ON_HOOP) {
                        folderIcon = Icons.memory_rounded;
                        folderColour = AppColors.cyan;
                      } else if (directoryName ==
                          Constants.RECENTLY_DOWNLOADED) {
                        folderIcon = Icons.download_rounded;
                        folderColour = AppColors.cyan;
                      }

                      rowlist.add(Card(
                        child: ListTile(
                          leading: Icon(folderIcon,
                              color: folderColour, size: 32),
                          title: Text(directoryName.replaceAll("_", " "),
                              style: const TextStyle(fontSize: 16)),
                          trailing: const Icon(Icons.chevron_right_rounded,
                              color: AppColors.mutedText),
                          onTap: () {
                            currentPatternDirectory = directoryName;
                            setState(() {});
                          },
                        ),
                      ));
                    }
                    Container c = Container(
                        child: SingleChildScrollView(
                            child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: rowlist,
                    )));

                    return c;
                  }
                } else {
                  listPatternFiles(currentPatternDirectory);

                  if (found_patterns == false) {
                    return Container(
                      decoration: BoxDecoration(color: AppColors.background),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '''     Building Pattern List

  ''',
                              style: TextStyle(
                                  fontSize: 14,
                                  fontStyle: FontStyle.normal,
                                  color: AppColors.text),
                            ),
                            SpinKitFadingCircle(
                              color: AppColors.orange,
                              size: 50.0,
                            )
                          ],
                        ),
                      ),
                    );
                  } else {
                    var imageslist = List<dynamic>.filled(20, null);

                    imageslist[0] = "fabricbl";
                    imageslist[1] = "spiral";
                    imageslist[2] = "mooncake";
                    imageslist[3] = "SM_sine";
                    imageslist[4] = "a62";
                    imageslist[5] = "burst_blue_sun";
                    imageslist[6] = "flake1";
                    imageslist[7] = "sacred_honeycomb_teal";
                    imageslist[8] = "zbears2";
                    imageslist[9] = "chaser_sparkle";

                    imageslist[10] = "science_rbw_waveform";
                    imageslist[11] = "greek_rainbow_01";
                    imageslist[12] = "element_flames_blue_2";
                    imageslist[13] = "flower_of_life_rainbow_1";
                    imageslist[14] = "arrow_blue_green";
                    imageslist[15] = "burst_flower_rbw";
                    imageslist[16] = "cretan_meander_rbw";
                    imageslist[17] = "element_lightning_sunset";
                    imageslist[18] = "snowfall";
                    imageslist[19] = "stars_grad_sunset_sparkle";

                    var imagelistloc = List<dynamic>.filled(20, null); // 2.7 cut to fabricbl only below, for firmware 2.7.007+

                    imagelistloc[0] = "Fabrics/fabricbl.bmp";
                    imagelistloc[1] = "Fabrics/spiral.bmp";
                    imagelistloc[2] = "Fabrics/mooncake.bmp";
                    imagelistloc[3] = "Motion/SM_sine.bmp";
                    imagelistloc[4] = "Fabrics/a62.bmp";
                    imagelistloc[5] = "Psychedelics/burst_blue_sun.bmp";
                    imagelistloc[6] = "Pictures/flake1.bmp";
                    imagelistloc[7] = "Textures/sacred_honeycomb_teal.bmp";
                    imagelistloc[8] = "Pictures/zbears2.bmp";
                    imagelistloc[9] = "Chasers/chaser_sparkle.bmp";

                    imagelistloc[10] = "Strobes/science_rbw_waveform.bmp";
                    imagelistloc[11] = "Rainbows/greek_rainbow_01.bmp";
                    imagelistloc[12] = "Strobes/element_flames_blue_2.bmp";
                    imagelistloc[13] = "Rainbows/flower_of_life_rainbow_1.bmp";
                    imagelistloc[14] = "Rainbows/arrow_blue_green.bmp";
                    imagelistloc[15] = "Pictures/burst_flower_rbw.bmp";
                    imagelistloc[16] = "Rainbows/cretan_meander_rbw.bmp";
                    imagelistloc[17] = "Strobes/element_lightning_sunset.bmp";
                    imagelistloc[18] = "Motion/snowfall.bmp";
                    imagelistloc[19] = "Pictures/stars_grad_sunset_sparkle.bmp";
                    if (_onlyFabricBuiltIn()) { // 2.7 firmware 2.7.007+: only !00fabricbl is built in
                      imageslist = imageslist.sublist(0, 1);
                      imagelistloc = imagelistloc.sublist(0, 1);
                    }

                    //      current_sequence_json = json.decode(sequenceJson);

                    rowlist.add(new Row(children: [
                      Container(
                        height: 5,
                        child: Text(""),
                      ),
                    ]));

                    if (currentPatternDirectory == Constants.PATTERNS_ON_HOOP && // 2.7 say what each column does
                        patternlist.isNotEmpty) {
                      rowlist.add(_patternsHint('Tap a pattern to play it. Switch it off to take it off the prop.')); // 2.7 was column headings
                    }

                    //list_dir.list(recursive: true, followLinks: false)
                    //  .listen((FileSystemEntity entity)
                    int pl = patternlist.length;

                    //  print ("Patterns length = $pl");

                    /* rowlist.add( new Row(
                //  mainAxisAlignment: MainAxisAlignment.center,
                children: [
                                GestureDetector(
                    onTap: () {
                      currentPatternDirectory="";
                      setState(() {
                        
                      });
                      
                    },
                    child:
                  Container(
                          width: 64,  // 2.7
                          child: Image.asset('assets/images/return.gif',
                              height: 40.0),
                        )
                
                  ),
                      
                ]
            ));
  */
                    for (int i = 0; i < patternlist.length; i++) {
                      String filename = p.basename(patternlist[i].path);
                      if (filename.indexOf(".") > 0) {
                        filename = filename.substring(0, filename.indexOf("."));
                      }
                      if (connect && patterns_on_hoop.contains(filename)) {
                        patternSwitch = true;
                      } else {
                        patternSwitch = false;
                      }

//print( patternlist[i]);

                      if (currentPatternDirectory == "My Patterns") {
                        rowlist.add(new Row(
                            //  mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              GestureDetector(
                                onTap: () {
                                  if (!connect) {
                                    Constants.pleaseconnect(context);
                                  } else {
                                    if (patterns_on_hoop.contains(filename)) {
                                      /*          List<int> send = [];
                        send.add(64);
                        for (int f=0;f<filename.length;f++)
                        {
                            send.add(filename.codeUnitAt(f));
                        }
                        bleCharacteristic?.write(send);
                        */
                                      run_pattern(filename);
                                      leds_on = true;
                                    } else {
                                      showDialog(
                                        context: context,
                                        builder: (BuildContext context) {
                                          // return object of type Dialog
                                          return AlertDialog(
                                            title: new Text("Warning"),
                                            content: new Text(
                                                "This pattern isn't on the prop yet. Upload it first, then play it."),  // 2.7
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
                                    }
                                  }
                                },
                                child: Container(
                                  child: Text(filename.replaceAll('_', ' ')), // 2.7 PatternCard sets the width
                                ),
                              ),
                              GestureDetector(
                                  onTap: () {
                                    if (!connect) {
                                      Constants.pleaseconnect(context);
                                    } else {
                                      if (patterns_on_hoop.contains(filename)) {
                                        /*     List<int> send = [];
                        send.add(64);
                        for (int f=0;f<filename.length;f++)
                        {
                            send.add(filename.codeUnitAt(f));
                        }
                      
                        
                        bleCharacteristic?.write(send);
                        */
                                        run_pattern(filename);
                                        leds_on = true;
                                      } else {
                                        showDialog(
                                          context: context,
                                          builder: (BuildContext context) {
                                            // return object of type Dialog
                                            return AlertDialog(
                                              title: new Text("Warning"),
                                              content: new Text(
                                                  "This pattern isn't on the prop yet. Upload it first, then play it."),  // 2.7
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
                                      }
                                    }
                                  },
                                  child: Container(
                                      width: 64,  // 2.7
                                      height: 64, // 2.7 was 50
                                      child:
                                          PatternThumb(patternlist[i], width: 64, height: 64, fit: BoxFit.contain, quarterTurns: 1)  // 2.7 the right way up, as in Sequence
                                      //Image.asset(entity.path,
                                      //  height: 40.0),
                                      )),

                              //Image.file(patternlist[i], width:30)
                              //Image.asset(entity.path,
                              //  height: 40.0),
                              //Image.asset('assets/images/gif/upload.gif'),
                              //Text("Up")
                              Switch(
                                  value: patternSwitch,
                                  onChanged: (value) {
                                    if (!connect) {
                                      Constants.pleaseconnect(context);
                                    } else {
                                      patternSwitch = value;
                                      //  if false then remove
                                      // if true then add.
                                      if (patternSwitch) {
                                        //upload_pattern(patternlist[i]);
                                        upload_pattern_async(patternlist[i]);
                                      } else {
                                        List<int> send = [];
                                        send.add(99);
                                        for (int f = 0;
                                            f < filename.length;
                                            f++) {
                                          send.add(filename.codeUnitAt(f));
                                        }

                                        bleCharacteristic?.write(send);

                                        patterns_on_hoop
                                            .remove(p.basename(filename));
                                        // saveStringList("patterns_on_hoop",patterns_on_hoop);
                                        saveStringList(
                                            Constants.chipid_patterns_string,
                                            patterns_on_hoop);

                                        //  pattern.de(directory.path+"/"+Constants.PATTERN_DIRECTORY+"/"+Constants.PATTERNS_ON_HOOP+"/"+p.basename(pattern.path));
                                        remove_file_from_patterns_on_hoop(
                                            filename);
                                      }

                                      // REMOVED FOR TESTING
                                      //  setState(() {
                                      //   });
                                    }
                                  }),

                              GestureDetector( // 2.7 rename
                                  onTap: () => _renamePattern(patternlist[i]), // 2.7
                                  child: const PatternActionIcon(Icons.edit_outlined, 'Rename')), // 2.7
                              GestureDetector(
                                  onTap: () {
                                    _confirmDelete(patternlist[i]); // 2.7 was: delete_pattern() straight away
                                  },
                                  child: const PatternActionIcon(Icons.delete_outline_rounded, 'Delete', danger: true)), // 2.7 was a bare icon
                              GestureDetector(
                                  onTap: () {
                                    /////////////////////////////////////////////////////////////////////////////
                                    ///                         sequenceRow = [];
                                    /// print ()
                                    ///
                                    ///
                                    print(filename);
                                    sequenceRow = [];
                                    sequenceRow.add(filename);
                                    sequenceRow.add(currentPatternDirectory +
                                        "/" +
                                        filename +
                                        ".bmp");
                                    sequenceRow.add("10");
                                    sequenceRow.add(_sliderLevel); // 2.7 was "5"
                                    sequenceRow.add(Constants.defaultspeed);
                                    sequence.add(sequenceRow);

                                    Constants.sequence_changed = true;
                                    showDialog(
                                      context: context,
                                      builder: (BuildContext context) {
                                        // return object of type Dialog
                                        return AlertDialog(
                                          title: new Text("Pixel Props"),
                                          content: new Text(
                                              "Added \"$filename\" to the sequence (speed ${Constants.defaultspeed})."),  // 2.7
                                          actions: <Widget>[
                                            // usually buttons at the bottom of the dialog
                                            new Container(
                                                child: Row(
                                              children: [
                                                FlatButton(
                                                  child: new Text("OK"),  // 2.7
                                                  onPressed: () {
                                                    print("Pressed ok");

                                                    Navigator.of(context).pop();

                                                    return true;
                                                  },
                                                ),
                                              ],
                                            )),
                                          ],
                                        );
                                      },
                                    );
                                  },
                                  child: const PatternActionIcon(Icons.playlist_add_rounded, 'Add to the sequence')), // 2.7 was a bare icon
                              GestureDetector(
                                  onTap: () {
                                    // delete_pattern(patternlist[i]);
                                    upload_file(patternlist[i]);
                                  },
                                  child: const PatternActionIcon(Icons.cloud_upload_outlined, 'Upload to the website')), // 2.7 was a bare icon
                            ]));
                      } else {
                        if (currentPatternDirectory == "Specials") {
                          rowlist.add(new Row(
                              //  mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  child: Text(filename.replaceAll('_', ' ')), // 2.7 PatternCard sets the width
                                ),
                                Container(
                                    width: 64,  // 2.7
                                    height: 64, // 2.7 was 50
                                    child: PatternThumb(patternlist[i], width: 64, height: 64, fit: BoxFit.contain)  // 2.7
                                    //Image.asset(entity.path,
                                    //  height: 40.0),
                                    )

                                //Image.file(patternlist[i], width:30)
                                //Image.asset(entity.path,
                                //  height: 40.0),
                                //Image.asset('assets/images/gif/upload.gif'),
                                //Text("Up")
                                ,
                                GestureDetector(
                                    onTap: () {
                                      /////////////////////////////////////////////////////////////////////////////
                                      ///                         sequenceRow = [];
                                      /// print ()
                                      ///
                                      ///
                                      print(filename);
                                      sequenceRow = [];
                                      sequenceRow.add("!" + filename);
                                      sequenceRow.add(currentPatternDirectory +
                                          "/" +
                                          filename +
                                          ".bmp");
                                      sequenceRow.add("10");
                                      sequenceRow.add(_sliderLevel); // 2.7 was "5"
                                      sequenceRow.add(Constants.defaultspeed);
                                      sequence.add(sequenceRow);
                                      Constants.sequence_changed = true;
                                      showDialog(
                                        context: context,
                                        builder: (BuildContext context) {
                                          // return object of type Dialog
                                          return AlertDialog(
                                            title: new Text("Pixel Props"),
                                            content: new Text(
                                                "Added \"$filename\" to the sequence (speed ${Constants.defaultspeed})."),  // 2.7
                                            actions: <Widget>[
                                              // usually buttons at the bottom of the dialog
                                              new Container(
                                                  child: Row(
                                                children: [
                                                  FlatButton(
                                                    child: new Text("OK"),  // 2.7
                                                    onPressed: () {
                                                      print("Pressed ok");

                                                      Navigator.of(context)
                                                          .pop();

                                                      return true;
                                                    },
                                                  ),
                                                ],
                                              )),
                                            ],
                                          );
                                        },
                                      );
                                    },
                                    child: const PatternActionIcon(Icons.playlist_add_rounded, 'Add to the sequence')), // 2.7 was a bare icon
                              ]));
                        } else {
                          double screenwidth =
                              MediaQuery.of(context).size.width;

                          int delete_col_width,
                              upload_col_width,
                              addsequence_col_width;

                          if (screenwidth < 360) {
                            delete_col_width = 30;
                            upload_col_width = 30;
                            addsequence_col_width = 30;
                          } else {
                            delete_col_width = 50;
                            upload_col_width = 40;
                            addsequence_col_width = 40;
                          }
                          rowlist.add(new Row(
                              //  mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    if (!connect) {
                                      Constants.pleaseconnect(context);
                                    } else {
                                      if (patterns_on_hoop.contains(filename)) {
                                        print(
                                            "RUNNNNNNNNNNNNNNNNNNNING PATTERN");
                                        /*     List<int> send = [];
                        send.add(64);
                        for (int f=0;f<filename.length;f++)
                        {
                            send.add(filename.codeUnitAt(f));
                        }
                        bleCharacteristic?.write(send);
                        */
                                        run_pattern(filename);
                                        leds_on = true;
                                      } else {
                                        showDialog(
                                          context: context,
                                          builder: (BuildContext context) {
                                            // return object of type Dialog
                                            return AlertDialog(
                                              title: new Text("Warning"),
                                              content: new Text(
                                                  "This pattern isn't on the prop yet. Upload it first, then play it."),  // 2.7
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
                                      }
                                    }
                                  },
                                  child: Container(
                                    child: Text(filename.replaceAll('_', ' ')), // 2.7 PatternCard sets the width
                                  ),
                                ),
                                GestureDetector(
                                    onTap: () {
                                      if (!connect) {
                                        Constants.pleaseconnect(context);
                                      } else {
                                        if (patterns_on_hoop
                                            .contains(filename)) {
                                          /*            List<int> send = [];
                        send.add(64);
                        for (int f=0;f<filename.length;f++)
                        {
                            send.add(filename.codeUnitAt(f));
                        }
                      
                        
                        bleCharacteristic?.write(send);
*/
                                          run_pattern(filename);
                                          leds_on = true;
                                        } else {
                                          showDialog(
                                            context: context,
                                            builder: (BuildContext context) {
                                              // return object of type Dialog
                                              return AlertDialog(
                                                title: new Text("Warning"),
                                                content: new Text(
                                                    "This pattern isn't on the prop yet. Upload it first, then play it."),  // 2.7
                                                actions: <Widget>[
                                                  // usually buttons at the bottom of the dialog
                                                  new FlatButton(
                                                    child: new Text("OK"),  // 2.7
                                                    onPressed: () {
                                                      print("Pressed ok");
                                                      Navigator.of(context)
                                                          .pop();
                                                      return false;
                                                    },
                                                  ),
                                                ],
                                              );
                                            },
                                          );
                                        }
                                      }
                                    },
                                    child: Container(
                                        width: 64,  // 2.7
                                        height: 64, // 2.7 was 50
                                        child: PatternThumb(patternlist[i],  // 2.7
                                            width: 64, height: 64, fit: BoxFit.contain, // 2.7
                                            quarterTurns: currentPatternDirectory == Constants.PATTERNS_ON_HOOP ? 1 : 0)  // 2.7 Patterns on Prop: the right way up
                                        //Image.asset(entity.path,
                                        //  height: 40.0),
                                        )),

                                //Image.file(patternlist[i], width:30)
                                //Image.asset(entity.path,
                                //  height: 40.0),
                                //Image.asset('assets/images/gif/upload.gif'),
                                //Text("Up")
                                Switch(
                                    value: patternSwitch,
                                    onChanged: (value) {
                                      if (!connect) {
                                        Constants.pleaseconnect(context);
                                      } else {
                                        patternSwitch = value;
                                        //  if false then remove
                                        // if true then add.
                                        if (patternSwitch) {
                                          upload_pattern(patternlist[i]);
                                        } else {
                                          List<int> send = [];
                                          send.add(99);
                                          for (int f = 0;
                                              f < filename.length;
                                              f++) {
                                            send.add(filename.codeUnitAt(f));
                                          }

                                          bleCharacteristic?.write(send);

                                          if (currentPatternDirectory == // 2.7 no longer on the prop:
                                              Constants.PATTERNS_ON_HOOP) { // 2.7 take it off this page now
                                            patternlist.remove(patternlist[i]); // 2.7
                                          } // 2.7

                                          patterns_on_hoop
                                              .remove(p.basename(filename));
                                          //       saveStringList("patterns_on_hoop",patterns_on_hoop);
                                          saveStringList(
                                              Constants.chipid_patterns_string,
                                              patterns_on_hoop);

                                          //  pattern.de(directory.path+"/"+Constants.PATTERN_DIRECTORY+"/"+Constants.PATTERNS_ON_HOOP+"/"+p.basename(pattern.path));
                                          remove_file_from_patterns_on_hoop(
                                              filename);
                                        }

                                        //remove to check if upload works.
                                        setState(() {});
                                      }
                                    }),

                                GestureDetector(
                                    onTap: () {
                                      _confirmDelete(patternlist[i]); // 2.7 was: delete_pattern() straight away
                                    },
                                    child: const PatternActionIcon(Icons.delete_outline_rounded, 'Delete', danger: true)), // 2.7 was a bare icon
                                GestureDetector(
                                    onTap: () {
                                      /////////////////////////////////////////////////////////////////////////////
                                      ///                         sequenceRow = [];
                                      /// print ()
                                      ///
                                      ///
                                      ///
                                      ///
                                      print(filename);
                                      sequenceRow = [];
                                      sequenceRow.add(filename);
                                      if (currentPatternDirectory ==
                                          Constants.PATTERNS_ON_HOOP) {
                                        sequenceRow.add(
                                            chipid + "/" + filename + ".bmp");
                                      } else {
                                        sequenceRow.add(
                                            currentPatternDirectory +
                                                "/" +
                                                filename +
                                                ".bmp");
                                      }
                                      sequenceRow.add("10");
                                      sequenceRow.add(_sliderLevel); // 2.7 was "5"
                                      sequenceRow.add(Constants.defaultspeed);
                                      sequence.add(sequenceRow);
                                      Constants.sequence_changed = true;
                                      showDialog(
                                        context: context,
                                        builder: (BuildContext context) {
                                          // return object of type Dialog
                                          return AlertDialog(
                                            title: new Text("Pixel Props"),
                                            content: new Text(
                                                "Added \"$filename\" to the sequence (speed ${Constants.defaultspeed})."),  // 2.7
                                            actions: <Widget>[
                                              // usually buttons at the bottom of the dialog
                                              new Container(
                                                  child: Row(
                                                children: [
                                                  FlatButton(
                                                    child: new Text("OK"),  // 2.7
                                                    onPressed: () {
                                                      print("Pressed ok");

                                                      Navigator.of(context)
                                                          .pop();

                                                      return true;
                                                    },
                                                  ),
                                                ],
                                              )),
                                            ],
                                          );
                                        },
                                      );
                                    },
                                    child: const PatternActionIcon(Icons.playlist_add_rounded, 'Add to the sequence')), // 2.7 was a bare icon
                              ]));
                        }
                      }
                      rowlist.add(new Row(children: [
                        Container(
                          height: 5,
                          child: Text(""),
                        ),
                      ]));
                    }
                    if (currentPatternDirectory == Constants.PATTERNS_ON_HOOP) {
                      rowlist.add(_patternsHint('Built-in patterns. Tap one to play it.')); // 2.7 was column headings
                      for (int i = 0; i < imageslist.length; i++) {
                        rowlist.add(new Row(
                            //  mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              GestureDetector(
                                onTap: () {
                                  if (i < 10) {
                                    bleCharacteristic?.write([i + 48]);
                                  }
                                  if (i > 10) {
                                    int m = i % 10;
                                    int d = i ~/ 10;
                                    bleCharacteristic?.write([d + 48, m + 48]);
                                  }
                                  leds_on = true;
                                },
                                child: Container(
                                  width: 80,
                                  child: Text(
                                      '${imageslist[i]}'.replaceAll("_", " ")),
                                ),
                              ),
                              GestureDetector(
                                  onTap: () {
                                    if (i < 10) {
                                      bleCharacteristic?.write([i + 48]);
                                    }
                                    if (i > 10) {
                                      int m = i % 10;
                                      int d = i ~/ 10;
                                      bleCharacteristic?.write([d + 48, m + 48]);
                                    }
                                    leds_on = true;
                                  },
                                  child: Container(
                                    width: 64,  // 2.7
                                    child: Image.asset(
                                        'assets/images/bmp/${imageslist[i]}.bmp',
                                        height: 64.0, fit: BoxFit.contain), // 2.7 was 40
                                  )),
                              GestureDetector(
                                  onTap: () {
                                    /////////////////////////////////////////////////////////////////////////////
                                    ///                         sequenceRow = [];
                                    /// print ()
                                    ///
                                    ///   if ()
                                    String s = "";
                                    if (i < 10) {
                                      s = "0" + i.toString();
                                    } else {
                                      s = i.toString();
                                    }
                                    ;
                                    print("!" + s.toString() + imageslist[i]);
                                    sequenceRow = [];
                                    sequenceRow.add("!" + s + imageslist[i]);
                                    //      sequenceRow.add("images/bmp/"+imageslist[i]+".bmp");
                                    // sequenceRow.add(current_sequence_json[i][1]);
                                    sequenceRow.add(imagelistloc[i]);

                                    sequenceRow.add("10");
                                    sequenceRow.add(_sliderLevel); // 2.7 was "5"
                                    sequenceRow.add(Constants.defaultspeed);
                                    sequence.add(sequenceRow);
                                    Constants.sequence_changed = true;
                                    showDialog(
                                      context: context,
                                      builder: (BuildContext context) {
                                        // return object of type Dialog
                                        return AlertDialog(
                                          title: new Text("Pixel Props"),
                                          content: new Text(
                                              "Added \"${imageslist[i]}\" to the sequence (speed ${Constants.defaultspeed})."),  // 2.7
                                          actions: <Widget>[
                                            // usually buttons at the bottom of the dialog
                                            new Container(
                                                child: Row(
                                              children: [
                                                FlatButton(
                                                  child: new Text("OK"),  // 2.7
                                                  onPressed: () {
                                                    print("Pressed ok");

                                                    Navigator.of(context).pop();

                                                    return true;
                                                  },
                                                ),
                                              ],
                                            )),
                                          ],
                                        );
                                      },
                                    );
                                  },
                                  child: const PatternActionIcon(Icons.playlist_add_rounded, 'Add to the sequence')), // 2.7 was a bare icon
                            ]));
                      }
                    }
                  }

                  print(_rowlistposition);

                  //     ScrollController _controller = ScrollController(initialScrollOffset: _rowlistposition);

                  print("Setting scroll to : ");
                  print(_rowlistposition);
                  _controller =
                      ScrollController(initialScrollOffset: _rowlistposition);
                  _controller.addListener(_scrollListener);

                  Container cd = Container(
                      child: Column(children: [
                    // Back to the folder list.
                    Row(children: [  // 2.7 room for the Back up button
                    Expanded(child: Align(  // 2.7
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () {
                          currentPatternDirectory = "";
                          setState(() {});
                        },
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: Text(
                            "All folders  ›  " +
                                currentPatternDirectory.replaceAll("_", " "),
                            overflow: TextOverflow.ellipsis,  // 2.7
                            style: const TextStyle(fontSize: 15)),
                      ),
                    )),  // 2.7
                    if (currentPatternDirectory == Constants.MY_PATTERNS)  // 2.7 My Patterns only
                      Padding(  // 2.7
                        padding: const EdgeInsets.only(right: 6),  // 2.7
                        child: OutlinedButton.icon(  // 2.7
                          onPressed: () => backUpMyPatterns(context),  // 2.7
                          icon: const Icon(Icons.backup_rounded, size: 18),  // 2.7
                          label: const Text('Back up'),  // 2.7
                          style: OutlinedButton.styleFrom(  // 2.7
                            foregroundColor: AppColors.orange,  // 2.7
                            side: const BorderSide(color: AppColors.orange),  // 2.7
                            padding: const EdgeInsets.symmetric(horizontal: 10),  // 2.7
                          ),  // 2.7
                        ),  // 2.7
                      ),  // 2.7
                    if (currentPatternDirectory == Constants.MY_PATTERNS)  // 2.7 read a backup back in
                      Padding(  // 2.7
                        padding: const EdgeInsets.only(right: 8),  // 2.7
                        child: OutlinedButton.icon(  // 2.7
                          onPressed: () async {  // 2.7
                            final n = await restoreMyPatterns(context);  // 2.7
                            if (n > 0 && mounted) {  // 2.7
                              setState(() => found_patterns = false); // list the folder again  // 2.7
                            }  // 2.7
                          },  // 2.7
                          icon: const Icon(Icons.settings_backup_restore_rounded, size: 18),  // 2.7
                          label: const Text('Restore'),  // 2.7
                          style: OutlinedButton.styleFrom(  // 2.7
                            foregroundColor: AppColors.cyan,  // 2.7
                            side: const BorderSide(color: AppColors.cyan),  // 2.7
                            padding: const EdgeInsets.symmetric(horizontal: 10),  // 2.7
                          ),  // 2.7
                        ),  // 2.7
                      ),  // 2.7
                    ]),  // 2.7
                    Expanded(
                        child: SingleChildScrollView(
                            controller: _controller,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: rowlist.map(_tidyPatternRow).toList(), // was: rowlist  // 2.7
                            )))
                  ]));

                  // _controller.initialScrollOffset();
                  // _controller.jumpTo(50);

                  return cd;
                }
              }
              break;
            case 1:
              {
                // ****************************** SEQUENCES *************************************************************************************************************

                listSequenceFiles();
                List jsonList = [];
                List jsonListRow = [];

                if (found_sequences == false) {
                  return Container(
                    decoration: BoxDecoration(color: AppColors.background),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '''     Building Sequence Lists

                ''',
                            style: TextStyle(
                                fontSize: 14,
                                fontStyle: FontStyle.normal,
                                color: AppColors.text),
                          ),
                          SpinKitFadingCircle(
                            color: AppColors.orange,
                            size: 50.0,
                          )
                        ],
                      ),
                    ),
                  );
                } else {
                  if (!display_sequence) {
                    print("Display current sequence>>>>>>>>>>>>>>>>>>>>>>>>>");

                    // create a list within a list for the sequence.
                    //   brightnessvalues=

                    sequencerowDisplay = [];
                    brightness = [];
                    timeDB = [];
                    pattern_speed = [];

                    for (int i = 0; i < sequence.length; i++) {
                      print(i);
                      print(sequence.elementAt(i)[0]);
                      print(sequence.elementAt(i)[1]);
                      print(sequence.elementAt(i)[2]);
                      print(sequence.elementAt(i)[3]);
                      print(sequence.elementAt(i)[4]);

                      timeDB.add(new DropdownButton<String>(
                        isDense: true,
                        isExpanded: true,

                        //     value: brightnessvalues[currentVal[i]],
                        value: sequence.elementAt(i)[2],
                        items: [
                          DropdownMenuItem<String>(
                            child: Text('1',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '1',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('2',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '2',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('3',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '3',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('4',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '4',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('5',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '5',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('6',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '6',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('7',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '7',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('8',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '8',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('9',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '9',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('10',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '10',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('15',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '15',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('20',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '20',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('30',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '30',
                          ),
                          if (Constants.seqIsForever(sequence.elementAt(i)[2]) || // 2.7 stay on this one for good
                              Constants.seqCanBeForever('${sequence.elementAt(i)[0]}')) // 2.7
                            DropdownMenuItem<String>( // 2.7
                              child: Text('\u221E', // 2.7 the infinity sign
                                  style: TextStyle( // 2.7
                                      fontSize: Constants.sequencefontsize + 5)), // 2.7
                              value: Constants.seqIsForever(sequence.elementAt(i)[2]) // 2.7
                                  ? sequence.elementAt(i)[2] // 2.7
                                  : Constants.SEQ_FOREVER, // 2.7
                            ), // 2.7
                          if (!_seqTimeChoices.contains(sequence.elementAt(i)[2]) && // 2.7 a custom time, so the list can show it
                              !Constants.seqIsForever(sequence.elementAt(i)[2])) // 2.7
                            DropdownMenuItem<String>( // 2.7
                              child: Text('${sequence.elementAt(i)[2]}', // 2.7
                                  style: TextStyle( // 2.7
                                      fontSize: Constants.sequencefontsize)), // 2.7
                              value: sequence.elementAt(i)[2], // 2.7
                            ), // 2.7
                          DropdownMenuItem<String>( // 2.7 type any time
                            child: Text('Custom', // 2.7
                                softWrap: false, // 2.7
                                overflow: TextOverflow.visible, // 2.7
                                style: TextStyle( // 2.7
                                    fontSize: Constants.sequencefontsize)), // 2.7
                            value: _seqTimeCustom, // 2.7
                          ), // 2.7
                        ],
                        onChanged: (String? value) {
                          if (value == _seqTimeCustom) { // 2.7 ask for the time, keep the old one on Cancel
                            final List row = sequence[i]; // 2.7
                            _askSeqTime('${row[2]}').then((String? t) { // 2.7
                              if (t == null || !mounted) return; // 2.7
                              setState(() => row[2] = t); // 2.7
                            }); // 2.7
                            return; // 2.7
                          } // 2.7
                          setState(() {
                            print(i);
                            print(value);
                            final cr = i;
                            print(cr);
                            print("Setting ");
                            print(sequence[i][2]);
                            print("to");
                            print(value);
                            sequence[i][2] = value;
                            //       brightnessvalues[currentVal[i]] = value;
                            dbval = value;
                          });
                          if (Constants.seqIsForever(value)) { // 2.7 say what it does
                            final int after = sequence.length - 1 - i; // 2.7
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar( // 2.7
                                content: Text("The sequence will stop here and keep playing this one." // 2.7
                                    "${after == 0 ? '' : after == 1 ? " The one after it won't play." : " The $after after it won't play."}"))); // 2.7
                          } // 2.7
                        },
                        //       hint: Text('Select Item'),
                        //   value: _value,
                      ));

                      brightness.add(new DropdownButton<String>(
                        iconSize: 18, // 2.7 was 24 (the default): too wide for this narrow column
                        isDense: true,
                        isExpanded: true,

                        //     value: brightnessvalues[currentVal[i]],
                        value: sequence.elementAt(i)[3],
                        items: [
                          // 2.7 1 to 5 or 1 to 7, whichever the prop has. A higher level already in the sequence stays in the list.
                          for (int b = 1; b <= math.max(Constants.maxBrightness(), int.tryParse('${sequence.elementAt(i)[3]}') ?? 0); b++) // 2.7
                            DropdownMenuItem<String>( // 2.7
                              child: Text('$b', // 2.7
                                  style: TextStyle(
                                      fontSize: Constants.sequencefontsize)),
                              value: '$b', // 2.7
                            ),
                        ],
                        onChanged: (String? value) {
                          setState(() {
                            print(i);
                            print(value);
                            final cr = i;
                            print(cr);
                            print("Setting ");
                            print(sequence[i][3]);
                            print("to");
                            print(value);
                            sequence[i][3] = value;
                            //       brightnessvalues[currentVal[i]] = value;
                            dbval = value;
                          });
                        },
                        //       hint: Text('Select Item'),
                        //   value: _value,
                      ));

                      pattern_speed.add(new DropdownButton<String>(
                        isDense: true,
                        isExpanded: true,

                        //     value: brightnessvalues[currentVal[i]],
                        value: sequence.elementAt(i)[4],
                        items: [
                          DropdownMenuItem<String>(
                            child: Text('1%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '1%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('5%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '5%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('10%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '10%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('15%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '15%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('20%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '20%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('25%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '25%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('30%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '30%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('35%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '35%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('40%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '40%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('45%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '45%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('50%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '50%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('55%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '55%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('60%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '60%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('65%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '65%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('70%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '70%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('75%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '75%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('80%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '80%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('85%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '85%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('90%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '90%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('95%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '95%',
                          ),
                          DropdownMenuItem<String>(
                            child: Text('100%',
                                style: TextStyle(
                                    fontSize: Constants.sequencefontsize)),
                            value: '100%',
                          ),
                        ],
                        onChanged: (String? value) {
                          setState(() {
                            print(i);
                            print(value);
                            final cr = i;
                            print(cr);
                            print("Setting ");
                            print(sequence[i][4]);
                            print("to");
                            print(value);
                            sequence[i][4] = value;
                            dbval = value;
                          });
                        },
                      ));

                      print(myApplicationDocumentsDirectory +
                          "/" +
                          Constants.PATTERN_DIRECTORY +
                          "/" +
                          sequence.elementAt(i)[1]);

                      String patternNamet;
                      if (sequence.elementAt(i)[0].toString().startsWith("!")) {
                        patternNamet =
                            sequence.elementAt(i)[0].toString().substring(1);
                        if (isNumeric(patternNamet.substring(0, 2))) {
                          patternNamet = patternNamet.substring(2);
                        }
                      } else {
                        patternNamet = sequence.elementAt(i)[0].toString();
                      }
                      double screenwidth = MediaQuery.of(context).size.width;
                      double delete_col_width,
                          upload_col_width,
                          addsequence_col_width;

                      if (screenwidth < 360) {
                        delete_col_width = 20;
                        upload_col_width = 30;
                        addsequence_col_width = 30;
                      } else {
                        delete_col_width = 0;
                        upload_col_width = 40;
                        addsequence_col_width = 40;
                      }

                      // One sequence row. Columns use the same flex values as
                      // the heading row so everything lines up full-width.
                      sequencerowDisplay.add(Row(children: <Widget>[
                        const Icon(Icons.drag_indicator_rounded,
                            color: AppColors.mutedText, size: 18),
                        const SizedBox(width: 4),
                        Expanded(
                            flex: 4,
                            child: Text(patternNamet,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13.5))),
                        SizedBox(
                            width: 44,
                            height: 32,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: PatternThumb(
                                  _sequenceThumb(sequence.elementAt(i)[1]), // 2.7 was: only the patterns folder
                                  quarterTurns: 1, // 2.7 the right way up, as in the image editor
                                  fit: BoxFit.cover,
                                  errorBuilder: (c, e, st) => const Icon(
                                      Icons.image_not_supported_outlined,
                                      color: AppColors.mutedText,
                                      size: 18)),
                            )),
                        const SizedBox(width: 6),
                        Expanded(
                            flex: 4, // 2.7 was 3: room for "10" and up
                            child: ButtonTheme(
                                alignedDropdown: true, child: timeDB[i])),
                        Expanded(
                            flex: 2, // 2.7 was 3: only ever 1-5
                            child: ButtonTheme(
                                alignedDropdown: false, // 2.7 was true: its 20 pixels of padding made the row overflow
                                child: brightness[i])), // 2.7
                        if (!_speedHidden) // 2.7 not used by a dragon on its gyro
                        Expanded(
                            flex: 4,
                            child: ButtonTheme(
                                alignedDropdown: true,
                                child: pattern_speed[i])),
                      ]));
                    }

                    TextEditingController editingController =
                        TextEditingController();

                    sequenceddl = DragAndDropList(
                      sequencerowDisplay.length,
                      itemBuilder: (BuildContext context, index) {
                        return Card(
                          margin: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 3),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            child: sequencerowDisplay[index],
                          ),
                        );
                      },
                      onDragFinish: (before, after) {
                        //  String data = items[before];
                        //  items.removeAt(before);
                        //  items.insert(after, data);

                        print("before");
                        print(before);
                        print("after");
                        print(after);
                        Row data1 = sequencerowDisplay[before];
                        sequencerowDisplay.removeAt(before);
                        sequencerowDisplay.insert(after, data1);
                        List tempList = sequence[before];
                        sequence.removeAt(before);
                        sequence.insert(after, tempList);
                      },
                      canDrag: (index) {
                        return index < 80; //disable drag for index 3
                      },
                      canBeDraggedTo: (from, to) {
                        return to < 80;
                      },
                      dragElevation: 8.0,
                      // Drag a row onto the bin to remove it from the
                      // sequence (the pattern file itself is not deleted)
                      onDelete: (index) {
                        if (index < 0 || index >= sequence.length) return;
                        final removed = sequence.removeAt(index);
                        setState(() {}); // rows are rebuilt from sequence
                        final name = removed[0].toString();
                        ScaffoldMessenger.of(context).hideCurrentSnackBar();
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text('Removed "$name" from the sequence'),
                          action: SnackBarAction(
                            label: 'Undo',
                            onPressed: () {
                              if (!mounted) return;
                              setState(() => sequence.insert(
                                  index.clamp(0, sequence.length), removed));
                            },
                          ),
                        ));
                      },
                    );

                    display_sequence = false;

                                        final Function timesAction = () {
                                        showDialog<void>(
                                          context: context,
                                          builder: (BuildContext context) {
                                            int selectedRadio =
                                                0; // Declare your variable outside the builder
                                            return AlertDialog(
                                              title: new Text("Change all times"),  // 2.7
                                              content: StatefulBuilder(
                                                // You need this, notice the parameters below:
                                                builder: (BuildContext context,
                                                    StateSetter setState) {
                                                  return Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Wrap(  // 2.7
                                                          spacing: 6,  // 2.7
                                                          runSpacing: 6,  // 2.7
                                                          children: [  // 2.7
                                                            for (final v in const ['1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '15', '20', '30'])  // 2.7
                                                              choiceChip(  // 2.7
                                                                label: '${v}s',  // 2.7
                                                                selected: _timev == v,  // 2.7
                                                                onTap: () => setState(() => _timev = v),  // 2.7
                                                              ),  // 2.7
                                                            choiceChip(  // 2.7 any other time
                                                              label: _seqTimeChoices.contains(_timev) ? 'Custom' : 'Custom ${_timev}s',  // 2.7
                                                              selected: !_seqTimeChoices.contains(_timev),  // 2.7
                                                              onTap: () async {  // 2.7
                                                                final String? t = await _askSeqTime(_timev);  // 2.7
                                                                if (t != null) setState(() => _timev = t);  // 2.7
                                                              },  // 2.7
                                                            ),  // 2.7
                                                          ],  // 2.7
                                                        )  // 2.7
                                                      ]);
                                                },
                                              ),
                                              actions: <Widget>[
                                                FlatButton(
                                                  child: new Text("Cancel"),  // 2.7
                                                  onPressed: () {
                                                    print("Pressed ok");
                                                    //load_sequence();
                                                    Navigator.of(context).pop();
                                                  },
                                                ),

                                                // usually buttons at the bottom of the dialog
                                                FlatButton(
                                                  child: new Text("Change all"),  // 2.7
                                                  onPressed: () {
                                                    print("Pressed ok");
                                                    for (int f = 0;
                                                        f < sequence.length;
                                                        f++) {
                                                      sequence.elementAt(f)[2] =
                                                          _timev;
                                                    }
                                                    Navigator.of(context).pop();
                                                    setState(() {});
                                                    return false;
                                                  },
                                                ),
                                              ],
                                            );
                                          },
                                        );
                                      };

                    // Sets the speed of every pattern in the sequence, like Bright
                    final Function speedAction = () {
                                        showDialog<void>(
                                          context: context,
                                          builder: (BuildContext context) {
                                            return AlertDialog(
                                              title: const Text("Change all speeds"),  // 2.7
                                              content: StatefulBuilder(
                                                builder: (BuildContext context,
                                                    StateSetter setState) {
                                                  return Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Wrap(  // 2.7
                                                          spacing: 6,  // 2.7
                                                          runSpacing: 6,  // 2.7
                                                          children: [  // 2.7
                                                            for (final v in const ['1%', '5%', '10%', '15%', '20%', '25%', '30%', '35%', '40%', '45%', '50%', '55%', '60%', '65%', '70%', '75%', '80%', '85%', '90%', '95%', '100%'])  // 2.7
                                                              choiceChip(  // 2.7
                                                                label: v,  // 2.7
                                                                selected: _speedAll == v,  // 2.7
                                                                onTap: () => setState(() => _speedAll = v),  // 2.7
                                                              ),  // 2.7
                                                          ],  // 2.7
                                                        )  // 2.7
                                                      ]);
                                                },
                                              ),
                                              actions: <Widget>[
                                                FlatButton(
                                                  child: const Text("Cancel"),  // 2.7
                                                  onPressed: () {
                                                    Navigator.of(context).pop();
                                                  },
                                                ),
                                                FlatButton(
                                                  child: const Text("Change all"),  // 2.7
                                                  onPressed: () {
                                                    for (int f = 0;
                                                        f < sequence.length;
                                                        f++) {
                                                      sequence.elementAt(f)[4] =
                                                          _speedAll;
                                                    }
                                                    Constants.sequence_changed = true;
                                                    Navigator.of(context).pop();
                                                    setState(() {});
                                                    return false;
                                                  },
                                                ),
                                              ],
                                            );
                                          },
                                        );
                                      };

                    // Pick one or more patterns from any folders (with previews)  // 2.7 several
                    // and add them to the end of the sequence, in the order ticked
                    final Function addPatternAction = () async {
                      final List<File>? picked =  // 2.7
                          await pickPatternFiles(context, title: 'Add patterns');  // 2.7
                      if (picked == null || picked.isEmpty || !mounted) return;  // 2.7
                      final docs = await getApplicationDocumentsDirectory();
                      final String patternsBase =
                          docs.path + "/" + Constants.PATTERN_DIRECTORY + "/";
                      final String docsBase = docs.path + "/";
                      String name = "";  // 2.7
                      for (final File f in picked) {  // 2.7
                        // Same path form as adding from the Patterns tab
                        final String rel = f.path.startsWith(patternsBase)
                            ? f.path.substring(patternsBase.length)
                            : (f.path.startsWith(docsBase)
                                ? f.path.substring(docsBase.length)
                                : p.basename(f.path));
                        name = p.basenameWithoutExtension(f.path);
                        sequence.add(
                            [name, rel, "10", _sliderLevel, Constants.defaultspeed]); // 2.7 was "5"
                      }  // 2.7
                      Constants.sequence_changed = true;
                      if (!mounted) return;
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text(picked.length == 1  // 2.7
                              ? 'Added "$name" to the sequence'
                              : 'Added ${picked.length} patterns to the sequence')));
                    };

                    final Function brightnessAction = () {
                                        showDialog<void>(
                                          context: context,
                                          builder: (BuildContext context) {
                                            int selectedRadio =
                                                0; // Declare your variable outside the builder
                                            return AlertDialog(
                                              title: new Text(
                                                  "Change all brightnesses"),  // 2.7
                                              content: StatefulBuilder(
                                                // You need this, notice the parameters below:
                                                builder: (BuildContext context,
                                                    StateSetter setState) {
                                                  return Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Wrap(  // 2.7
                                                          spacing: 6,  // 2.7
                                                          runSpacing: 6,  // 2.7
                                                          children: [  // 2.7
                                                            for (final v in [for (int b = 1; b <= Constants.maxBrightness(); b++) '$b'])  // 2.7 1 to 5 or 1 to 7
                                                              choiceChip(  // 2.7
                                                                label: v,  // 2.7
                                                                selected: _bright == v,  // 2.7
                                                                onTap: () => setState(() => _bright = v),  // 2.7
                                                              ),  // 2.7
                                                          ],  // 2.7
                                                        )  // 2.7
                                                      ]);
                                                },
                                              ),
                                              actions: <Widget>[
                                                FlatButton(
                                                  child: new Text("Cancel"),  // 2.7
                                                  onPressed: () {
                                                    print("Pressed ok");
                                                    //load_sequence();
                                                    Navigator.of(context).pop();
                                                  },
                                                ),

                                                // usually buttons at the bottom of the dialog
                                                FlatButton(
                                                  child: new Text("Change all"),  // 2.7
                                                  onPressed: () {
                                                    print("Pressed ok");
                                                    for (int f = 0;
                                                        f < sequence.length;
                                                        f++) {
                                                      sequence.elementAt(f)[3] =
                                                          _bright;
                                                    }
                                                    Navigator.of(context).pop();
                                                    setState(() {});
                                                    return false;
                                                  },
                                                ),
                                              ],
                                            );
                                          },
                                        );
                                      };

                    final Function playerAction = () {
                                        if (Constants.sequence_changed) {
                                          showDialog(
                                            context: context,
                                            builder: (BuildContext context) {
                                              // return object of type Dialog
                                              return AlertDialog(
                                                title: new Text("Warning"),
                                                content: new Text(
                                                    "You've changed the sequence. Press Run on prop first, then open the player."),  // 2.7
                                                actions: <Widget>[
                                                  // usually buttons at the bottom of the dialog
                                                  new FlatButton(
                                                    child: new Text("OK"),  // 2.7
                                                    onPressed: () {
                                                      print("Pressed ok");
                                                      Navigator.of(context)
                                                          .pop();
                                                      return false;
                                                    },
                                                  ),
                                                ],
                                              );
                                            },
                                          );
                                        } else {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                                builder: (context) =>
                                                    SequencePlayer(
                                                        p.basename(
                                                            current_sequence_filename),
                                                        sequence,
                                                        bleCharacteristic)),
                                          );
                                        }
                                      };

                    final Function runAction = () {
                                        if (!connect) {
                                          Constants.pleaseconnect(context);
                                        } else {
                                          leds_on = true;
                                          print("Running");
                                          print("sequence.length");
                                          print(sequence.length);

                                          if (sequence.length >
                                              Constants.MAXSEQUENCELENGTH) {
                                            showDialog(
                                              context: context,
                                              builder: (BuildContext context) {
                                                // return object of type Dialog
                                                return AlertDialog(
                                                  title: new Text("Warning"),
                                                  content: new Text(
                                                      "This sequence is too long for the prop. Remove some patterns and try again."),  // 2.7
                                                  actions: <Widget>[
                                                    // usually buttons at the bottom of the dialog
                                                    new FlatButton(
                                                      child: new Text("OK"),  // 2.7
                                                      onPressed: () {
                                                        print("Pressed ok");
                                                        Navigator.of(context)
                                                            .pop();
                                                        return false;
                                                      },
                                                    ),
                                                  ],
                                                );
                                              },
                                            );
                                          } else {
                                            List pattsinseq = [];
                                            List inmempattsinseq = [];

                                            for (int i = 0;
                                                i < sequence.length;
                                                i++) {
                                              print(sequence.elementAt(i)[0]);
                                              if (sequence.elementAt(i)[0] !=
                                                      "Fade In" &&
                                                  sequence.elementAt(i)[0] !=
                                                      "Fade Out" &&
                                                  sequence.elementAt(i)[0] !=
                                                      "No Light" &&
                                                  sequence.elementAt(i)[0] !=
                                                      "Random" &&
                                                  sequence.elementAt(i)[0] !=
                                                      "Sequence Random") {
                                                if (sequence
                                                        .elementAt(i)[0]
                                                        .toString()
                                                        .substring(0, 1) !=
                                                    "!") {
                                                  pattsinseq.add(
                                                      sequence.elementAt(i));
                                                } else {
                                                  inmempattsinseq.add(
                                                      sequence.elementAt(i));
                                                }
                                              }
                                            }

                                            if (pattsinseq.length == 0 &&
                                                inmempattsinseq.length == 0) {
                                              showDialog(
                                                context: context,
                                                builder:
                                                    (BuildContext context) {
                                                  // return object of type Dialog
                                                  return AlertDialog(
                                                    title: new Text("Warning"),
                                                    content: new Text(
                                                        "This sequence is empty. Add some patterns first."),  // 2.7
                                                    actions: <Widget>[
                                                      // usually buttons at the bottom of the dialog
                                                      new FlatButton(
                                                        child: new Text("OK"),  // 2.7
                                                        onPressed: () {
                                                          print("Pressed ok");
                                                          Navigator.of(context)
                                                              .pop();
                                                          return false;
                                                        },
                                                      ),
                                                    ],
                                                  );
                                                },
                                              );
                                            } else {
// checking for patterns on hoop and seqs - option to upload the lot.
                                              List patterns_to_upload =
                                                  [];
                                              for (int f = 0;
                                                  f < pattsinseq.length;
                                                  f++) {
                                                bool foundpat = false;
                                                for (int j = 0;
                                                    j < patterns_on_hoop.length;
                                                    j++) {
                                                  if (pattsinseq
                                                          .elementAt(f)[0] ==
                                                      patterns_on_hoop[j]) {
                                                    foundpat = true;
                                                  }
                                                }

                                                if (!foundpat) {
                                                  patterns_to_upload.add(
                                                      pattsinseq
                                                          .elementAt(f)[0]);
                                                }
                                              }

                                              if (patterns_to_upload.length >
                                                  0) {
                                                showDialog(
                                                  context: context,
                                                  builder:
                                                      (BuildContext context) {
                                                    // return object of type Dialog
                                                    return AlertDialog(
                                                      title: new Text("Info"),
                                                      content: new Text(
                                                          "Some patterns in this sequence aren't on the prop yet. Upload them now?"),  // 2.7
                                                      actions: <Widget>[
                                                        // usually buttons at the bottom of the dialog
                                                        new FlatButton(
                                                            child:
                                                                new Text("OK"),  // 2.7
                                                            onPressed: () {
                                                              print(
                                                                  "Pressed ok");
                                                              pattandseq(
                                                                  patterns_to_upload);
                                                              // load_all_patterns(patterns_to_upload);
                                                              // load_sequence();
                                                              // load_sequence();
                                                              Navigator.of(
                                                                      context)
                                                                  .pop();
                                                            }),
                                                        new FlatButton(
                                                          child: new Text(
                                                              "cancel"),
                                                          onPressed: () {
                                                            print("Pressed ok");
                                                            //load_sequence();
                                                            Navigator.of(
                                                                    context)
                                                                .pop();
                                                          },
                                                        ),
                                                      ],
                                                    );
                                                  },
                                                );
                                              } else {
                                                Constants.sequence_changed =
                                                    false;
                                                load_sequence();
                                              }
                                            }
                                          }
                                        }
                                      };

                    final Function newAction = () {
                                        showDialog(
                                          context: context,
                                          builder: (BuildContext context) {
                                            // return object of type Dialog
                                            return AlertDialog(
                                              title: new Text("Warning"),
                                              content: new Text(
                                                  "Start a new, empty sequence? Unsaved changes to this one will be lost."),  // 2.7
                                              actions: <Widget>[
                                                // usually buttons at the bottom of the dialog
                                                new FlatButton(
                                                  child: new Text("OK"),  // 2.7
                                                  onPressed: () {
                                                    sequence = [];
                                                    print("Pressed ok");
                                                    sequence = [];
                                                    var now = DateTime.now();
                                                    String formattedDate =
                                                        DateFormat(
                                                                'kk:mm-yyyy-MM-dd')
                                                            .format(now);
                                                    var _open = new DateTime(
                                                        now.year,
                                                        now.month,
                                                        now.day,
                                                        now.hour,
                                                        now.minute,
                                                        now.second);
                                                    current_sequence_filename =
                                                        "new" + formattedDate;

                                                    setState(() {});
                                                    Navigator.of(context).pop();
                                                    return true;
                                                  },
                                                ),
                                                new FlatButton(
                                                  child: new Text("Cancel"),  // 2.7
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
                                      };

                    final Function loadSaveAction = () {
//!!
                                        /*   LoadSaveSequence lls= new LoadSaveSequence(jsonList);

                                           Navigator.push(
                                            context,
                                            MaterialPageRoute
                                            (
                                                builder: (context)
                                                {
                                                    return lls;
                                                }
                                             ),
                                          );

                                          sequence= json.decode(lls.lsss.current_sequence);
*/
                                        _navigateAndDisplaySelection(
                                            context,
                                            sequence,
                                            p.basename(
                                                current_sequence_filename));

                                        setState(() {});
                                      };

                    return Container(
                        color: AppColors.background,
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              // Current sequence and its actions.
                              Card(
                                margin:
                                    const EdgeInsets.fromLTRB(10, 10, 10, 6),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                      14, 12, 14, 14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(children: [
                                        const Icon(Icons.queue_music_rounded,
                                            color: AppColors.orange, size: 28),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text('CURRENT SEQUENCE',
                                                  style: TextStyle(
                                                      color:
                                                          AppColors.mutedText,
                                                      fontSize: 11.5,
                                                      letterSpacing: 0.8,
                                                      fontWeight:
                                                          FontWeight.w500)),
                                              Text(
                                                  p.basename(
                                                      current_sequence_filename),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: heading(
                                                      size: 18,
                                                      colour: AppColors.text)),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: AppColors.cyanDim,
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                              '${sequence.length} patterns',
                                              style: const TextStyle(
                                                  color: AppColors.cyan,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600)),
                                        ),
                                        // "..." menu: change every pattern at once // 2.7
                                        PopupMenuButton<String>( // 2.7
                                          tooltip: 'Change all patterns', // 2.7
                                          icon: const Icon(Icons.more_vert_rounded, // 2.7
                                              color: AppColors.text), // 2.7
                                          color: AppColors.surfaceRaised, // 2.7
                                          onSelected: (v) { // 2.7
                                            if (v == 'times') timesAction(); // 2.7
                                            if (v == 'bright') brightnessAction(); // 2.7
                                            if (v == 'speed') speedAction(); // 2.7
                                          }, // 2.7
                                          itemBuilder: (context) => [ // 2.7
                                            const PopupMenuItem(value: 'times', child: ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(Icons.timer_outlined, color: AppColors.orange), title: Text('Change all times'))), // 2.7
                                            const PopupMenuItem(value: 'bright', child: ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(Icons.brightness_6_outlined, color: AppColors.orange), title: Text('Change all brightnesses'))), // 2.7
                                            if (!_speedHidden) // 2.7
                                            const PopupMenuItem(value: 'speed', child: ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(Icons.speed_rounded, color: AppColors.orange), title: Text('Change all speeds'))), // 2.7
                                          ], // 2.7
                                        ), // 2.7
                                      ]),
                                      const SizedBox(height: 14),
                                      Row(children: [
                                        Expanded(
                                          child: PrimaryButton(
                                            icon: Icons.play_arrow_rounded,
                                            label: 'Run on prop',
                                            onPressed: () => runAction(),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: SecondaryButton(
                                            icon: Icons.playlist_add_rounded,
                                            label: 'Add pattern',
                                            onPressed: () => addPatternAction(),
                                          ),
                                        ),
                                      ]),
                                      const SizedBox(height: 10),
                                      Row(children: [
                                        _seqAction(Icons.add_rounded, 'New',
                                            () => newAction()),
                                        _seqAction(Icons.folder_open_rounded,
                                            'Load /\nSave', () => loadSaveAction()),
                                        _seqAction(
                                            Icons.smart_display_outlined,
                                            'Player',
                                            () => playerAction()),
                                        _seqAction( // 2.7
                                            Icons.view_timeline_outlined, // 2.7
                                            'Advanced', // 2.7
                                            () => Navigator.push( // 2.7 a show for several props
                                                context,
                                                MaterialPageRoute( // 2.7
                                                    builder: (_) => AdvancedSequencesPage( // 2.7
                                                        propName: connect // 2.7
                                                            ? (device?.platformName ?? '') // 2.7
                                                            : '', // 2.7
                                                        brightness: _sliderLevel)))), // 2.7
                                        // Times, Bright and Speed moved to the "..." menu above // 2.7
                                      ]),
                                    ],
                                  ),
                                ),
                              ),
                              // Column headings, same flex as the rows below.
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                    18, 8, 18, 4),
                                child: DefaultTextStyle(
                                  style: const TextStyle(
                                      color: AppColors.mutedText,
                                      fontSize: 11.5,
                                      letterSpacing: 0.6,
                                      fontWeight: FontWeight.w500),
                                  child: Row(children: [ // 2.7 was const: SPEED isn't always there
                                    const SizedBox(width: 22), // 2.7
                                    const Expanded(flex: 4, child: Text('NAME')), // 2.7
                                    const SizedBox( // 2.7
                                        width: 44,
                                        child: Text('IMAGE',
                                            textAlign: TextAlign.center)),
                                    const SizedBox(width: 6), // 2.7
                                    const Expanded( // 2.7
                                        flex: 4, // 2.7 was 3, same as the rows
                                        child: Text('TIME (S)',
                                            textAlign: TextAlign.center)),
                                    const Expanded( // 2.7
                                        flex: 2, // 2.7 was 3, same as the rows
                                        child: Text('BRIGHT',
                                            textAlign: TextAlign.center)),
                                    if (!_speedHidden) // 2.7 same as the rows
                                    const Expanded( // 2.7
                                        flex: 4,
                                        child: Text('SPEED',
                                            textAlign: TextAlign.center)),
                                  ]),
                                ),
                              ),
                              // Expanded must sit directly in the Column: newer
                              // Flutter's Form adds a layout layer that breaks it.
                              Expanded(
                                  child: Form(
                                      key: _formKey,
                                      child: sequence.isEmpty
                                          ? const Center(
                                              child: Text(
                                                  'No patterns yet. Add some from the Patterns tab.',
                                                  style: TextStyle(
                                                      color: AppColors
                                                          .mutedText)))
                                          : (sequenceddl ?? const SizedBox()))),
                            ]));
                  } else {
                    print("do something with new seq");
                  }
                }
              }

              break;
            case 2:
              {
                return Container(
                  decoration: BoxDecoration(color: AppColors.background),
                  // Scrolls, so the extra card can't overflow on small phones
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),
                        Card(child: ListTile(
                          leading: const Icon(Icons.brush_rounded,
                              color: AppColors.orange),
                          title: const Text('Image editor'),
                          subtitle:
                              const Text('Draw your own images for the prop.'),
                          trailing: const Icon(Icons.arrow_forward_ios),
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (context) =>
                                      ImageEditorPage(
                                          // Send to prop uses the same upload as My Patterns
                                          onSend: (f) => upload_pattern(f),
                                          isConnected: () => connect))),
                        )),
                        FireDragonCard( // 2.7 dragon only (shows nothing on other props)
                          bleCharacteristic: bleCharacteristic, // 2.7
                          isConnected: () => connect && _propConnected, // 2.7
                          onProp: (n) => patterns_on_hoop.contains(n), // 2.7
                          changed: _fireChanged, // 2.7
                          upload: _uploadFire, // 2.7
                          play: (n) => run_pattern(n), // 2.7
                          addToSequence: _addFireToSequence, // 2.7
                          startWith: _startWithFire, // 2.7
                        ), // 2.7
                        LiveMotionCard( // 2.7 3D staff
                          bleCharacteristic: () => bleCharacteristic, // 2.7
                          isConnected: () => connect && _propConnected, // 2.7
                        ), // 2.7
                        PixelJamCard( // 2.7 play the prop live
                          bleCharacteristic: () => bleCharacteristic, // 2.7
                          isConnected: () => connect && _propConnected, // 2.7
                          patterns: () => patterns_on_hoop, // 2.7
                          playing: () => _lastPattern, // 2.7
                          play: (n, bright) { // 2.7
                            leds_on = true; // 2.7
                            run_pattern(n, bright: bright); // 2.7
                          }, // 2.7
                          ledsOn: () => leds_on, // 2.7
                          setLeds: (on) { // 2.7 as the LEDs on/off switch below
                            leds_on = on; // 2.7
                            bleCharacteristic?.write([on ? 0x5F : 0x6F]); // 2.7
                          }, // 2.7
                          brightness: () => _sliderValue.toInt(), // 2.7
                          setBrightness: (v) { // 2.7 as the Brightness slider in Settings
                            _sliderValue = v.toDouble(); // 2.7
                            sendData("b$v"); // 2.7
                          }, // 2.7
                          closed: () { // 2.7
                            if (mounted) setState(() {}); // 2.7 the LEDs switch and the slider
                          }, // 2.7
                        ), // 2.7
                        // Text, colour swatch and send button share the row
                        // width instead of fixed 120-pixel boxes (overflowed).
                        Card(child: ListTile(
                          leading: const Icon(Icons.palette_rounded, color: AppColors.orange), // 2.7
                          title: const Text('Select Colour'),
                          onTap: () {
                            showDialog(
                              context: context,
                              builder: (BuildContext context) {
                                return AlertDialog(  // 2.7
                                  title: const Text('Pick a colour'),  // 2.7
                                  contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 0),  // 2.7
                                  content: SingleChildScrollView(  // 2.7
                                    child: MaterialPicker(  // 2.7
                                      pickerColor: currentColor,  // 2.7
                                      onColorChanged: changeColor,  // 2.7
                                      enableLabel: true,  // 2.7
                                    ),  // 2.7
                                  ),  // 2.7
                                  actions: [  // 2.7
                                    TextButton(  // 2.7
                                      onPressed: () => Navigator.of(context).pop(),  // 2.7
                                      child: const Text('Done'),  // 2.7
                                    ),  // 2.7
                                  ],  // 2.7
                                );  // 2.7
                              },
                            );
                            setState(() {});
                          },
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 36.0,
                                height: 36.0,
                                decoration: BoxDecoration(
                                  color: currentColor,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.border),
                                ),
                              ),
                              const SizedBox(width: 4),
                                IconButton(
                                  icon: Icon(Icons.arrow_forward_ios),
                                  tooltip: 'Display on Prop',
                                  onPressed: () {
                                    if (!connect) {
                                      Constants.pleaseconnect(context);
                                    } else {
                                      List<int> send = [];
                                      send.add(43);
                                      leds_on = true;
                                      // Colour.toString() changed format in newer
                                      // Flutter, so read the channels directly.
                                      final int argb =
                                          currentColor.toARGB32();
                                      var n_1 = (argb >> 16) & 0xff;
                                      var n_2 = (argb >> 8) & 0xff;
                                      var n_3 = argb & 0xff;
                                      print(currentColor.toString());

                                      String rgbc = n_1.toString() +
                                          n_2.toString() +
                                          n_3.toString();

                                      for (int f = 0; f < rgbc.length; f++) {
                                        send.add(rgbc.codeUnitAt(f));
                                      }

                                      bleCharacteristic?.write(send);
                                    }
                                  },
                                ),
                            ],
                          ),
                        )),
                        Card(child: ListTile(
                          leading: const Icon(Icons.looks_rounded, color: AppColors.orange), // 2.7
                          title: Text('Rainbow'),
                          subtitle: Text('Run a perfect rainbow on your prop.'),
                          trailing: IconButton(
                            icon: Icon(Icons.arrow_forward_ios),
                            onPressed: () {
                              if (!connect) {
                                Constants.pleaseconnect(context);
                              } else {
                                bleCharacteristic?.write([0x72, 0x61]);
                                leds_on = true;
                                //    bleCharacteristic?.write([0x73,0x62]);
                              }
                            },
                          ),
                          //   onTap: bleCharacteristic?.write([0x6F]),
                        )),
                        Card(child: ListTile(
                          leading: const Icon(Icons.autorenew_rounded, color: AppColors.orange), // 2.7
                          title: Text('Rainbow Rotate'),
                          subtitle:
                              Text('Spin a perfect rainbow on your prop.'),
                          trailing: IconButton(
                            icon: Icon(Icons.arrow_forward_ios),
                            onPressed: () {
                              if (!connect) {
                                Constants.pleaseconnect(context);
                              } else {
                                bleCharacteristic?.write([0x72, 0x72]);
                                leds_on = true;
                              }
                              //    bleCharacteristic?.write([0x73,0x62]);
                            },
                          ),
                          //   onTap: bleCharacteristic?.write([0x6F]),
                        )),
                        Card(child: ListTile(
                          leading: const Icon(Icons.auto_awesome_rounded, color: AppColors.orange), // 2.7
                          title: Text('Sparkles'),
                          subtitle:
                              Text('Display random colours all over the prop.'),
                          trailing: IconButton(
                            icon: Icon(Icons.arrow_forward_ios),
                            onPressed: () {
                              if (!connect) {
                                Constants.pleaseconnect(context);
                              } else {
                                bleCharacteristic?.write([0x64]);
                                leds_on = true;
                              }
                              //    bleCharacteristic?.write([0x73,0x62]);
                            },
                          ),
                          //   onTap: bleCharacteristic?.write([0x6F]),
                        )),
                        Card(child: ListTile(
                          leading: const Icon(Icons.flash_on_rounded, color: AppColors.orange), // 2.7
                          title: Text('Flash sequence'),
                          subtitle: Text(
                              'Display Blue/Red/Green/Black flashing sequence.'),
                          trailing: IconButton(
                            icon: Icon(Icons.arrow_forward_ios),
                            onPressed: () {
                              if (!connect) {
                                Constants.pleaseconnect(context);
                              } else {
                                bleCharacteristic?.write([0x61]);
                                leds_on = true;
                              }
                              //    bleCharacteristic?.write([0x73,0x62]);
                            },
                          ),
                          //   onTap: bleCharacteristic?.write([0x6F]),
                        )),
                      ],
                    ),
                  ),
                );
              }
              break;
            case 3:
              {
                // Everything on this tab scrolls together, sliders included.
                return Container(
                    child: ListView(
                  padding: const EdgeInsets.only(top: 8, bottom: 8),
                  children: <Widget>[
                  Card(child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Icon(Icons.brightness_high, color: AppColors.orange), const SizedBox(width: 10), Text('Brightness', style: const TextStyle(fontSize: 16)), if (Constants.maxBrightness() == 7) const BrightnessInfoButton()]), const SizedBox(height: 6), BarSlider( // 2.7 was Slider
                      min: 1.0,
                      max: Constants.maxBrightness().toDouble(), // 2.7 7, or 5 on older firmware
                      divisions: Constants.maxBrightness() - 1, // 2.7
                      bars: Constants.maxBrightness(), // 2.7
                      redFrom: Constants.maxBrightness(), // 2.7 only the top level is red
                      numbers: true, // 2.7
                      label: 'Set Brightness',
                      onChangeEnd: (double newValue) {
                        if (!connect) {
                          Constants.pleaseconnect(context);
                        } else {
                          setState(() => _sliderValue = newValue);
                          List<int> send = [];
                          // send.add('b'.toString().codeUnits[0]);
                          //  send.add(newRating.toInt().toString().codeUnits[0]);
                          //  bleCharacteristic?.write(send);
                          String numS = newValue.toInt().toString();
                          sendData("b$numS");
                        }
                      },
                      value: math.min(_sliderValue, Constants.maxBrightness().toDouble())), // 2.7 onChanged is inside BarSlider
                      Align(  // 2.7 was the "Save brightness" card
                        alignment: Alignment.centerRight,  // 2.7
                        child: TextButton.icon(  // 2.7
                          icon: const Icon(Icons.save_rounded, size: 18),  // 2.7
                          label: const Text('Save as default for new patterns'),  // 2.7
                          onPressed: () {  // 2.7 same as the old card
                            if (!connect) {  // 2.7
                              Constants.pleaseconnect(context);  // 2.7
                            } else {  // 2.7
                              List<int> send = [];  // 2.7
                              send.add('s'.toString().codeUnits[0]);  // 2.7
                              send.add('b'.toString().codeUnits[0]);  // 2.7
                              send.add(math.min(_sliderValue.toInt(), Constants.maxBrightness()).toString().codeUnits[0]);  // 2.7
                              bleCharacteristic?.write(send);  // 2.7
                              showDialog(  // 2.7
                                context: context,  // 2.7
                                builder: (BuildContext context) {  // 2.7
                                  return AlertDialog(  // 2.7
                                    title: new Text("Info"),  // 2.7
                                    content: new Text("Pattern Brightness saved."),  // 2.7
                                    actions: <Widget>[  // 2.7
                                      new FlatButton(  // 2.7
                                        child: new Text("OK"),  // 2.7
                                        onPressed: () {  // 2.7
                                          Navigator.of(context).pop();  // 2.7
                                          return false;  // 2.7
                                        },  // 2.7
                                      ),  // 2.7
                                    ],  // 2.7
                                  );  // 2.7
                                },  // 2.7
                              );  // 2.7
                            }  // 2.7
                          },  // 2.7
                        ),  // 2.7
                      ),  // 2.7
                      ]))),  // 2.7
                      // 2.7 the separate "Save brightness" card is now a button on the Brightness card
                      Card(child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Icon(Icons.speed_rounded, color: AppColors.orange), const SizedBox(width: 10), Text('Pattern play speed', style: const TextStyle(fontSize: 16))]), const SizedBox(height: 6), BarSlider( // 2.7 was Slider
                          min: 0.0,
                          max: 20.0,
                          divisions: 21,
                          bars: 20, // 2.7
                          label: 'Set Speed',
                          onChangeEnd: (double newValue) {
                            if (!connect) {
                              Constants.pleaseconnect(context);
                            } else {
                              setState(() => _speedValue = newValue);
                              List<int> send = [];
                              // send.add('b'.toString().codeUnits[0]);
                              //  send.add(newRating.toInt().toString().codeUnits[0]);
                              //  bleCharacteristic?.write(send);

                              String numS;
                              if (newValue < 10) {
                                numS = "0" + newValue.toInt().toString();
                              } else {
                                numS = newValue.toInt().toString();
                              }

                              sendData("y$numS");
                            }
                          },
                          value: _speedValue)]))), // 2.7 onChanged is inside BarSlider
                      Card(child: ListTile(
                          leading: const Icon(Icons.add_photo_alternate_rounded, color: AppColors.orange), // 2.7
                          title: Text('Add a pattern'),
                          subtitle:
                              Text('From your phone, ready to send'),
                          trailing: IconButton(
                            icon: Icon(Icons.arrow_forward_ios),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) =>
                                        UploadPattern(bleCharacteristic)),
                              );
                            },
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (context) =>
                                      UploadPattern(bleCharacteristic)),
                            );
                          })),
                      Card(child: ListTile(
                          leading: const Icon(Icons.playlist_add_rounded, color: AppColors.orange), // 2.7
                          title: Text('Add a sequence'),
                          subtitle:
                              Text('From your phone, ready to send'),
                          trailing: IconButton(
                            icon: Icon(Icons.arrow_forward_ios),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) => UploadSequence()),
                              );
                            },
                          ),
                          onTap: () {
                            if (!connect) {
                              Constants.pleaseconnect(context);
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) => UploadSequence()),
                              );
                            }
                          })),
                      Card(child: ListTile(
                          leading: const Icon(Icons.device_hub_rounded, color: AppColors.orange), // 2.7
                          title: Text('Multi-prop'),
                          subtitle: Text('Link props over Bluetooth'),
                          trailing: IconButton(
                            icon: Icon(Icons.arrow_forward_ios),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) =>
                                        Multiprop(bleCharacteristic)),
                              );
                            },
                          ),
                          onTap: () {
                            if (!connect) {
                              Constants.pleaseconnect(context);
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) =>
                                        Multiprop(bleCharacteristic)),
                              );
                            }
                          })),
                      Card(child: ListTile(
                        leading: const Icon(Icons.lightbulb_rounded, color: AppColors.orange), // 2.7
                        title: Text('LEDs on/off'),
                        subtitle: Text(
                            'Still uses battery when off'),
                        trailing: Switch(
                          value: leds_on,
                          onChanged: (value) {
                            if (!connect) {
                              Constants.pleaseconnect(context);
                            } else {
                              if (value) {
                                leds_on = true;
                                bleCharacteristic?.write([0x5F]);
                              } else {
                                leds_on = false;
                                bleCharacteristic?.write([0x6F]);
                              }

                              setState(() {});
                            }
                          },
                        ),
                        //   onTap: bleCharacteristic?.write([0x6F]),
                      )),
                      Card(child: ListTile(
                          leading: const Icon(Icons.battery_std_rounded, color: AppColors.orange), // 2.7
                          title: Text('Battery'),
                          subtitle: Text('Show power left'),
                          trailing: IconButton(
                            icon: Icon(Icons.battery_std),
                            onPressed: () {
                              if (!connect) {
                                Constants.pleaseconnect(context);
                              } else {
                                bleCharacteristic?.write([0x70]);
                                leds_on = true;
                                setState(() {});
                              }
                            },
                          ),
                          onTap: () {
                            if (!connect) {
                              Constants.pleaseconnect(context);
                            } else {
                              bleCharacteristic?.write([0x70]);
                              leds_on = true;
                              setState(() {});
                            }
                          })),
                      Card(child: ListTile(
                          leading: const Icon(Icons.system_update_rounded, color: AppColors.orange), // 2.7
                          title: Text('Update prop'),
                          subtitle:
                              Text('Install new prop software'),
                          trailing: IconButton(
                            icon: Icon(Icons.arrow_forward_ios),
                            onPressed: () {
                              if (!connect) {
                                Constants.pleaseconnect(context);
                              } else {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (context) =>
                                          UpdateHoop(bleCharacteristic)),
                                );
                              }
                            },
                          ),
                          onTap: () {
                            if (!connect) {
                              Constants.pleaseconnect(context);
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) =>
                                        UpdateHoop(bleCharacteristic)),
                              );
                            }
                          })),
                      Card(child: ListTile(
                          leading: const Icon(Icons.tune_rounded, color: AppColors.orange), // 2.7
                          title: Text('Prop settings'),
                          subtitle: Text('Name, LED count and type'),
                          trailing: IconButton(
                            icon: Icon(Icons.arrow_forward_ios),
                            onPressed: () {
                              if (!connect) {
                                Constants.pleaseconnect(context);
                              } else {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (context) =>
                                          HoopParameters(bleCharacteristic)),
                                );
                              }
                            },
                          ),
                          onTap: () {
                            if (!connect) {
                              Constants.pleaseconnect(context);
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) =>
                                        HoopParameters(bleCharacteristic)),
                              );
                            }
                          })),
                      ImageLabCard(bleCharacteristic, connect), // fine-tune images, live (firmware 2.7.004+)
                      const VoiceCard(), // 2.7 Voice: speak and listen
                      if (!(connect && Constants.prop_type.replaceAll('\u0000', '').trim() == 'd')) // 2.7 hidden for the dragon: the samples aren't made for it
                      Card(child: ListTile( // 2.7 the 19 sample pictures + sample sequence
                          enabled: !(connect && _samplesWrongType()),
                          leading: Icon(Icons.collections_rounded,
                              color: (connect && _samplesWrongType())
                                  ? AppColors.mutedText
                                  : AppColors.orange),
                          title: const Text('Upload sample patterns'),
                          subtitle: Text((connect && _samplesWrongType())
                              ? 'Not for the Pixel Dragon or fans'
                              : 'The 19 sample patterns and the sample sequence'),
                          trailing: const Icon(Icons.arrow_forward_ios),
                          onTap: () => _askUploadSamples())),
                      // Custom command tile removed: the Diagnostics page has a terminal
                      Card(child: ListTile( // 2.7 Diagnostics: gyro readings and a terminal
                          leading: const Icon(Icons.monitor_heart_outlined, color: AppColors.orange), // 2.7
                          title: Text('Diagnostics'), // 2.7
                          subtitle: Text('Motion sensor readings and a terminal'), // 2.7
                          trailing: const Icon(Icons.arrow_forward_ios), // 2.7
                          onTap: () { // 2.7
                            if (!connect) { // 2.7
                              Constants.pleaseconnect(context); // 2.7
                            } else { // 2.7
                              Navigator.push( // 2.7
                                context, // 2.7
                                MaterialPageRoute( // 2.7
                                    builder: (context) => // 2.7
                                        DiagnosticsPage(bleCharacteristic)), // 2.7
                              ); // 2.7
                            } // 2.7
                          })), // 2.7
                      Card(child: ListTile(
                          leading: const Icon(Icons.info_outline_rounded, color: AppColors.orange), // 2.7
                          title: Text('About prop'),
                          subtitle: Text('Info, storage and reset'),
                          trailing: IconButton(
                            icon: Icon(Icons.arrow_forward_ios),
                            onPressed: () {
                              if (!connect) {
                                Constants.pleaseconnect(context);
                              } else {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (context) => aboutHoop(
                                          bleCharacteristic,
                                          drive_space,
                                          chipid)),
                                );
                              }
                            },
                          ),
                          onTap: () {
                            if (!connect) {
                              Constants.pleaseconnect(context);
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) => aboutHoop(
                                        bleCharacteristic,
                                        drive_space,
                                        chipid)),
                              );
                            }
                          })),
                  ],
                ));
              }
              break;
          }
          return Container();
        }

        String ptextbar;

        if (connect && device != null) {
          ptextbar = device!.platformName +
              (_propConnected ? " connected" : " disconnected");
          Constants.propName = device!.platformName;
        } else {
          ptextbar = "No prop connected";
          Constants.propName = "No prop";
        }

        String powerV = "";
        String powerP = "";

        if (prop_power != null) {
          powerV = prop_power + "v";

          double pp = double.parse(prop_power);
          pp = (pp -
                  Constants.lowpower / Constants.fullpower -
                  Constants.lowpower) *
              100;
          powerP = pp.toString();
          powerP = powerP.substring(0, 2) + "%";
        } else {
          powerP = "n/a";
          powerV = "n/a";
        }

        Constants.screen_width = MediaQuery.of(context).size.width;
        Constants.screen_height = MediaQuery.of(context).size.height;

        return Scaffold(
          appBar: PagesAppBar(
              doleading: false,
              powerV: powerV,
              powerP: powerP,
              ptitle: ptextbar,
              device: connect ? device : null,
              beforeLeave: _okToLeaveSequence), // ask about an unsaved sequence
          /*  appBar: AppBar(
          title: Text(textbar),
          actions: <Widget>[
            Container(
              child:
              Row( children: <Widget>[ 
            // action button
            Icon(
                            Icons.battery_std,
                          //  size: 30.0
                           
                          ),
                          Column(
                            children: <Widget>[Spacer(),
                            Text(powerV),
                            Text(powerP),Spacer()
                        
              ]
                          )
              ]
            )
            )
          ],

          automaticallyImplyLeading: false,
          leading: new Container(),
        ),

        */
          //body: _children[_currentIndex],
          body: _tabbedPages1(bleCharacteristic, _currentIndex),
          floatingActionButton: ValueListenableBuilder<bool>( // 2.7 Voice: mic button, only when Listen is on
            valueListenable: Voice.listenOn,
            builder: (context, on, _) => !on
                ? const SizedBox.shrink()
                : ValueListenableBuilder<bool>(
                    valueListenable: Voice.listening,
                    builder: (context, hearing, _) => FloatingActionButton.small(
                      heroTag: 'voiceMic',
                      tooltip: 'Voice command',
                      backgroundColor: hearing ? Colors.red : AppColors.orange,
                      foregroundColor: Colors.black,
                      onPressed: hearing ? null : () => _voiceCommand(),
                      child: Icon(hearing ? Icons.mic_rounded : Icons.mic_none_rounded),
                    ),
                  ),
          ),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex:
                _currentIndex, // this will be set when a new tab is tapped
            type: BottomNavigationBarType.fixed,
            onTap: onTabTapped,
            items: [
              BottomNavigationBarItem(
                icon: new Icon(Icons.blur_circular),
                label: 'Patterns',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.format_line_spacing),
                label: 'Sequences',
              ),
              BottomNavigationBarItem(
                  icon: Icon(Icons.color_lens), label: 'Custom'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.settings), label: 'Settings')
            ],
          ),
        );
      } else {
        // Connection or start-up failed.
        return Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.orangeLight,
                        border: Border.all(color: AppColors.orange, width: 2),
                      ),
                      child: const Icon(Icons.bluetooth_disabled_rounded,
                          color: AppColors.orange, size: 44),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      "Couldn't connect to the prop",
                      textAlign: TextAlign.center,
                      style: heading(size: 24, colour: AppColors.text),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      "Make sure the prop is switched on and close to your phone, then try again.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppColors.mutedText, fontSize: 15, height: 1.4),
                    ),
                    if (Constants.debug) ...[
                      const SizedBox(height: 16),
                      Text(
                        "Details: $_result",
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: AppColors.mutedText, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 36),
                    ElevatedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text("Back to prop list"),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 22, vertical: 12),
                        textStyle: heading(size: 15),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
    }
  }
}
