/* Pixel Props

2.3 

Sequence Player
Battery Monitor
Prop Type
Pattern play speed
pattern play speed in seq.
run app with no connect.
new directory for each prop.
Multi Prop.
Share sequence via email / whatapp.
improved connection

*/

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/splash.dart';
import 'package:PixelProps/compat.dart';
import 'package:PixelProps/ui_kit.dart';  // 2.7
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:PixelProps/widgets.dart';
import 'package:PixelProps/prop_finder.dart';
import 'package:PixelProps/pages.dart';
import 'package:PixelProps/offline_prop.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:PixelProps/constants.dart' as Constants;
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:PixelProps/progress_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path/path.dart' as p;
import 'package:flutter/services.dart';

void main() {
  runApp(FlutterBlueApp());
}

class MyAppBar extends StatefulWidget implements PreferredSizeWidget {
  MyAppBar({Key? key})
      : preferredSize = Size.fromHeight(kToolbarHeight),
        super(key: key);

  @override
  final Size preferredSize; // default is 56.0

  @override
  _MyAppBarState createState() => _MyAppBarState();
}

class _MyAppBarState extends State<MyAppBar> {
  @override
  Widget build(BuildContext context) {
    return AppBar(
        centerTitle: true, // title in the middle (was on the left)
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(),
            const SizedBox(width: 10),
            Flexible(
              child: Text.rich(
                TextSpan(children: [
                  const TextSpan(text: 'Pixel Props '),
                  TextSpan(
                      text: 'nearby',
                      style: TextStyle(
                          color: AppColors.subtitleText,
                          fontWeight: FontWeight.w400)),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            icon: Icon(Icons.close),
            tooltip: 'Exit App',
            onPressed: () {
              SystemChannels.platform.invokeMethod('SystemNavigator.pop');
              exit(0);

              setState(() {});
            },
          )
        ]);
  }
}

class FlutterBlueApp extends StatelessWidget {
  FlutterBlueApp({Key? key}) : super(key: key);

  // Kept outside the widget so it survives rebuilds (widgets are immutable).
  static bool checkedfornewpatterns = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      color: AppColors.orange,
      theme: pixelPropsTheme,
      debugShowCheckedModeBanner: false,
      home: PixelPropsSplash(
          child: StreamBuilder<BluetoothAdapterState>(
          stream: FlutterBluePlus.adapterState,
          initialData: BluetoothAdapterState.unknown,
          builder: (c, snapshot) {
            final state = snapshot.data ?? BluetoothAdapterState.unknown;
            if (state == BluetoothAdapterState.on) {
              bool check;
              if (checkedfornewpatterns) {
                check = true;

                return FindDevicesScreen(checkedfornewpatterns: check);
              } else {
                check = false;
                checkedfornewpatterns = true;
                return FindDevicesScreen(checkedfornewpatterns: check);
              }
            }
            return BluetoothOffScreen(state: state);
          })),
    );
  }
}

class BluetoothOffScreen extends StatelessWidget {
  const BluetoothOffScreen({Key? key, required this.state}) : super(key: key);

  final BluetoothAdapterState state;

  @override
  Widget build(BuildContext context) {
    return Scaffold(  // 2.7
      backgroundColor: AppColors.background,  // 2.7
      body: SafeArea(  // 2.7
        child: Center(  // 2.7
          child: Padding(  // 2.7
            padding: const EdgeInsets.all(28),  // 2.7
            child: Column(  // 2.7
              mainAxisSize: MainAxisSize.min,  // 2.7
              children: <Widget>[  // 2.7
                const PPLogo(size: 96),  // 2.7
                const SizedBox(height: 24),  // 2.7
                Row(  // 2.7
                  mainAxisSize: MainAxisSize.min,  // 2.7
                  children: [  // 2.7
                    const Icon(Icons.bluetooth_disabled_rounded,  // 2.7
                        color: AppColors.orange, size: 28),  // 2.7
                    const SizedBox(width: 8),  // 2.7
                    Text(  // 2.7
                        state == BluetoothAdapterState.off  // 2.7
                            ? 'Bluetooth is off'  // 2.7
                            : 'Bluetooth isn\'t ready',  // 2.7
                        style: heading(size: 22, colour: AppColors.text)),  // 2.7
                  ],  // 2.7
                ),  // 2.7
                const SizedBox(height: 10),  // 2.7
                const Text(  // 2.7
                  'Pixel Props uses Bluetooth to find and control your props. Turn it on to carry on.',  // 2.7
                  textAlign: TextAlign.center,  // 2.7
                  style: TextStyle(color: AppColors.subtitleText, fontSize: 14.5),  // 2.7
                ),  // 2.7
                if (Platform.isAndroid && state == BluetoothAdapterState.off) ...[  // 2.7
                  const SizedBox(height: 22),  // 2.7
                  PrimaryButton(  // 2.7
                    icon: Icons.bluetooth_rounded,  // 2.7
                    label: 'Turn on Bluetooth',  // 2.7
                    onPressed: () async {  // 2.7
                      try {  // 2.7
                        await FlutterBluePlus.turnOn();  // 2.7
                      } catch (_) {}  // 2.7
                    },  // 2.7
                  ),  // 2.7
                ],  // 2.7
              ],  // 2.7
            ),  // 2.7
          ),  // 2.7
        ),  // 2.7
      ),  // 2.7
    );  // 2.7
  }
}

