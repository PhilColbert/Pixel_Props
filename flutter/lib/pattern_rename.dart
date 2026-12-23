// 2.7 Rename a pattern in My Patterns (the pencil under its name). This file
// has the box that asks for the name and the code that keeps sequences
// pointing at the pattern. The rest is _renamePattern in pages.dart.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:PixelProps/constants.dart' as Constants;
import 'package:PixelProps/ui_kit.dart';

const int _maxNameLength = 20; // the same limit as the image editor

/// Asks for the new name. [problem] returns why a name can't be used, or null
/// if it is fine. Returns null on Cancel, or if the name wasn't changed.
Future<String?> askNewPatternName(BuildContext context,
    {required String old,
    required String message,
    required String? Function(String name) problem}) async {
  final ctl = TextEditingController(text: old);
  String? error;
  final String? name = await showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setLocal) {
        void submit() {
          final String n = ctl.text.trim();
          final String? e = n == old
              ? null
              : n.isEmpty
                  ? 'Please type a name.'
                  : !Constants.alphanumericspace.hasMatch(n)
                      ? 'Use letters, numbers and spaces only.'
                      : problem(n);
          if (e != null) {
            setLocal(() => error = e);
          } else {
            Navigator.of(context).pop(n);
          }
        }

        return AlertDialog(
          title: const Text('Rename pattern'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(message),
                const SizedBox(height: 14),
                const FieldLabel('New name'),
                TextField(
                  controller: ctl,
                  autofocus: true,
                  maxLength: _maxNameLength,
                  decoration: fieldDecoration(hint: 'e.g. Rainbow wave'),
                  onChanged: (_) {
                    if (error != null) setLocal(() => error = null);
                  },
                  onSubmitted: (_) => submit(),
                ),
                if (error != null)
                  Text(error!,
                      style: const TextStyle(
                          color: Color(0xFFFF6B6B), fontSize: 13)),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel')),
            TextButton(onPressed: submit, child: const Text('Rename')),
          ],
        );
      },
    ),
  );
  return name == old ? null : name;
}

/// Points the rows of a sequence at the new name. A row is
/// [name, path, time, brightness, speed]; [folder] is the start of its path,
/// e.g. "My Patterns". Returns true if any row changed.
bool renameInSequence(List rows, String folder, String old, String name) {
  bool changed = false;
  for (final row in rows) {
    if (row is List && row.length > 1 && row[1] == '$folder/$old.bmp') {
      row[0] = name;
      row[1] = '$folder/$name.bmp';
      changed = true;
    }
  }
  return changed;
}

/// The same for every sequence saved on the phone. A file that can't be read
/// as a sequence is left alone.
void renameInSavedSequences(
    Directory dir, String folder, String old, String name) {
  if (!dir.existsSync()) return;
  for (final f in dir.listSync().whereType<File>()) {
    try {
      final rows = json.decode(f.readAsStringSync());
      if (rows is List && renameInSequence(rows, folder, old, name)) {
        f.writeAsStringSync(json.encode(rows));
      }
    } catch (e) {
      print('Rename: skipped ${f.path}: $e');
    }
  }
}
