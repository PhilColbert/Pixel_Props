import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/compat.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'package:PixelProps/constants.dart' as Constants;
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:path/path.dart' as p;
import 'dart:convert';
//import 'package:esys_flutter_share/esys_flutter_share.dart';
import 'package:share_plus/share_plus.dart';

class LoadSaveSequence extends StatefulWidget {
  //UpdateHoop({Key key, this.bleCharacteristic}) : super(key: key);
  final List jsonList;
  final String sequence_file_name;
  LoadSaveSequence(this.jsonList, this.sequence_file_name);

  @override
  State<StatefulWidget> createState() {
    //  device.discoverServices();

    //  _asyncAction();
    return new LoadSaveSequenceState(jsonList, this.sequence_file_name);
    //return new LoadSaveSequenceState(jsonList);
  }
}

class LoadSaveSequenceState extends State<LoadSaveSequence> {
  List jsonList = [];
  String sequence_file_name;
  LoadSaveSequenceState(this.jsonList, this.sequence_file_name);

  final TextEditingController routerController = TextEditingController();
  final TextEditingController passWordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final alphanumeric = RegExp(r'^[a-zA-Z0-9]+$');
  final alphanumericspace = RegExp(r'^[a-zA-Z0-9 ]+$');
  bool _result = false;
  late Directory list_dir;
  List<File> seqlist = [];
  String current_sequence = "";
  String direc = "";
  String? sf;

  late TextEditingController sequencenamecontroller;

