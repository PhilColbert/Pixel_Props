library Constants;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:PixelProps/compat.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every text message received from the prop over Bluetooth. The main page's
/// listener feeds this so other screens (e.g. Update prop) can react too.
final StreamController<String> propMessages =
    StreamController<String>.broadcast();

/// Every line the prop has sent this app session (and commands typed in
/// Diagnostics), oldest first, each with a mm:ss.t time. The Diagnostics
/// terminal shows this, so it can be scrolled back to the start even if
/// the page was opened later. Only the last [propLogMax] lines are kept.
final List<String> propLog = [];
const int propLogMax = 20000;

void addPropLog(String text) {
  final t = DateTime.now();
  final stamp = '${t.minute.toString().padLeft(2, '0')}:'
      '${t.second.toString().padLeft(2, '0')}.'
      '${t.millisecond ~/ 100}';
  propLog.add('$stamp  $text');
  if (propLog.length > propLogMax) {
    propLog.removeRange(0, propLog.length - propLogMax);
  }
}

const int VERSIONMAJOR=2;
const int VERSIONMINOR=7; // 2.7 was 6

/// Settings the firmware gives a prop that has never been set up. A prop
/// whose name, LED count and type are ALL still these gets the
/// "Set up your prop" pop-up when it connects.
const String DEFAULT_PROP_NAME = "my Prop";
/// Biggest pattern upload the prop accepts, in bytes, from its prop-info  // 2.7
/// reply ({-u<max bytes>). null until the prop sends it (then 30,000 is used).  // 2.7
int? propUploadLimit;  // 2.7

/// 2.7 True when the prop's firmware build (from j?, see propFirmware) is at
/// least a.b.c. false when the build isn't known.
bool propFirmwareAtLeast(int a, int b, int c) {
  final String? v = propFirmware;
  if (v == null) return false;
  final p = v.split('.').map((x) => int.tryParse(x.trim()) ?? 0).toList();
  while (p.length < 3) p.add(0);
  if (p[0] != a) return p[0] > a;
  if (p[1] != b) return p[1] > b;
  return p[2] >= c;
}

/// 2.7 A sequence time that means "stay on this item for good", shown as the
/// infinity sign. Written as a very long time in seconds (about 11.5 days) so
/// older firmware stays on the item too; 2.7.042 and later treat it as endless.
const String SEQ_FOREVER = '1000000'; // 2.7
bool seqIsForever(dynamic time) => (double.tryParse('$time') ?? 0) >= 1000000; // 2.7
String seqTimeText(dynamic time, [String unit = '']) => seqIsForever(time) ? '\u221E' : '$time$unit'; // 2.7

/// 2.7 Whether a sequence item can be played for good. Pictures, animations, No
/// Light and Random always can. A fade never: it would take days. The moving
/// effects (rainbow, flash, sparkles) need 2.7.042: older firmware ignores
/// next, back, pause and stop while it holds one.
bool seqCanBeForever(String name) { // 2.7
  if (!name.startsWith('!') || RegExp(r'^!\d\d').hasMatch(name)) return true; // 2.7 a file, or a built-in picture
  if (name == '!Fade In' || name == '!Fade Out') return false; // 2.7
  if (name == '!No Light' || name == '!Random') return true; // 2.7
  return propFirmwareAtLeast(2, 7, 42); // 2.7
} // 2.7

/// 2.7 The top brightness level: 7 on a prop whose firmware has 7 levels, 5 on
/// older firmware (it ignores 6 and 7) or when the build isn't known.
int maxBrightness() => propFirmwareAtLeast(2, 7, 40) ? 7 : 5; // 2.7

/// 2.7 Biggest single pattern upload, in bytes. Firmware 2.7.009+ streams
/// uploads over 30 KB to flash, so about 200 KB (or more if the prop's {-u
/// says so). Older firmware: its {-u reply, or 30,000.
int uploadLimitBytes() {
  if (propFirmwareAtLeast(2, 7, 9)) {
    final int u = propUploadLimit ?? 0;
    return u > 200000 ? u : 200000;
  }
  return propUploadLimit ?? 30000;
}
/// LED count picked under "Use without a prop". null when a prop is connected
/// (its own count, saved as number_leds, is used then).
int? offlineLeds;
/// Whether the connected prop's firmware has Image Lab (answers "*ft ?"):
/// null = not checked yet this connection. Cleared when a prop connects.
bool? imageLabSupported;
/// 2.7 Dragon size in tenths of a mm, from the prop's "size 372,4500" (reply to
/// j?): the unlit centre and the full width, both diameters. null: the prop
/// hasn't said (none connected, or older firmware), so the 30-LED staff is used.
({int unlit, int full})? dragonSizeMm; // 2.7

