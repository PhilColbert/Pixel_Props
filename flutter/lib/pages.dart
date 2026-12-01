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
import 'package:PixelProps/preview_cache.dart';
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
import 'package:PixelProps/constants.dart' as Constants;
import 'package:PixelProps/drag_list.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:http_parser/http_parser.dart';
import 'package:intl/intl.dart';
import 'package:back_button_interceptor/back_button_interceptor.dart';

class Pages extends StatefulWidget {
  Pages({Key? key, this.device, required this.connect}) : super(key: key);

  final BluetoothDevice? device;
  final bool connect;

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
    _rxSubscription = rx.onValueReceived.listen((value) {
      print(new String.fromCharCodes(value));
      String vString = String.fromCharCodes(value);
      Constants.propMessages.add(vString);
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
        _defaultName =
            vString.substring(3).trim() == Constants.DEFAULT_PROP_NAME;
      }

      if (vString.startsWith("{-b")) {
        saveDataString("brightness", vString.substring(3));
        Constants.brightness =
            _sliderValue = double.parse(vString.substring(3));
        if (_sliderValue > 5) {
          _sliderValue = 5.0;
        }
        Constants.brightness = double.parse(vString.substring(3));
      }

      if (vString.startsWith("{-n")) {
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
                                      content: new Text("App and Hoop software versions different - please update to match."),
                                      actions: <Widget>[
                                        // usually buttons at the bottom of the dialog
                                        new FlatButton(
                                          child: new Text("ok"),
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
                //        content: new Text("App and Hoop software versions different - please update to match."), // \nApp version:" + Constants.VERSIONMAJOR.toString()+
                //        "." + Constants.VERSIONMINOR.toString() + "\nHoop Version:" + vMa + "." + vMi),
                content: Text(
                    'App and Prop software versions different - please update .\n\nApp version: ${Constants.VERSIONMAJOR.toString()}.${Constants.VERSIONMINOR.toString()}\n\nProp Version ${Constants.propvMa}.${Constants.propvMi}'),
                actions: <Widget>[
                  // usually buttons at the bottom of the dialog
                  new FlatButton(
                    child: new Text("ok"),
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
          await Constants.loadDataInt("ble_mtu") ?? Constants.INITIAL_BLE_MTU;
      Constants.ble_upload_packet_size =
          await Constants.loadDataInt("ble_mtu_max_data") ??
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

  Future run_pattern(String filename) async {
    List jsonList = [];

    jsonList.add(filename);
    jsonList.add("dirpat");
    jsonList.add(10);
    jsonList.add(Constants.brightness);
    jsonList.add(Constants.defaultspeed);

//      jsonList.add("p");

    print(jsonList);

    String tosend = json.encode(jsonList);

    List<int> send = [];
    send.add(64);
    for (int f = 0; f < tosend.length; f++) {
      send.add(tosend.codeUnitAt(f));
    }
    bleCharacteristic?.write(send);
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

  Future<bool> upload_pattern(File pattern) async {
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
                  child: new Text("ok"),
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
                  "Pattern name failed - bluetooth out of range - please restart app and reconnect."),
              actions: <Widget>[
                // usually buttons at the bottom of the dialog
                new FlatButton(
                  child: new Text("ok"),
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
                  "Pattern size timeout - bluetooth out of range - please restart app and reconnect."),
              actions: <Widget>[
                // usually buttons at the bottom of the dialog
                new FlatButton(
                  child: new Text("ok"),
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
                  "Pattern size failed - bluetooth out of range - please restart app and reconnect."),
              actions: <Widget>[
                // usually buttons at the bottom of the dialog
                new FlatButton(
                  child: new Text("ok"),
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

      int divs = Constants.ble_upload_packet_size;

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
          pr.update(
            progress: (((f / segments) / divs) * 100).round().toDouble(),
            message: "Uploading Pattern \n" + p.basename(pattern.path),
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
                  child: new Text("ok"),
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
                : "No space on prop, remove some patterns and try again."),
            actions: <Widget>[
              // usually buttons at the bottom of the dialog
              new FlatButton(
                child: new Text("ok"),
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
    tmp_sequence.writeAsStringSync(json.encode(sequence));
    upload_sequence(tmp_sequence);
  }

  Future pattandseq(List patterns_to_upload) async {
    await load_all_patterns(patterns_to_upload);
    await Future.delayed(Duration(milliseconds: 500));
    Constants.sequence_changed = false;
    await load_sequence();
  }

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
          await upload_pattern(toUpload);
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
          await upload_pattern(own);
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
              child: const Text("ok"),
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
              "Your pattern has been uploaded - it will be checked and uploaded to the main pattern store soon."),
          actions: <Widget>[
            // usually buttons at the bottom of the dialog
            new FlatButton(
              child: new Text("ok"),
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

    await Future.delayed(Duration(milliseconds: Constants.s10delay));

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
                "Sequence timed out - bluetooth out of range - please restart app and reconnect."),
            actions: <Widget>[
              // usually buttons at the bottom of the dialog
              new FlatButton(
                child: new Text("ok"),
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
                "Sequence failed to update - bluetooth out of range - please restart app and reconnect."),
            actions: <Widget>[
              // usually buttons at the bottom of the dialog
              new FlatButton(
                child: new Text("ok"),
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

    await Future.delayed(Duration(milliseconds: Constants.s10delay));
    await Future.delayed(Duration(milliseconds: 2000));

    int divs = Constants.ble_upload_packet_size;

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
                    "Sequence bytes timeout - bluetooth out of range - please restart app and reconnect."),
                actions: <Widget>[
                  // usually buttons at the bottom of the dialog
                  new FlatButton(
                    child: new Text("ok"),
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
                    "Sequence failed to update - error - bluetooth out of range - please restart app and reconnect."),
                actions: <Widget>[
                  // usually buttons at the bottom of the dialog
                  new FlatButton(
                    child: new Text("ok"),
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

  bool myInterceptor(bool stopDefaultButtonEvent, RouteInfo info) {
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

                    var imagelistloc = List<dynamic>.filled(20, null);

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

                    //      current_sequence_json = json.decode(sequenceJson);

                    rowlist.add(new Row(children: [
                      Container(
                        height: 5,
                        child: Text(""),
                      ),
                    ]));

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
                          width: 150,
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
                                                "Pattern is not on prop - please upload before playing."),
                                            actions: <Widget>[
                                              // usually buttons at the bottom of the dialog
                                              new FlatButton(
                                                child: new Text("ok"),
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
                                  width: 60,
                                  child: Text(filename),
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
                                                  "Pattern is not on prop - please upload before playing."),
                                              actions: <Widget>[
                                                // usually buttons at the bottom of the dialog
                                                new FlatButton(
                                                  child: new Text("ok"),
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
                                      width: 120,
                                      height: 50,
                                      child:
                                          PatternThumb(patternlist[i], width: 30)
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

                              GestureDetector(
                                  onTap: () {
                                    delete_pattern(patternlist[i]);
                                  },
                                  child: Container(
                                    width: 40,
                                    child:
                                        //Image.file(patternlist[i], width:30)
                                        //Image.asset(entity.path,
                                        //  height: 40.0),
                                        //Image.asset('assets/images/gif/upload.gif'),
                                        Icon(
                                      Icons.delete, color: AppColors.orange,
                                      //              color: Colors.white54,
                                    ),
                                  )),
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
                                    sequenceRow.add("5");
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
                                              "Pattern $filename has been added to sequence - Pattern speed - ${Constants.defaultspeed}"),
                                          actions: <Widget>[
                                            // usually buttons at the bottom of the dialog
                                            new Container(
                                                child: Row(
                                              children: [
                                                FlatButton(
                                                  child: new Text("ok"),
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
                                  child: Container(
                                    width: 40,
                                    child:
                                        //Image.file(patternlist[i], width:30)
                                        //Image.asset(entity.path,
                                        //  height: 40.0),
                                        //Image.asset('assets/images/gif/upload.gif'),
                                        Icon(
                                      Icons.playlist_play, color: AppColors.orange,
                                      size: 30.0,
                                      //              color: Colors.white54,
                                    ),
                                  )),
                              GestureDetector(
                                  onTap: () {
                                    // delete_pattern(patternlist[i]);
                                    upload_file(patternlist[i]);
                                  },
                                  child: Container(
                                    width: 40,
                                    child:
                                        //Image.file(patternlist[i], width:30)
                                        //Image.asset(entity.path,
                                        //  height: 40.0),
                                        //Image.asset('assets/images/gif/upload.gif'),
                                        Icon(
                                      Icons.cloud_upload, color: AppColors.orange,
                                      //              color: Colors.white54,
                                    ),
                                  )),
                            ]));
                      } else {
                        if (currentPatternDirectory == "Specials") {
                          rowlist.add(new Row(
                              //  mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 80,
                                  child: Text(filename),
                                ),
                                Container(
                                    width: 120,
                                    height: 50,
                                    child: PatternThumb(patternlist[i], width: 30)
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
                                      sequenceRow.add("5");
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
                                                "Pattern $filename has been added to sequence  - Pattern speed - ${Constants.defaultspeed}"),
                                            actions: <Widget>[
                                              // usually buttons at the bottom of the dialog
                                              new Container(
                                                  child: Row(
                                                children: [
                                                  FlatButton(
                                                    child: new Text("ok"),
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
                                    child: Container(
                                      width: 40,
                                      child:
                                          //Image.file(patternlist[i], width:30)
                                          //Image.asset(entity.path,
                                          //  height: 40.0),
                                          //Image.asset('assets/images/gif/upload.gif'),
                                          Icon(
                                        Icons.playlist_play, color: AppColors.orange,
                                        size: 30.0,
                                        //              color: Colors.white54,
                                      ),
                                    )),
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
                                                  "Pattern is not on props - please upload before playing."),
                                              actions: <Widget>[
                                                // usually buttons at the bottom of the dialog
                                                new FlatButton(
                                                  child: new Text("ok"),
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
                                    width: 80,
                                    child: Text(filename),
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
                                                    "Pattern is not on prop - please upload before playing."),
                                                actions: <Widget>[
                                                  // usually buttons at the bottom of the dialog
                                                  new FlatButton(
                                                    child: new Text("ok"),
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
                                        width: 120,
                                        height: 50,
                                        child: PatternThumb(patternlist[i],
                                            width: 30)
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
                                      delete_pattern(patternlist[i]);
                                    },
                                    child: Container(
                                      width: 40,
                                      child:
                                          //Image.file(patternlist[i], width:30)
                                          //Image.asset(entity.path,
                                          //  height: 40.0),
                                          //Image.asset('assets/images/gif/upload.gif'),
                                          Icon(
                                        Icons.delete, color: AppColors.orange,
                                        //              color: Colors.white54,
                                      ),
                                    )),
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
                                      sequenceRow.add("5");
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
                                                "Pattern $filename has been added to sequence  - Pattern speed - ${Constants.defaultspeed}"),
                                            actions: <Widget>[
                                              // usually buttons at the bottom of the dialog
                                              new Container(
                                                  child: Row(
                                                children: [
                                                  FlatButton(
                                                    child: new Text("ok"),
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
                                    child: Container(
                                      width: 40,
                                      child:
                                          //Image.file(patternlist[i], width:30)
                                          //Image.asset(entity.path,
                                          //  height: 40.0),
                                          //Image.asset('assets/images/gif/upload.gif'),
                                          Icon(
                                        Icons.playlist_play, color: AppColors.orange,
                                        size: 30.0,
                                        //              color: Colors.white54,
                                      ),
                                    )),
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
                                    width: 150,
                                    child: Image.asset(
                                        'assets/images/bmp/${imageslist[i]}.bmp',
                                        height: 40.0),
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
                                    sequenceRow.add("5");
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
                                              "Pattern ${imageslist[i]} has been added to sequence  - Pattern speed - ${Constants.defaultspeed}"),
                                          actions: <Widget>[
                                            // usually buttons at the bottom of the dialog
                                            new Container(
                                                child: Row(
                                              children: [
                                                FlatButton(
                                                  child: new Text("ok"),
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
                                  child: Container(
                                    width: 40,
                                    child:
                                        //Image.file(patternlist[i], width:30)
                                        //Image.asset(entity.path,
                                        //  height: 40.0),
                                        //Image.asset('assets/images/gif/upload.gif'),
                                        Icon(
                                      Icons.playlist_play, color: AppColors.orange,
                                      size: 30.0,
                                      //              color: Colors.white54,
                                    ),
                                  )),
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
                    Align(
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
                            style: const TextStyle(fontSize: 15)),
                      ),
                    ),
                    Expanded(
                        child: SingleChildScrollView(
                            controller: _controller,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: rowlist,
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
                        ],
                        onChanged: (String? value) {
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
                        },
                        //       hint: Text('Select Item'),
                        //   value: _value,
                      ));

                      brightness.add(new DropdownButton<String>(
                        isDense: true,
                        isExpanded: true,

                        //     value: brightnessvalues[currentVal[i]],
                        value: sequence.elementAt(i)[3],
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
                                  File(myApplicationDocumentsDirectory +
                                      "/" +
                                      Constants.PATTERN_DIRECTORY +
                                      "/" +
                                      sequence.elementAt(i)[1]),
                                  fit: BoxFit.cover,
                                  errorBuilder: (c, e, st) => const Icon(
                                      Icons.image_not_supported_outlined,
                                      color: AppColors.mutedText,
                                      size: 18)),
                            )),
                        const SizedBox(width: 6),
                        Expanded(
                            flex: 3,
                            child: ButtonTheme(
                                alignedDropdown: true, child: timeDB[i])),
                        Expanded(
                            flex: 3,
                            child: ButtonTheme(
                                alignedDropdown: true, child: brightness[i])),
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
                    );

                    display_sequence = false;

                                        final Function timesAction = () {
                                        showDialog<void>(
                                          context: context,
                                          builder: (BuildContext context) {
                                            int selectedRadio =
                                                0; // Declare your variable outside the builder
                                            return AlertDialog(
                                              title: new Text("set all Times"),
                                              content: StatefulBuilder(
                                                // You need this, notice the parameters below:
                                                builder: (BuildContext context,
                                                    StateSetter setState) {
                                                  return Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        DropdownButton<String>(
                                                          isDense: true,
                                                          isExpanded: true,

                                                          //     value: brightnessvalues[currentVal[i]],
                                                          value: _timev,
                                                          items: [
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('1'),
                                                              value: '1',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('2'),
                                                              value: '2',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('3'),
                                                              value: '3',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('4'),
                                                              value: '4',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('5'),
                                                              value: '5',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('6'),
                                                              value: '6',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('7'),
                                                              value: '7',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('8'),
                                                              value: '8',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('9'),
                                                              value: '9',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('10'),
                                                              value: '10',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('15'),
                                                              value: '15',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('20'),
                                                              value: '20',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('30'),
                                                              value: '30',
                                                            ),
                                                          ],
                                                          onChanged:
                                                              (String? value) {
                                                            setState(() {
                                                              _timev =
                                                                  value ?? _timev;
                                                              print(value);
                                                            });
                                                          },
                                                          //       hint: Text('Select Item'),
                                                          //   value: _value,
                                                        )
                                                      ]);
                                                },
                                              ),
                                              actions: <Widget>[
                                                FlatButton(
                                                  child: new Text("cancel"),
                                                  onPressed: () {
                                                    print("Pressed ok");
                                                    //load_sequence();
                                                    Navigator.of(context).pop();
                                                  },
                                                ),

                                                // usually buttons at the bottom of the dialog
                                                FlatButton(
                                                  child: new Text("Set all"),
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
                                              title: const Text("Set All Speeds"),
                                              content: StatefulBuilder(
                                                builder: (BuildContext context,
                                                    StateSetter setState) {
                                                  return Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        DropdownButton<String>(
                                                          isDense: true,
                                                          isExpanded: true,
                                                          value: _speedAll,
                                                          items: [
                                                            DropdownMenuItem<String>(
                                                              child: Text('1%'),
                                                              value: '1%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('5%'),
                                                              value: '5%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('10%'),
                                                              value: '10%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('15%'),
                                                              value: '15%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('20%'),
                                                              value: '20%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('25%'),
                                                              value: '25%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('30%'),
                                                              value: '30%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('35%'),
                                                              value: '35%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('40%'),
                                                              value: '40%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('45%'),
                                                              value: '45%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('50%'),
                                                              value: '50%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('55%'),
                                                              value: '55%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('60%'),
                                                              value: '60%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('65%'),
                                                              value: '65%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('70%'),
                                                              value: '70%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('75%'),
                                                              value: '75%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('80%'),
                                                              value: '80%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('85%'),
                                                              value: '85%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('90%'),
                                                              value: '90%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('95%'),
                                                              value: '95%',
                                                            ),
                                                            DropdownMenuItem<String>(
                                                              child: Text('100%'),
                                                              value: '100%',
                                                            ),
                                                          ],
                                                          onChanged:
                                                              (String? value) {
                                                            setState(() {
                                                              _speedAll =
                                                                  value ?? _speedAll;
                                                            });
                                                          },
                                                        )
                                                      ]);
                                                },
                                              ),
                                              actions: <Widget>[
                                                FlatButton(
                                                  child: const Text("cancel"),
                                                  onPressed: () {
                                                    Navigator.of(context).pop();
                                                  },
                                                ),
                                                FlatButton(
                                                  child: const Text("Set all"),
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

                    // Pick a pattern from any folder (with previews) and add it
                    // to the end of the sequence
                    final Function addPatternAction = () async {
                      final File? f =
                          await pickPatternFile(context, title: 'Add a pattern');
                      if (f == null || !mounted) return;
                      final docs = await getApplicationDocumentsDirectory();
                      final String patternsBase =
                          docs.path + "/" + Constants.PATTERN_DIRECTORY + "/";
                      final String docsBase = docs.path + "/";
                      // Same path form as adding from the Patterns tab
                      final String rel = f.path.startsWith(patternsBase)
                          ? f.path.substring(patternsBase.length)
                          : (f.path.startsWith(docsBase)
                              ? f.path.substring(docsBase.length)
                              : p.basename(f.path));
                      final String name = p.basenameWithoutExtension(f.path);
                      sequence.add(
                          [name, rel, "10", "5", Constants.defaultspeed]);
                      Constants.sequence_changed = true;
                      if (!mounted) return;
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text('Added "$name" to the sequence')));
                    };

                    final Function brightnessAction = () {
                                        showDialog<void>(
                                          context: context,
                                          builder: (BuildContext context) {
                                            int selectedRadio =
                                                0; // Declare your variable outside the builder
                                            return AlertDialog(
                                              title: new Text(
                                                  "Set All Brightnesses"),
                                              content: StatefulBuilder(
                                                // You need this, notice the parameters below:
                                                builder: (BuildContext context,
                                                    StateSetter setState) {
                                                  return Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        DropdownButton<String>(
                                                          isDense: true,
                                                          isExpanded: true,

                                                          //     value: brightnessvalues[currentVal[i]],
                                                          value: _bright,
                                                          items: [
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('1'),
                                                              value: '1',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('2'),
                                                              value: '2',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('3'),
                                                              value: '3',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('4'),
                                                              value: '4',
                                                            ),
                                                            DropdownMenuItem<
                                                                String>(
                                                              child: Text('5'),
                                                              value: '5',
                                                            ),
                                                          ],
                                                          onChanged:
                                                              (String? value) {
                                                            setState(() {
                                                              _bright =
                                                                  value ?? _bright;
                                                              print(value);
                                                            });
                                                          },
                                                          //       hint: Text('Select Item'),
                                                          //   value: _value,
                                                        )
                                                      ]);
                                                },
                                              ),
                                              actions: <Widget>[
                                                FlatButton(
                                                  child: new Text("cancel"),
                                                  onPressed: () {
                                                    print("Pressed ok");
                                                    //load_sequence();
                                                    Navigator.of(context).pop();
                                                  },
                                                ),

                                                // usually buttons at the bottom of the dialog
                                                FlatButton(
                                                  child: new Text("Set all"),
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
                                                    "Please Run changed sequence before using player."),
                                                actions: <Widget>[
                                                  // usually buttons at the bottom of the dialog
                                                  new FlatButton(
                                                    child: new Text("ok"),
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
                                                      "Sequence is too large - please remove some patterns."),
                                                  actions: <Widget>[
                                                    // usually buttons at the bottom of the dialog
                                                    new FlatButton(
                                                      child: new Text("ok"),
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
                                                        "Sequence is empty - please add some patterns."),
                                                    actions: <Widget>[
                                                      // usually buttons at the bottom of the dialog
                                                      new FlatButton(
                                                        child: new Text("ok"),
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
                                                          "Some patterns in sequence are not on prop, would you like to upload them?"),
                                                      actions: <Widget>[
                                                        // usually buttons at the bottom of the dialog
                                                        new FlatButton(
                                                            child:
                                                                new Text("ok"),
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
                                                  "Are you sure you want to create a new empty sequence?"),
                                              actions: <Widget>[
                                                // usually buttons at the bottom of the dialog
                                                new FlatButton(
                                                  child: new Text("ok"),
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
                                                  child: new Text("cancel"),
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
                                        _seqAction(Icons.timer_outlined,
                                            'Times', () => timesAction()),
                                        _seqAction(
                                            Icons.brightness_6_outlined,
                                            'Bright',
                                            () => brightnessAction()),
                                        _seqAction(Icons.speed_rounded,
                                            'Speed', () => speedAction()),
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
                                  child: Row(children: const [
                                    SizedBox(width: 22),
                                    Expanded(flex: 4, child: Text('NAME')),
                                    SizedBox(
                                        width: 44,
                                        child: Text('IMAGE',
                                            textAlign: TextAlign.center)),
                                    SizedBox(width: 6),
                                    Expanded(
                                        flex: 3,
                                        child: Text('TIME (S)',
                                            textAlign: TextAlign.center)),
                                    Expanded(
                                        flex: 3,
                                        child: Text('BRIGHT',
                                            textAlign: TextAlign.center)),
                                    Expanded(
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
                        // Text, colour swatch and send button share the row
                        // width instead of fixed 120-pixel boxes (overflowed).
                        Card(child: ListTile(
                          leading: const Icon(Icons.palette_rounded, color: AppColors.orange), // 2.7
                          title: const Text('Select Colour'),
                          onTap: () {
                            showDialog(
                              context: context,
                              builder: (BuildContext context) {
                                return AlertDialog(
                                  titlePadding: const EdgeInsets.all(0.0),
                                  contentPadding: const EdgeInsets.all(0.0),
                                  content: SingleChildScrollView(
                                    child: Column(
                                      children: <Widget>[
                                        MaterialPicker(
                                          pickerColor: currentColor,
                                          onColorChanged: changeColor,
                                          enableLabel: true,
                                        ),
                                        new FlatButton(
                                          child: new Text("ok"),
                                          onPressed: () {
                                            print("Pressed ok");
                                            Navigator.of(context).pop();
                                            return false;
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                );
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
                  Card(child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Icon(Icons.brightness_high, color: AppColors.orange), const SizedBox(width: 10), Text('Brightness', style: const TextStyle(fontSize: 16))]), Slider(
                      min: 1.0,
                      max: 5.0,
                      divisions: 4,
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
                      onChanged: (newRating) {},
                      value: _sliderValue)]))),
                      Card(child: ListTile(
                          leading: const Icon(Icons.save_rounded, color: AppColors.orange), // 2.7
                          title: Text('Save brightness'),
                          subtitle: Text(
                              'Default for new patterns'),
                          trailing: IconButton(
                            icon: Icon(Icons.arrow_forward_ios),
                            onPressed: () {
                              if (!connect) {
                                Constants.pleaseconnect(context);
                              } else {
                                List<int> send = [];
                                send.add('s'.toString().codeUnits[0]);
                                send.add('b'.toString().codeUnits[0]);
                                send.add(_sliderValue
                                    .toInt()
                                    .toString()
                                    .codeUnits[0]);
                                bleCharacteristic?.write(send);

                                showDialog(
                                  context: context,
                                  builder: (BuildContext context) {
                                    // return object of type Dialog
                                    return AlertDialog(
                                      title: new Text("Info"),
                                      content:
                                          new Text("Pattern Brightness saved."),
                                      actions: <Widget>[
                                        // usually buttons at the bottom of the dialog
                                        new FlatButton(
                                          child: new Text("ok"),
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
                            },
                          ),
                          onTap: () {
                            if (!connect) {
                              Constants.pleaseconnect(context);
                            } else {
                              List<int> send = [];
                              send.add('s'.toString().codeUnits[0]);
                              send.add('b'.toString().codeUnits[0]);
                              send.add(
                                  _sliderValue.toInt().toString().codeUnits[0]);
                              bleCharacteristic?.write(send);
                              showDialog(
                                context: context,
                                builder: (BuildContext context) {
                                  // return object of type Dialog
                                  return AlertDialog(
                                    title: new Text("Info"),
                                    content:
                                        new Text("Pattern Brightness saved."),
                                    actions: <Widget>[
                                      // usually buttons at the bottom of the dialog
                                      new FlatButton(
                                        child: new Text("ok"),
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
                          })),
                      Card(child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Icon(Icons.speed_rounded, color: AppColors.orange), const SizedBox(width: 10), Text('Pattern play speed', style: const TextStyle(fontSize: 16))]), Slider(
                          min: 0.0,
                          max: 20.0,
                          divisions: 21,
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
                          onChanged: (newRating) {},
                          value: _speedValue)]))),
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
                      Card(child: ListTile(
                          leading: const Icon(Icons.terminal_rounded, color: AppColors.orange), // 2.7
                          title: Text('Custom command'),
                          subtitle: Text('Send a command directly'),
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
                                          customCommand(bleCharacteristic)),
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
                                        customCommand(bleCharacteristic)),
                              );
                            }
                          })),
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
              device: connect ? device : null),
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