  Future<bool> saveDataString(String nameKey, String data) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    return await preferences.setString(nameKey, data);
  }

  Future<String?> loadDataString(String nameKey) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();

    await Future.delayed(Duration(milliseconds: 500));

    return preferences.getString(nameKey);
  }

  Future shareit(File sharef) async {
    await Future.delayed(Duration(milliseconds: 500));
    // final ByteData bytes = await rootBundle.load('assets/image1.png');

    // await Share.file('hidef sequence', fname, bytes, 'text/plain', text: 'my shared sequence');

    await SharePlus.instance.share(ShareParams(files: [XFile(sharef.path)]));
  }

  void listfiles() {
    list_dir = new Directory(direc + "/" + Constants.SEQUENCE_DIRECTORY);

    print("Creating Sequence Lists - finish");

    seqlist = [];
    List contents = list_dir.listSync();
    for (var fileOrDir in contents) {
      if (fileOrDir is File) {
        print("is a file");
        print(fileOrDir);
        seqlist.add(fileOrDir);
      } else if (fileOrDir is Directory) {
        //     print ("is a ");
        //     print(fileOrDir.path);
      }
    }
  }

  Future<bool> _asyncAction() async {
    final directory = await getApplicationDocumentsDirectory();
    direc = directory.path;

    list_dir =
        new Directory(directory.path + "/" + Constants.SEQUENCE_DIRECTORY);

    print("Creating Sequence Lists - finish");

    List contents = list_dir.listSync();
    for (var fileOrDir in contents) {
      if (fileOrDir is File) {
        print("is a file");
        print(fileOrDir);
        seqlist.add(fileOrDir);
      } else if (fileOrDir is Directory) {
        //     print ("is a ");
        //     print(fileOrDir.path);
      }
    }

    current_sequence = await loadDataString(Constants.CURRENT_SEQUENCE) ??
        Constants.SAMPLE_SEQUENCE_FILENAME;

    return true;
  }

  void submit() {
    // First validate form.
    if (this._formKey.currentState!.validate()) {
      _formKey.currentState!.save(); // Save our form now.
    }
  }

  @override
  void initState() {
    sequencenamecontroller = TextEditingController(text: sequence_file_name);

    super.initState();
    _asyncAction().then((result) {
      // If we need to rebuild the widget with the resulting data,
      // make sure to use `setState`
      if (!mounted) return;
      setState(() {
        _result = result;
      });
    });
  }

  void SaveFile(String savefile) {
    File f =
        new File(direc + "/" + Constants.SEQUENCE_DIRECTORY + "/" + savefile);

    sf = direc + "/" + Constants.SEQUENCE_DIRECTORY + "/" + savefile;
    //  f.writeAsStringSync(Constants.SAMPLE_SEQUENCE_JSON);

    print(jsonList);
    print(json.encode(jsonList));
    f.writeAsStringSync(json.encode(jsonList));

    //   Navigator.of(context).pop();

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
// Build a Form widget using the _formKey created above.

    if (_result == false) {
      // This is what we show while we're loading
      return Container(
        decoration: BoxDecoration(color: AppColors.background),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '''Listing Sequences''',
                style: TextStyle(
                    fontSize: 14,
                    fontStyle: FontStyle.normal,
                    color: AppColors.text),
              ),
              Text(
                '',
                style: TextStyle(
                    fontSize: 14,
                    fontStyle: FontStyle.normal,
                    color: AppColors.text),
              ),
              SpinKitFadingCircle(
                color: AppColors.orange,
                size: 50.0,
              ),
            ],
          ),
        ),
      );
    } else {
      List<Row> rowlist = [];

      listfiles();

      seqlist.forEach((f) {
        print("Seq files are");
        print(f);
        rowlist.add(new Row(
            mainAxisSize: MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16.0),
                child: Container(width: 120, child: Text(p.basename(f.path))),
              ),
              Padding(
                  padding: const EdgeInsets.all(3.0),
                  child: GestureDetector(
                      onTap: () {
                        File def = new File(f.path);
                        def.deleteSync();
                        setState(() {});
                      },
                      child: Container(
                        child:
                            //Image.file(patternlist[i], width:30)
                            //Image.asset(entity.path,
                            //  height: 40.0),
                            //Image.asset('assets/images/gif/upload.gif'),
                            FlatButton(
                          child: Text('Load',
                              style: TextStyle(color: AppColors.onAccent)),
                          onPressed: () {
                            saveDataString(Constants.CURRENT_SEQUENCE, f.path);
                            current_sequence = f.readAsStringSync();

                            ///  Navigator.of(context).pop();
                            Navigator.pop(context, f.path);
                          },
                          color: AppColors.orange,
                        ),
                      ))),
              Padding(
                  padding: const EdgeInsets.all(3.0),
                  child: GestureDetector(
                      onTap: () {
                        File def = new File(f.path);
                        def.deleteSync();
                        setState(() {});
                      },
                      child: Container(
                        child:
                            //Image.file(patternlist[i], width:30)
                            //Image.asset(entity.path,
                            //  height: 40.0),
                            //Image.asset('assets/images/gif/upload.gif'),
                            FlatButton(
                          child: Text('Share',
                              style: TextStyle(color: AppColors.onAccent)),
                          onPressed: () {
                            //  saveDataString(Constants.CURRENT_SEQUENCE,f.path);
                            //  current_sequence=f.readAsStringSync();

                            ///  Navigator.of(context).pop();
                            //   Navigator.pop(context, f.path);
                            shareit(f);
                          },
                          color: AppColors.orange,
                        ),
                      ))),
              Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16.0),
                  child: GestureDetector(
                      onTap: () {
                        File def = new File(f.path);
                        def.deleteSync();
                        setState(() {});
                      },
                      child: Container(
                        width: 40,
                        child:
                            //Image.file(patternlist[i], width:30)
                            //Image.asset(entity.path,
                            //  height: 40.0),
                            //Image.asset('assets/images/gif/upload.gif'),
                            Icon(
                          Icons.delete,
                          color: AppColors.orange,
                        ),
                      ))),
            ]));
      });

      double height = MediaQuery.of(context).size.height;
      var padding = MediaQuery.of(context).padding;
      double height3 = height - padding.top - kToolbarHeight - 150;

      return Scaffold(
          appBar: AppBar(
            title: const LogoTitle("Load / save sequences"),
          ),
          body: Center(
            child: Container(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    //  ButtonBar(children: <Widget>[
                    Text("Sequences Available"),

                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: AppColors.border, // border colour
                          width: 1.0,
                        ),
                      ),
                      constraints: new BoxConstraints(
                          maxHeight: height3,
                          maxWidth: MediaQuery.of(context).size.width),
                      child: SingleChildScrollView(
                          child: Column(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: rowlist,
                      )),
                    ),
                    Row(
                        //  mainAxisSize: MainAxisSize.max,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.all(10.0),
                            child: FlatButton(
                              child: Text('Save',
                                  style: TextStyle(color: AppColors.onAccent)),
                              onPressed: () {
                                print("SAve");

                                SaveFile(p.basename(current_sequence));
                                Navigator.of(context).pop();
                              },
                              color: AppColors.orange,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(10.0),
                            child: FlatButton(
                              child: Text('Save As',
                                  style: TextStyle(color: AppColors.onAccent)),
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (BuildContext context) {
                                    // return object of type Dialog
                                    return AlertDialog(
                                      title: Text("Save As"),
                                      content: Text("Enter new sequence name."),
                                      actions: <Widget>[
                                        Column(
                                          children: <Widget>[
                                            SizedBox(
                                              width: 200.0,
                                              height: 50.0,
                                              child: TextFormField(
                                                  controller:
                                                      sequencenamecontroller,
                                                  validator: (value) {
 value ??= "";
                                                    if (value.isEmpty) {
                                                      return 'Please enter some text';
                                                    }
                                                    if (!alphanumericspace
                                                        .hasMatch(value)) {
                                                      return 'Name must be letters or characters';
                                                    }
                                                    return null;
                                                  },
                                                  onSaved: (String? value) {
 value ??= "";
                                                    //this._dataP.hoop_name = value;
                                                  }),
                                            ),
                                            // usually buttons at the bottom of the dialog
                                            FlatButton(
                                              child: Text("cancel"),
                                              onPressed: () {
                                                print("Pressed cancel");
                                                Navigator.of(context).pop();
                                                return false;
                                              },
                                            ),
                                            FlatButton(
                                              child: Text("ok"),
                                              onPressed: () {
                                                print("Pressed ok");

                                                if (this
                                                    ._formKey
                                                    .currentState!
                                                    .validate()) {
                                                  _formKey.currentState!
                                                      .save(); // Save our form now.
                                                  SaveFile(
                                                      sequencenamecontroller
                                                          .text);
                                                }
                                                // Navigator.of(context).pop();
                                                Navigator.pop(context, sf);

                                                //  return true;
                                              },
                                            ),
                                          ],
                                        )
                                      ],
                                    );
                                  },
                                );
                              },
                              color: AppColors.orange,
                            ),
                          ),
                        ]),

                    Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16.0),
                        child: Text("Current Sequence Name      " +
                            p.basename(current_sequence))),
                  ],
                ),
              ),
            ),
          ));
    }
  }
}