/// 2.7 Reads "size 372,4500", or null if [line] is anything else.
({int unlit, int full})? parseDragonSize(String line) { // 2.7
  final m = RegExp(r'^size (\d+),(\d+)$').firstMatch(line); // 2.7
  if (m == null) return null; // 2.7
  final s = (unlit: int.parse(m.group(1)!), full: int.parse(m.group(2)!)); // 2.7
  return s.full > 0 && s.unlit < s.full ? s : null; // 2.7
} // 2.7

/// 2.7 The unlit centre as a part of the full width, 0 to 1 (30-LED staff: 18.61 / 225 mm).
double dragonHubPart() { // 2.7
  final s = dragonSizeMm; // 2.7
  // 372,4500 is the 30-LED staff to the nearest tenth: use its exact figures, as before
  return s == null || s == (unlit: 372, full: 4500) ? 18.61 / 225.0 : s.unlit / s.full; // 2.7
} // 2.7

/// 2.7 "37.2 mm" from 372; "450 mm" from 4500.
String tenthsText(int t) => t % 10 == 0 ? '${t ~/ 10}' : '${t ~/ 10}.${t % 10}'; // 2.7
const String DEFAULT_NUMBER_LEDS = "288";
const String DEFAULT_PROP_TYPE = "h";

String? propvMa;
String? propvMi;

String propName="";
/// 2.7 True while the Update prop screen is waiting for the prop to finish
/// installing (it restarts, so losing Bluetooth is expected then).
bool updateInProgress = false; // 2.7

/// 2.7 How many pattern uploads are running. Live Motion sends nothing until it
/// is 0, as the prop would take its message as part of the pattern.
int patternUploads = 0; // 2.7

const String FIRST_START="first_start";
const String SUCCESS_MESSAGE=" You will be contacted by us very soon.";
const String PATTERN_DIRECTORY ="proppatterns";
const String LEDHOOP_WEBSITE="www.ledhoop.co.uk";
const String COUNT_FILES=PATTERN_DIRECTORY+"/count_files.php";
const String LIST_FILES=PATTERN_DIRECTORY+"/list_files.php";
const String LIST_DIRS=PATTERN_DIRECTORY+"/count_hd_directories.php";

const String HOOP_SPEED="100%";
const String POI36_SPEED="65%";
const String POI72_SPEED="80%";
const String POI128_SPEED="100%"; // 2.7 was 85%: full speed, ready for the accelerometer
const String SWORD_SPEED="85%";


String chipid_patterns_directory = "";
String chipid_patterns_string = "";

const String HTTP_HEADER="http://";

const String MY_PATTERNS="My Patterns";
const String PATTERNS_ON_HOOP="Patterns on Prop";
const String RECENTLY_DOWNLOADED="Recently Downloaded";
const String SEQUENCE_DIRECTORY="sequences";
const String TMP_DIRECTORY="tmp";
const int SHOW_MAX_NEW_PATTERNS=50;
const double sequencefontsize=12;
double brightness=5.0;


String myApplicationDocumentsDirectory="";

const int FILE_DELAY=100;
const int FILE_COPY_DELAY=1000;
const int FILE_SYSTEM=1144811; // 2.7 now only used if the prop does not send its total
/// 2.7 The prop's real storage size in bytes, from its {-d message (0 = not heard yet).
int propFileSystem = 0; // 2.7
/// 2.7 Number of patterns stored on the prop, from its {-f message (-1 = not heard yet).
int propPatternCount = -1; // 2.7
/// 2.7 Where the prop gets its spin speed, from its replies to j?, jg and js:
/// "gyro", "slider", or null until it has said. Cleared on {-n.
String? propSpinFrom; // 2.7
/// 2.7 The gyro is chosen but not answering, so the prop uses the speed setting.
/// The firmware doesn't try it again until it restarts.
bool propGyroMissing = false; // 2.7
/// 2.7 A dragon turning by its gyro: the sequence's speed does nothing.
bool dragonOnGyro() => // 2.7
    prop_type.replaceAll('\u0000', '').trim() == 'd' && // 2.7
    propSpinFrom == 'gyro' && // 2.7
    !propGyroMissing; // 2.7
String? propFirmware; // 2.7 build from the prop's reply to j?, e.g. "2.7.007"; null = not known (cleared on {-n)
/// 2.7 Most patterns a prop keeps (MAX_PATTERNS in the firmware).
const int MAX_PROP_PATTERNS = 120; // 2.7

const int INITIAL_BLE_MTU =517; // 2.7 Fastest; was 150 (Fast)
const int INITIAL_BLE_MTU_MAX_DATA=512; // 2.7 Fastest; was 147 (Fast)
/// 2.7 Where the upload speed is saved. New names (were "ble_mtu" and
/// "ble_mtu_max_data"), so phones with Fast already saved move to Fastest.
const String BLE_MTU_KEY = "ble_mtu_2"; // 2.7
const String BLE_MTU_MAX_DATA_KEY = "ble_mtu_max_data_2"; // 2.7

