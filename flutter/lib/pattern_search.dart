// Pattern search: type words to find patterns by file name, in every pattern
// folder on the phone. Opened from the Search card at the top of the Patterns
// page. Results play, go on or off the prop, and join the sequence as they do
// inside a folder.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/ui_kit.dart';
import 'package:PixelProps/constants.dart' as Constants;
import 'package:PixelProps/preview_cache.dart';

class _Found {
  _Found(this.file, this.folder, this.name)
      : words = name.replaceAll('_', ' ').toLowerCase();
  final File file;
  final String folder; // as on the Patterns page, e.g. "Rainbows"
  final String name; // the name on the prop: the file name up to the first dot
  final String words; // what is searched
}

class PatternSearchPage extends StatefulWidget {
  const PatternSearchPage({
    super.key,
    required this.isConnected,
    required this.onProp,
    required this.play,
    required this.setOnProp,
    required this.addToSequence,
  });

  final bool Function() isConnected;

  /// Whether the prop has a pattern with this name.
  final bool Function(String name) onProp;
  final void Function(String name) play;

  /// Sends the pattern to the prop (true) or takes it off (false).
  final Future<void> Function(File file, bool on) setOnProp;
  final void Function(String name, String folder) addToSequence;

  @override
  State<PatternSearchPage> createState() => _PatternSearchPageState();
}

class _PatternSearchPageState extends State<PatternSearchPage> {
  final TextEditingController _text = TextEditingController();
  List<_Found>? _all; // null until the folders have been read
  List<_Found> _hits = [];
  bool _busy = false; // a pattern is being sent or removed

  @override
  void initState() {
    super.initState();
    _readFolders();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  List<File> _filesIn(Directory d) {
    try {
      return [
        for (final e in d.listSync())
          if (e is File && e.path.toLowerCase().endsWith('.bmp')) e
      ];
    } catch (e) {
      print('Pattern search: could not read ${d.path}: $e');
      return [];
    }
  }

  Future<void> _readFolders() async {
    final found = <_Found>[];
    final copies = <_Found>[]; // folders that hold copies of other patterns
    void add(List<_Found> to, File f, String folder) =>
        to.add(_Found(f, folder, p.basename(f.path).split('.').first));
    try {
      final docs = (await getApplicationDocumentsDirectory()).path;
      final base = Directory('$docs/${Constants.PATTERN_DIRECTORY}');
      if (base.existsSync()) {
        for (final d in base.listSync().whereType<Directory>()) {
          final folder = p.basename(d.path);
          if (folder == Constants.SEQUENCE_DIRECTORY ||
              folder == Constants.PATTERNS_ON_HOOP) continue;
          for (final f in _filesIn(d)) {
            add(folder == Constants.RECENTLY_DOWNLOADED ? copies : found, f, folder);
          }
        }
      }
      // Patterns on the prop are kept in a folder of their own for each prop
      if (Constants.chipid_patterns_directory.isNotEmpty) {
        final d = Directory('$docs/${Constants.chipid_patterns_directory}');
        if (d.existsSync()) {
          for (final f in _filesIn(d)) {
            if (widget.onProp(p.basename(f.path).split('.').first)) {
              add(copies, f, Constants.PATTERNS_ON_HOOP);
            }
          }
        }
      }
    } catch (e) {
      print('Pattern search: $e');
    }
    // A copy is only listed if the pattern isn't in an ordinary folder
    final names = {for (final f in found) f.name};
    for (final c in copies) {
      if (names.add(c.name)) found.add(c);
    }
    found.sort((a, b) => a.words.compareTo(b.words));
    if (!mounted) return;
    setState(() => _all = found);
    _search();
  }

  /// Every word typed must be somewhere in the name, in any order.
  void _search() {
    final words = _text.text
        .toLowerCase()
        .replaceAll('_', ' ')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .toList();
    setState(() => _hits = words.isEmpty
        ? []
        : [
            for (final f in _all ?? const <_Found>[])
              if (words.every(f.words.contains)) f
          ]);
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  void _play(_Found f) {
    if (!widget.isConnected()) {
      Constants.pleaseconnect(context);
    } else if (!widget.onProp(f.name)) {
      _say("This pattern isn't on the prop yet. Turn its switch on to send it, then play it.");
    } else {
      widget.play(f.name);
    }
  }

  Future<void> _switch(_Found f, bool on) async {
    if (!widget.isConnected()) {
      Constants.pleaseconnect(context);
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.setOnProp(f.file, on);
      if (!on && f.folder == Constants.PATTERNS_ON_HOOP) {
        _all?.remove(f); // it was only kept on the prop, so it has gone
        _hits.remove(f);
      }
    } catch (e) {
      print('Pattern search: $e');
      if (mounted) _say('Could not change the prop: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _row(_Found f) {
    return Card(
      margin: const EdgeInsets.fromLTRB(10, 4, 10, 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
        child: Row(children: [
          Expanded(
            child: InkWell(
              onTap: () => _play(f),
              child: Row(children: [
                SizedBox(
                    width: 52,
                    height: 50,
                    child: PatternThumb(f.file, width: 48)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(f.name.replaceAll('_', ' '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: heading(size: 14.5, colour: AppColors.text)),
                      Text(f.folder.replaceAll('_', ' '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppColors.subtitleText, fontSize: 12.5)),
                    ],
                  ),
                ),
              ]),
            ),
          ),
          Switch(
            value: widget.isConnected() && widget.onProp(f.name),
            onChanged: _busy ? null : (v) => _switch(f, v),
          ),
          IconButton(
            tooltip: 'Add to the sequence',
            icon: const Icon(Icons.playlist_add_rounded,
                color: AppColors.cyan, size: 30),
            onPressed: () {
              widget.addToSequence(f.name, f.folder);
              _say('Added "${f.name}" to the sequence (speed ${Constants.defaultspeed}).');
            },
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    final bool typed = _text.text.trim().isNotEmpty;
    final String message = all == null
        ? 'Reading your patterns…'
        : !typed
            ? '${all.length} patterns to search. Type part of a name, or several words.'
            : _hits.isEmpty
                ? 'No patterns found. Try a shorter word.'
                : '${_hits.length} ${_hits.length == 1 ? 'pattern' : 'patterns'} found. Tap one to play it; the switch puts it on the prop.';
    return Scaffold(
      appBar: PagesAppBar(doleading: true, ptitle: 'Search patterns'),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
              child: TextField(
                controller: _text,
                autofocus: true,
                autocorrect: false,
                textInputAction: TextInputAction.search,
                onChanged: (_) => _search(),
                decoration: fieldDecoration(
                  hint: 'e.g. rainbow star',
                  icon: Icons.search_rounded,
                  suffix: typed
                      ? IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.close_rounded,
                              color: AppColors.mutedText),
                          onPressed: () {
                            _text.clear();
                            _search();
                          })
                      : null,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Text(message,
                  style: const TextStyle(
                      color: AppColors.mutedText, fontSize: 13)),
            ),
            Expanded(
              child: ListView.builder(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: _hits.length,
                itemBuilder: (context, i) => _row(_hits[i]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
