import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/compat.dart';
import 'package:PixelProps/ui_kit.dart';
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

    // 2.7 The sequence on screen. Was always the last one loaded, so after New or
    // Save as, Save wrote over that older sequence.
    current_sequence = sequence_file_name.isNotEmpty // 2.7
        ? sequence_file_name // 2.7
        : await loadDataString(Constants.CURRENT_SEQUENCE) ??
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
    saveDataString(Constants.CURRENT_SEQUENCE, f.path); // 2.7 the one to open next time, as Load does

    //   Navigator.of(context).pop();

    setState(() {});
  }

  /// Number of patterns in a saved sequence file (null if unreadable).
  int? _patternCount(File f) {
    try {
      final decoded = json.decode(f.readAsStringSync());
      return decoded is List ? decoded.length : null;
    } catch (_) {
      return null;
    }
  }

  void _saveAs() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Save as"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text("Enter a name for the sequence."),
              const SizedBox(height: 12),
              TextFormField(
                  controller: sequencenamecontroller,
                  decoration: fieldDecoration(hint: 'Sequence name'),
                  validator: (value) {
                    value ??= "";
                    if (value.isEmpty) {
                      return 'Please enter some text';
                    }
                    if (!alphanumericspace.hasMatch(value)) {
                      return 'Name must be letters or characters';
                    }
                    return null;
                  },
                  onSaved: (String? value) {
                    value ??= "";
                  }),
            ],
          ),
          actions: <Widget>[
            FlatButton(
              child: const Text("Cancel"),  // 2.7
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            FlatButton(
              child: const Text("OK"),  // 2.7
              onPressed: () {
                if (this._formKey.currentState!.validate()) {
                  _formKey.currentState!.save(); // Save our form now.
                  SaveFile(sequencenamecontroller.text);
                }
                Navigator.pop(context, sf);
                Navigator.pop(this.context, sf); // 2.7 back to the sequence, now with its new name (as Load does)
              },
            ),
          ],
        );
      },
    );
  }

  Widget _sequenceCard(File f) {
    final String name = p.basename(f.path);
    final bool isCurrent = p.basename(current_sequence) == name;
    final int? count = _patternCount(f);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.background,
                border: Border.all(
                    color: (isCurrent ? AppColors.orange : AppColors.cyan)
                        .withValues(alpha: 0.7),
                    width: 2),
              ),
              child: Icon(Icons.queue_music_rounded,
                  size: 20,
                  color: isCurrent ? AppColors.orange : AppColors.cyan),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: heading(size: 15.5, colour: AppColors.text)),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (count != null)
                        count == 1 ? '1 pattern' : '$count patterns',
                      if (isCurrent) 'Current sequence',
                    ].join(' · '),
                    style: TextStyle(
                        color: isCurrent
                            ? AppColors.orange
                            : AppColors.subtitleText,
                        fontSize: 12.5),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.share_rounded, color: AppColors.cyan),
              onPressed: () => shareit(f),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline_rounded,
                  color: Color(0xFFFF6B6B)),
              onPressed: () {
                File def = new File(f.path);
                def.deleteSync();
                setState(() {});
              },
            ),
            const SizedBox(width: 2),
            RaisedButton(
              child: const Text('Load'),
              color: AppColors.orange,
              textColor: AppColors.onAccent,
              onPressed: () {
                saveDataString(Constants.CURRENT_SEQUENCE, f.path);
                current_sequence = f.readAsStringSync();
                Navigator.pop(context, f.path);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_result == false) {
      // This is what we show while we're loading
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: PagesAppBar(doleading: true, ptitle: 'Load / save sequences'),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SpinKitFadingCircle(color: AppColors.orange, size: 50.0),
              const SizedBox(height: 14),
              const Text('Loading sequences…',
                  style: TextStyle(color: AppColors.subtitleText, fontSize: 14)),
            ],
          ),
        ),
      );
    }

    listfiles();
    seqlist.sort((a, b) => p
        .basename(a.path)
        .toLowerCase()
        .compareTo(p.basename(b.path).toLowerCase()));

    return Scaffold(
      appBar: PagesAppBar(doleading: true, ptitle: 'Load / save sequences'),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
            children: [
              SectionCard(
                title: 'Current sequence',
                icon: Icons.queue_music_rounded,
                subtitle: p.basename(current_sequence),
                children: [
                  Row(children: [
                    Expanded(
                      child: PrimaryButton(
                        icon: Icons.save_rounded,
                        label: 'Save',
                        onPressed: () {
                          SaveFile(p.basename(current_sequence));
                          Navigator.of(context).pop();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SecondaryButton(
                        icon: Icons.save_as_rounded,
                        label: 'Save as',
                        onPressed: _saveAs,
                      ),
                    ),
                  ]),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
                child: Row(children: [
                  const Expanded(
                    child: Text('SAVED SEQUENCES',
                        style: TextStyle(
                            color: AppColors.mutedText,
                            fontSize: 11.5,
                            letterSpacing: 0.8,
                            fontWeight: FontWeight.w500)),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.cyanDim,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('${seqlist.length}',
                        style: const TextStyle(
                            color: AppColors.cyan,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
              if (seqlist.isEmpty)
                const NoteBox(
                    'No saved sequences yet. Use Save as to keep this one.',
                    icon: Icons.queue_music_rounded)
              else
                for (final f in seqlist) _sequenceCard(f),
            ],
          ),
        ),
      ),
    );
  }
}