const int s10delay=500;
int MTU=23;
int ble_upload_packet_size=20;

const double fullpower=4.1;
const double lowpower=2.8;
const int powerupdate=5;
const int sequenceupdate=100;
//const String SAMPLE_SEQUENCE_JSON='''[["afkrc","Rainbows/afkrc.bmp","2","5"],["firey","Psychedelics/firey.bmp","3","2"]]''';

// 2.7 firmware 2.7.007: only !00fabricbl is built in. The other 19 sample pictures are
// uploaded as files (pages.dart _uploadSamples), so the sample uses their plain names.
const String SAMPLE_SEQUENCE_JSON='''
[
["!Rainbow","Specials/Rainbow.bmp","3","5","100%"],
["!00fabricbl","Fabrics/fabricbl.bmp","10","5","100%"],
["!Fade Out","Specials/Fade Out.bmp","10","5","100%"],
["spiral","Fabrics/spiral.bmp","10","5","100%"],
["!Flash RGB","Specials/Flash RGB.bmp","10","5","100%"],
["mooncake","Fabrics/mooncake.bmp","10","5","100%"],
["SM_sine","Motion/SM_sine.bmp","10","5","100%"],
["a62","Fabrics/a62.bmp","10","5","100%"],
["burst_blue_sun","Psychedelics/burst_blue_sun.bmp","10","5","100%"],
["!Fade In","Specials/Fade In.bmp","10","5","100%"],
["flake1","Pictures/flake1.bmp","10","5","100%"],
["sacred_honeycomb_teal","Textures/sacred_honeycomb_teal.bmp","10","5","100%"],
["zbears2","Pictures/zbears2.bmp","10","4","100%"],
["chaser_sparkle","Chasers/chaser_sparkle.bmp","10","5","100%"],
["!R Rotate","Specials/R Rotate.bmp","10","5","100%"],
["science_rbw_waveform","Strobes/science_rbw_waveform.bmp","10","5","100%"],
["greek_rainbow_01","Rainbows/greek_rainbow_01.bmp","10","5","100%"],
["!Random","Specials/Random.bmp","10","5","100%"],
["element_flames_blue_2","Strobes/element_flames_blue_2.bmp","10","5","100%"],
["flower_of_life_rainbow_1","Rainbows/flower_of_life_rainbow_1.bmp","10","5","100%"],
["arrow_blue_green","Rainbows/arrow_blue_green.bmp","10","5","100%"],
["burst_flower_rbw","Pictures/burst_flower_rbw.bmp","10","5","100%"],
["cretan_meander_rbw","Rainbows/cretan_meander_rbw.bmp","10","5","100%"],
["!Sparkles","Specials/Sparkles.bmp","10","5","100%"],
["element_lightning_sunset","Strobes/element_lightning_sunset.bmp","10","5","100%"],
["snowfall","Motion/snowfall.bmp","10","5","100%"],
["stars_grad_sunset_sparkle","Pictures/stars_grad_sunset_sparkle.bmp","10","5","100%"],
["!No Light","Specials/No Light.bmp","2","5","100%"]
]
''';

const String SAMPLE_SEQUENCE_FILENAME="sample_sequences";
const String CURRENT_SEQUENCE="current_sequence";

String defaultspeed="100%";

const bool debug=true;
const bool debug1=false;

const String POWERATSTART="power_at_start";
const String PROP_TYPE="prop_type";
String prop_type="h";

const String HOOPCHAR="h";
const String POI36CHAR="3";
const String POI72CHAR="7";
const String POI128CHAR="1";
const String SWORDCHAR="s";

const int MAXSEQUENCELENGTH=5000;

const String files_list_downloaded="files_list_downloaded";

final alphanumeric = RegExp(r'^[a-zA-Z0-9]+$');
final alphanumericspace = RegExp(r'^[a-zA-Z0-9 ]+$');

bool sequence_changed=false;

double screen_width=0;
double screen_height=0;

String multipropname="";
String connect_to_prop="n";

void pleaseconnect(BuildContext context)
{
  showDialog(
        context: context,
        builder: (BuildContext context) {
          // return object of type Dialog
          return AlertDialog(
            title: new Text("Warning"),
            content: new Text("No prop connected - please return to main page and connect."),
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

  Future<bool> sendData(String data, BluetoothCharacteristic? bleCharacteristic) async 
  {
    

        List<int> send = [];
  
        for (int f=0;f<data.length;f++)
        {
          send.add(data.codeUnitAt(f));
        }
        await Future.delayed(Duration(milliseconds: 500));
        await bleCharacteristic?.write(send);
        

        return true;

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

    await Future.delayed(Duration(milliseconds: 500));

    return preferences.getInt(nameKey);

  }


    Future<bool> saveDataInt(String nameKey, int inty) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    await Future.delayed(Duration(milliseconds: 500));

    return await preferences.setInt(nameKey, inty);

  }