// ignore: must_be_immutable
class FindDevicesScreen extends StatelessWidget {
  bool checkedfornewpatterns;

  FindDevicesScreen({Key? key, required this.checkedfornewpatterns})
      : super(key: key);
  int files_already_downloaded = 0;
  List<String> files_list_downloaded = [];
  List<String> latest_patterns = [];
  String deviceconnectedname = "";

// change to shared prefs.

  Future<bool> saveDataString(String nameKey, String data) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    return await preferences.setString(nameKey, data);
  }

  Future<String> loadDataString(String nameKey, String nullRet) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    await Future.delayed(Duration(milliseconds: 1250));

    if (preferences.getString(nameKey) == null) {
      return (nullRet);
    }

    return preferences.getString(nameKey)!;
  }

  Future<int?> loadDataInt(String nameKey) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    await Future.delayed(Duration(milliseconds: 1250));
    return preferences.getInt(nameKey);
  }

  Future<void> loadData() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    await Future.delayed(Duration(milliseconds: 1250));

    files_already_downloaded =
        preferences.getInt("files_already_downloaded") ?? 0;

    files_list_downloaded =
        preferences.getStringList(Constants.files_list_downloaded) ??
            [];

    latest_patterns =
        preferences.getStringList("latest_patterns") ?? [];

    //files_already_downloaded=0;
    // files_list_downloaded=[];
  }

  Future<bool> saveStringList(String nameKey, List<String> data) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    return await preferences.setStringList(nameKey, data);
  }

  Future<bool> saveDataInt(String nameKey, int data) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    return await preferences.setInt(nameKey, data);
  }

  Future<void> download_patterns(BuildContext context) async {
    // await Future.delayed(Duration(seconds: 1));

    ProgressDialog pr;
    //  pr = new ProgressDialog(context);
    pr = new ProgressDialog(context,
        type: ProgressDialogType.Download,
        isDismissible: false,
        showLogs: true);

    pr.style(
        message: 'Downloading Patterns...',
        borderRadius: 10.0,
        backgroundColor: AppColors.surface,
        progressWidget: CircularProgressIndicator(),
        elevation: 10.0,
        progress: 0.0,
        maxProgress: 100.0,
        progressTextStyle: TextStyle(
            color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
        messageTextStyle: TextStyle(
            color: AppColors.text, fontSize: 19.0, fontWeight: FontWeight.w600));

    pr.show();

    final directory = await getApplicationDocumentsDirectory();

    var urlfilelist = Constants.HTTP_HEADER +
        Constants.LEDHOOP_WEBSITE +
        "/" +
        Constants.LIST_FILES;
    String file_list = await http.read(Uri.parse(urlfilelist));
    var parsedJson = json.decode(file_list);
//     print('${parsedJson.runtimeType} : $parsedJson');
    int patternprocessed = 0;
    int favadded = 0;

    //  await saveDataInt("files_already_downloaded",parsedJson.length);

    String direc = directory.path;
    Directory list_dir = new Directory("$direc/" +
        Constants.PATTERN_DIRECTORY +
        "/" +
        Constants.RECENTLY_DOWNLOADED +
        "/");

    List contents = list_dir.existsSync() ? list_dir.listSync() : [];
    for (var fileOrDir in contents) {
      if (fileOrDir is File) {
        print("is a file");
        print(fileOrDir);
        fileOrDir.deleteSync();
      } else if (fileOrDir is Directory) {
        print("is a ");
        print(fileOrDir.path);
      }
    }

    latest_patterns = [];
    for (int i = 0; i < parsedJson.length; i++) {
      patternprocessed++;

      pr.update(
        progress:
            ((patternprocessed / parsedJson.length) * 100).round().toDouble(),
        message: "Downloading patterns.....",
        progressWidget: Container(
            padding: EdgeInsets.all(8.0), child: CircularProgressIndicator()),
        maxProgress: 100.0,
        progressTextStyle: TextStyle(
            color: AppColors.text, fontSize: 13.0, fontWeight: FontWeight.w400),
        messageTextStyle: TextStyle(
            color: AppColors.text, fontSize: 19.0, fontWeight: FontWeight.w600),
      );

      var keypair = parsedJson[i];

      if (!files_list_downloaded.contains(keypair["file"])) {
        print("copying");
        print(Constants.HTTP_HEADER +
            Constants.LEDHOOP_WEBSITE +
            "/" +
            Constants.PATTERN_DIRECTORY +
            "/" +
            keypair["file"]);
        print("to");
        print(directory.path +
            "/" +
            Constants.PATTERN_DIRECTORY +
            "/" +
            keypair["file"]);
        Dio dio = new Dio();
        //  Response response =
        dio.download(
            Constants.HTTP_HEADER +
                Constants.LEDHOOP_WEBSITE +
                "/" +
                Constants.PATTERN_DIRECTORY +
                "/" +
                keypair["file"],
            directory.path +
                "/" +
                Constants.PATTERN_DIRECTORY +
                "/" +
                keypair["file"]);
        //            print (response.statusMessage);
        files_list_downloaded.add(keypair["file"]);

        if (favadded < Constants.SHOW_MAX_NEW_PATTERNS) {
          latest_patterns.add(keypair["file"]);
          favadded++;
        }

        await Future.delayed(Duration(milliseconds: Constants.FILE_DELAY));
      } else {
        String f = keypair["file"];
        print("file $f already downloaded");
      }

      //print(response.data);

    }

    await Future.delayed(Duration(milliseconds: Constants.FILE_COPY_DELAY));

    for (int i = 0; i < latest_patterns.length; i++) {
      print("copy new fav");
      print(directory.path +
          "/" +
          Constants.PATTERN_DIRECTORY +
          "/" +
          latest_patterns[i]);
      File f = File(directory.path +
          "/" +
          Constants.PATTERN_DIRECTORY +
          "/" +
          latest_patterns[i]);
      print("to");
      print(directory.path +
          "/" +
          Constants.PATTERN_DIRECTORY +
          "/" +
          Constants.RECENTLY_DOWNLOADED +
          "/" +
          p.basename(latest_patterns[i]));
      f.copySync(directory.path +
          "/" +
          Constants.PATTERN_DIRECTORY +
          "/" +
          Constants.RECENTLY_DOWNLOADED +
          "/" +
          p.basename(latest_patterns[i]));
    }

    saveStringList("latest_patterns", latest_patterns);
    saveStringList("files_list_downloaded", files_list_downloaded);
    saveDataInt("files_already_downloaded", parsedJson.length);

    await pr.hide();

    if (context.mounted) Navigator.of(context).pop();
  }

  Future<void> _asyncAction(BuildContext context) async {
    // await Future.delayed(Duration(seconds: 1));

    var connectivityResult = await (Connectivity().checkConnectivity());

    final directory = await getApplicationDocumentsDirectory();
    String direc = directory.path;

    String firststart = await loadDataString(Constants.FIRST_START, "Y");

    if (firststart == "Y") {
      Constants.saveDataInt(Constants.BLE_MTU_KEY, Constants.INITIAL_BLE_MTU); // 2.7 was "ble_mtu"
      Constants.saveDataInt(
          Constants.BLE_MTU_MAX_DATA_KEY, Constants.INITIAL_BLE_MTU_MAX_DATA); // 2.7 was "ble_mtu_max_data"

      Directory patts =
          new Directory(directory.path + "/" + Constants.PATTERN_DIRECTORY);
      if (!patts.existsSync()) {
        patts.createSync();
        print("Creating Directory " + patts.path);
      }

      if (!Directory(directory.path +
              "/" +
              Constants.PATTERN_DIRECTORY +
              "/" +
              Constants.MY_PATTERNS)
          .existsSync()) {
        new Directory(directory.path +
                "/" +
                Constants.PATTERN_DIRECTORY +
                "/" +
                Constants.MY_PATTERNS)
            .createSync();
      }
//creating a pattern on hoop directory , thats not used, just as a marker.
// when reading this, we move into the chipid dir.

      if (!Directory(directory.path +
              "/" +
              Constants.PATTERN_DIRECTORY +
              "/" +
              Constants.PATTERNS_ON_HOOP)
          .existsSync()) {
        new Directory(directory.path +
                "/" +
                Constants.PATTERN_DIRECTORY +
                "/" +
                Constants.PATTERNS_ON_HOOP)
            .createSync();
      }
      if (!Directory(directory.path +
              "/" +
              Constants.PATTERN_DIRECTORY +
              "/" +
              Constants.RECENTLY_DOWNLOADED)
          .existsSync()) {
        new Directory(directory.path +
                "/" +
                Constants.PATTERN_DIRECTORY +
                "/" +
                Constants.RECENTLY_DOWNLOADED)
            .createSync();
      }
      if (!Directory(directory.path + "/" + Constants.SEQUENCE_DIRECTORY)
          .existsSync()) {
        new Directory(directory.path + "/" + Constants.SEQUENCE_DIRECTORY)
            .createSync();
      }
      if (!Directory(directory.path + "/" + Constants.TMP_DIRECTORY)
          .existsSync()) {
        new Directory(directory.path + "/" + Constants.TMP_DIRECTORY)
            .createSync();
      }

      //  if (files_already_downloaded==0)
      //    {

      // create the sample sequence the hoop will run off.
      print(Constants.SAMPLE_SEQUENCE_JSON);
      File f = new File(directory.path +
          "/" +
          Constants.SEQUENCE_DIRECTORY +
          "/" +
          Constants.SAMPLE_SEQUENCE_FILENAME);
      f.writeAsStringSync(Constants.SAMPLE_SEQUENCE_JSON);
      saveDataString(
          Constants.CURRENT_SEQUENCE, Constants.SAMPLE_SEQUENCE_FILENAME);

      saveDataString(Constants.POWERATSTART, 'y');
    }

    if (connectivityResult.contains(ConnectivityResult.mobile) ||
        connectivityResult.contains(ConnectivityResult.wifi) ||
        connectivityResult.contains(ConnectivityResult.ethernet)) {
      var url = Constants.HTTP_HEADER +
          Constants.LEDHOOP_WEBSITE +
          "/" +
          Constants.COUNT_FILES;

      print(url);
      //   var response = await http.get(url);

      //find how many files downloaded already, if not set to zero.

      //load current details
      await loadData();

      Dio dio = new Dio();
      Response? response;
      try {
        response = await dio.get(url);
        print(url);
        print(response.data.toString());
      } catch (e) {
        print(e.toString());
      }

      // print(response.statusCode);
      //  print(response.statusMessage);

      if (!context.mounted) return;
      if (response == null || response.statusCode != 200) {
        showDialog(
          context: context,
          builder: (BuildContext context) {
            // return object of type Dialog
            return AlertDialog(
              title: new Text("Warning"),
              content: new Text(
                  "Couldn't download the patterns. Check you're connected to the internet, then restart the app and try again."),  // 2.7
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
      } else {
        String files_online_s = response.data.toString();
        int files_online = int.parse(response.data.toString());
/*remove
final directory = await getApplicationDocumentsDirectory();
 print (Constants.SAMPLE_SEQUENCE_JSON);
            File f=new File (directory.path+"/"+Constants.SEQUENCE_DIRECTORY+"/"+Constants.SAMPLE_SEQUENCE_FILENAME);


            f.writeAsStringSync(Constants.SAMPLE_SEQUENCE_JSON);
            saveDataString(Constants.CURRENT_SEQUENCE,Constants.SAMPLE_SEQUENCE_FILENAME); 
*/
        //create directory structure and sequences dir if files_online is 0

        if (firststart == "Y") {
          var url_dir_list = Constants.HTTP_HEADER +
              Constants.LEDHOOP_WEBSITE +
              "/" +
              Constants.LIST_DIRS;
          String dir_list = await http.read(Uri.parse(url_dir_list));
          var parsedJson = json.decode(dir_list);
          //     print('${parsedJson.runtimeType} : $parsedJson');
          for (int i = 0; i < parsedJson.length; i++) {
            var keypair = parsedJson[i];
            print("creating " +
                directory.path +
                "/" +
                Constants.PATTERN_DIRECTORY +
                "/" +
                keypair["directory"]);

            Directory dirs = new Directory(directory.path +
                "/" +
                Constants.PATTERN_DIRECTORY +
                "/" +
                keypair["directory"]);
            if (!dirs.existsSync()) {
              dirs.createSync();
              print("Creating Directory " + dirs.path);
            }
          }
          saveDataString(Constants.FIRST_START, "n");
        }
        //   }

        if (files_online > files_already_downloaded) {
          //create directory structure if files_online is 0
          var url_file_list = Constants.HTTP_HEADER +
              Constants.LEDHOOP_WEBSITE +
              "/" +
              Constants.LIST_FILES;
          await http.read(Uri.parse(url_file_list));

          if (!context.mounted) return;
          showDialog(
            context: context,
            builder: (BuildContext context) {
              // return object of type Dialog
              return AlertDialog(
                title: new Text("Pixel Props"),
                content: new Text(
                    "There are are new patterns available - press ok to download. Patterns downloaded $files_already_downloaded: , Patterns available: $files_online_s);"),
                actions: <Widget>[
                  // usually buttons at the bottom of the dialog
                  new Container(
                      child: Row(
                    children: [
                      FlatButton(
                        child: new Text("OK"),  // 2.7
                        onPressed: () {
                          print("Pressed ok");

                          download_patterns(context);

                          // Navigator.of(context).pop();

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
        }
      }
    } else {
      showDialog(
          context: context,
          builder: (BuildContext context) {
            // return object of type Dialog
            return AlertDialog(
              title: new Text("Info"),
              content: new Text(
                  "No internet connection, so new patterns can't be checked or downloaded."),  // 2.7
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
          });
    }
  }

  void dontcare(var e) {}

  /// 2.7 Drops whatever an earlier attempt left open (or still trying), then
  /// starts one fresh connection. Finishes once connecting has started; the
  /// next page waits for it to complete.
  Future<void> _freshConnect(BluetoothDevice d) async { // 2.7
    try { // 2.7
      await d.disconnect(queue: false).timeout(const Duration(seconds: 5)); // 2.7
    } catch (e) { // 2.7
      dontcare(e); // 2.7
    } // 2.7
    d.connect(autoConnect: false).catchError((e) { // 2.7 moved here from the prop's onTap
      dontcare(e); // 2.7
    }); // 2.7
  } // 2.7

  void deviceConnected(String deviceName) {
    print("Main - Device HAS DISCONNECTED");
  }

  /// One continuous scan while this screen is open: new props appear as
  /// they're switched on, signal strength updates live, and a prop that
  /// stops advertising drops off the list after 6 seconds. (Restarting a
  /// short scan every few seconds would hit Android's limit of 5 scan
  /// starts per 30 seconds.)
  Future<void> _startScan() async {
    try {
      if (!FlutterBluePlus.isScanningNow) {
        await FlutterBluePlus.startScan(
          continuousUpdates: true,
          removeIfGone: const Duration(seconds: 6),
        );
      }
    } catch (e) {
      dontcare(e);
    }
  }

  /// Stops scanning, opens [page], and starts scanning again on return.
  Future<void> _openPage(BuildContext context, WidgetBuilder page) async {
    try {
      await FlutterBluePlus.stopScan();
    } catch (e) {
      dontcare(e);
    }
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: page));
    _startScan();
  }

  String _deviceName(BluetoothDevice d) => d.platformName.isNotEmpty
      ? d.platformName
      : d.advName;

//bool deviceconnected=false;

  @override
  Widget build(BuildContext context) {
    if (!checkedfornewpatterns) {
      _asyncAction(context);
      checkedfornewpatterns = true;
    }

    _startScan();

    return Scaffold(
      //appBar: AppBar(
      //     title: Text('Find your Prop'),
      // ),
      appBar: MyAppBar(),

      body: RefreshIndicator(
        onRefresh: () async {
          print("REEEEEEEEEEEEFREASHING");
          await _startScan();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(14, 12, 14, 4),
                child: LedStrip(rainbow: true),
              ),
              StreamBuilder<List<ScanResult>>(
                stream: FlutterBluePlus.scanResults,
                initialData: const [],
                builder: (c, snapshot) {
                  List<ScanResultTile> scanRes = [];
                  List<PropKind> kinds = [];
                  final results = snapshot.data ?? const <ScanResult>[];

                  for (int i = 0; i < results.length; i++) {
                    ScanResult result = results.elementAt(i);
                    if (isPixelProp(result)) {
                      print("found a prop");
                      kinds.add(PropKind.fromScan(result));
                      scanRes.add(
                        ScanResultTile(
                          result: result,
                          index: scanRes.length,
                          onTap: () {
                            Future<void>? ready; // 2.7 connect once per tap, even if the page is built again
                            _openPage(context, (context) {
                              ready ??= _freshConnect(result.device); // 2.7
                              deviceconnectedname = _deviceName(result.device);

                              return Pages(device: result.device, connect: true, ready: ready); // 2.7 ready
                            });
                          },
                        ),
                      );
                    } else {
                      print("not a hoop");
                    }
                  }

                  return Column(children: <Widget>[
                    // Person with phone; waves while searching, a link to
                    // each prop found.
                    StreamBuilder<bool>(
                      stream: FlutterBluePlus.isScanning,
                      initialData: FlutterBluePlus.isScanningNow,
                      builder: (c, scanSnap) {
                        final bool scanning = scanSnap.data ?? false;
                        final int n = scanRes.length;
                        String status;
                        Color statusColour = AppColors.subtitleText;
                        if (n > 0) {
                          status = n == 1 ? 'Found 1 prop' : 'Found $n props';
                        } else if (scanning) {
                          status = 'Looking for props…';
                        } else {
                          status =
                              'No props found. Pull down or tap search to look again.';
                          statusColour = AppColors.mutedText;
                        }
                        return Column(children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: PropScene(scanning: scanning, props: kinds),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
                            child: Text(status,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: statusColour,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500)),
                          ),
                        ]);
                      },
                    ),
                    ...scanRes,
                  ]);
                },
              ),
              StreamBuilder<List<BluetoothDevice>>(
                stream: Stream.periodic(Duration(seconds: 3))
                    .map((_) => FlutterBluePlus.connectedDevices),
                initialData: const [],
                builder: (c, snapshot) => Column(
                  children: (snapshot.data ?? const <BluetoothDevice>[])
                      .map((d) => ListTile(
                            title: Text(_deviceName(d)),
                            subtitle: Text(d.remoteId.toString()),
                            trailing: StreamBuilder<BluetoothConnectionState>(
                              stream: d.connectionState,
                              initialData:
                                  BluetoothConnectionState.disconnected,
                              builder: (c, snapshot) {
                                if (snapshot.data ==
                                    BluetoothConnectionState.connected) {
                                  return RaisedButton(
                                    child: Text('OPEN'),
                                    onPressed: () => _openPage(
                                        context,
                                        (context) =>
                                            Pages(device: d, connect: true)),
                                  );
                                }

                                return Text(snapshot.data?.name ?? "");
                              },
                            ),
                          ))
                      .toList(),
                ),
              ),

              const Padding(
                padding: EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: LedStrip(rainbow: false),
              ),
              // Every prop type the app supports
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    for (final g in PropGlyph.values)
                      if (g != PropGlyph.unknown) PropIcon(g, size: 30),
                  ],
                ),
              ),
              // Room so the buttons at the bottom don't cover the icons
              const SizedBox(height: 84),
            ],
          ),
        ),
      ),
      // Bottom centre (was bottom right): open the app without a prop, then search / stop.
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.extended(
            heroTag: 'noProp',
            tooltip: 'Open the app without connecting to a prop',
            backgroundColor: AppColors.surfaceRaised,
            foregroundColor: AppColors.cyan,
            shape: const StadiumBorder(
                side: BorderSide(color: AppColors.cyan, width: 1.2)),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Use without a prop',
                style: TextStyle(fontWeight: FontWeight.w600)),
            onPressed: () async {
              // Ask which prop first, so patterns are made for the right one
              if (!await chooseOfflineProp(context) || !context.mounted) return;
              _openPage(
                  context, (context) => Pages(device: null, connect: false));
            },
          ),
          const SizedBox(width: 12),
          StreamBuilder<bool>(
            stream: FlutterBluePlus.isScanning,
            initialData: false,
            builder: (c, snapshot) {
              if (snapshot.data ?? false) {
                return FloatingActionButton(
                  heroTag: 'scan',
                  tooltip: 'Stop searching',
                  child: const Icon(Icons.stop_rounded),
                  onPressed: () => FlutterBluePlus.stopScan(),
                  backgroundColor: AppColors.cyanDim,
                  foregroundColor: AppColors.cyan,
                );
              } else {
                return FloatingActionButton(
                    heroTag: 'scan',
                    tooltip: 'Search for props',
                    child: const Icon(Icons.search_rounded),
                    onPressed: () => _startScan());
              }
            },
          ),
        ],
      ),
    );
  }
}
