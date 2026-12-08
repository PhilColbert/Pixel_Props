// 2.7 new file: back up My Patterns to one file on the phone, and restore
// them from such a file.
//
// All the .bmp files in My Patterns go into one .zip file (no compression,
// standard zip, opens on any phone or computer). The person then saves it
// to the phone (Downloads, Files, Drive...) or shares it.
// No extra package is used: the zip is written here.

import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/image_editor.dart' show myPatternsDir;

/// Asks where to put a backup of every pattern in My Patterns, then saves
/// or shares one .zip file with them all in.
Future<void> backUpMyPatterns(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  void snack(String m) =>
      messenger.showSnackBar(SnackBar(content: Text(m)));

  // Every pattern file in My Patterns
  final dir = await myPatternsDir();
  final files = <String, Uint8List>{};
  await for (final e in dir.list()) {
    if (e is File && e.path.toLowerCase().endsWith('.bmp')) {
      final base = e.uri.pathSegments.last;
      String name;
      try {
        name = Uri.decodeComponent(base);
      } catch (_) {
        name = base;
      }
      files[name] = await e.readAsBytes();
    }
  }
  if (files.isEmpty) {
    snack('There are no patterns in My Patterns to back up yet.');
    return;
  }

  final now = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  final fileName =
      'PixelProps_MyPatterns_${now.year}-${two(now.month)}-${two(now.day)}.zip';
  final zip = makeZip(files, now);
  final kb = (zip.length / 1024).ceil();

  if (!context.mounted) return;
  final choice = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Back up My Patterns'),
      content: Text(
          'Puts all ${files.length} of your patterns into one file, $fileName ($kb KB).\n\n'
          'Save it to your phone, or share it to Drive, email or another app.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel')),
        TextButton(
            onPressed: () => Navigator.of(context).pop('share'),
            child: const Text('Share')),
        TextButton(
            onPressed: () => Navigator.of(context).pop('save'),
            child: const Text('Save to phone',
                style: TextStyle(color: AppColors.orange))),
      ],
    ),
  );
  if (choice == null) return;

  if (choice == 'save') {
    try {
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Save the backup',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ['zip'],
        bytes: zip,
      );
      if (path == null) return; // they backed out of the save screen
      snack('Backed up ${files.length} patterns to $fileName.');
    } catch (e) {
      snack("Couldn't save the backup. Try Share instead.");
    }
    return;
  }

  // Share: write it to the app's temporary folder, then open the share sheet
  try {
    final tmp = await getTemporaryDirectory();
    final f = File('${tmp.path}/$fileName');
    await f.writeAsBytes(zip, flush: true);
    await SharePlus.instance.share(ShareParams(
        files: [XFile(f.path, mimeType: 'application/zip')],
        subject: 'Pixel Props patterns backup'));
  } catch (e) {
    snack("Couldn't share the backup.");
  }
}

/// How many patterns are in My Patterns.  // 2.7
Future<int> myPatternCount() async {  // 2.7
  final dir = await myPatternsDir();  // 2.7
  int n = 0;  // 2.7
  await for (final e in dir.list()) {  // 2.7
    if (e is File && e.path.toLowerCase().endsWith('.bmp')) n++;  // 2.7
  }  // 2.7
  return n;  // 2.7
}  // 2.7

/// Before a reset or delete: offers to back up My Patterns first. [what]  // 2.7
/// says what is about to happen. Returns true to carry on, false to stop.  // 2.7
/// With no patterns in My Patterns it just returns true.  // 2.7
Future<bool> offerBackupFirst(BuildContext context, String what) async {  // 2.7
  final n = await myPatternCount();  // 2.7
  if (n == 0 || !context.mounted) return true;  // 2.7
  final choice = await showDialog<String>(  // 2.7
    context: context,  // 2.7
    builder: (context) => AlertDialog(  // 2.7
      title: const Text('Back up your patterns first?'),  // 2.7
      content: Text('$what\n\nYou have $n ${n == 1 ? 'pattern' : 'patterns'} in My Patterns. '  // 2.7
          'A backup keeps them safe, and Restore puts them back.'),  // 2.7
      actions: [  // 2.7
        TextButton(  // 2.7
            onPressed: () => Navigator.of(context).pop(),  // 2.7
            child: const Text('Cancel')),  // 2.7
        TextButton(  // 2.7
            onPressed: () => Navigator.of(context).pop('skip'),  // 2.7
            child: const Text('No, carry on')),  // 2.7
        TextButton(  // 2.7
            onPressed: () => Navigator.of(context).pop('backup'),  // 2.7
            child: const Text('Back up',  // 2.7
                style: TextStyle(color: AppColors.orange))),  // 2.7
      ],  // 2.7
    ),  // 2.7
  );  // 2.7
  if (choice == null) return false;  // 2.7
  if (choice == 'backup' && context.mounted) await backUpMyPatterns(context);  // 2.7
  return true; // then the usual "are you sure?" question still follows  // 2.7
}  // 2.7

/// Asks for a backup .zip (from Back up, or any zip of .bmp patterns), then
/// copies its patterns into My Patterns. If some names are already there,
/// asks whether to keep the ones on the phone or replace them.
/// Returns how many patterns were written.
Future<int> restoreMyPatterns(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  void snack(String m) =>
      messenger.showSnackBar(SnackBar(content: Text(m)));

  final picked = await FilePicker.platform.pickFiles(
    dialogTitle: 'Choose a patterns backup',
    type: FileType.custom,
    allowedExtensions: ['zip'],
    withData: true,
  );
  if (picked == null || picked.files.isEmpty) return 0;
  final pf = picked.files.single;
  Uint8List? bytes = pf.bytes;
  if (bytes == null && pf.path != null) bytes = await File(pf.path!).readAsBytes();
  if (bytes == null) {
    snack("Couldn't open that file.");
    return 0;
  }

  final Map<String, Uint8List> found;
  try {
    found = _readZipPatterns(bytes);
  } catch (_) {
    snack("That file isn't a patterns backup (it couldn't be read as a zip).");
    return 0;
  }
  if (found.isEmpty) {
    snack('No patterns (.bmp files) were found in that file.');
    return 0;
  }

  final dir = await myPatternsDir();
  File fileFor(String name) => File('${dir.path}/$name.bmp');
  final already = <String>[
    for (final n in found.keys)
      if (await fileFor(n).exists() ||
          await File('${dir.path}/${Uri.encodeComponent(n)}.bmp').exists())
        n
  ];

  if (!context.mounted) return 0;
  final choice = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Restore patterns'),
      content: Text(already.isEmpty
          ? 'Found ${found.length} patterns. They will be added to My Patterns.'
          : 'Found ${found.length} patterns. ${already.length} of them '
              '${already.length == 1 ? 'is' : 'are'} already in My Patterns.\n\n'
              'Keep mine: only add the new ones.\n'
              'Replace them: the backup\'s versions replace yours.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel')),
        if (already.isNotEmpty)
          TextButton(
              onPressed: () => Navigator.of(context).pop('replace'),
              child: const Text('Replace them')),
        TextButton(
            onPressed: () => Navigator.of(context).pop('keep'),
            child: Text(already.isEmpty ? 'Restore' : 'Keep mine',
                style: const TextStyle(color: AppColors.orange))),
      ],
    ),
  );
  if (choice == null) return 0;

  int written = 0;
  try {
    for (final e in found.entries) {
      if (choice == 'keep' && already.contains(e.key)) continue;
      await fileFor(e.key).writeAsBytes(e.value, flush: true);
      written++;
    }
  } catch (_) {
    snack("Couldn't write all the patterns. $written were restored.");
    return written;
  }
  snack(written == 0
      ? 'Nothing new to add: you already have all of these patterns.'
      : 'Restored $written ${written == 1 ? 'pattern' : 'patterns'} to My Patterns.');
  return written;
}

/// The .bmp patterns inside a zip file: pattern name (no folder, no .bmp)
/// -> file contents. Reads stored and compressed (deflate) entries, so zips
/// made on a computer work too. Throws if [zip] isn't a zip.
Map<String, Uint8List> _readZipPatterns(Uint8List zip) {
  final b = ByteData.sublistView(zip);
  // Find the end-of-directory record (searching back over any comment)
  int end = -1;
  for (int i = zip.length - 22; i >= 0 && i >= zip.length - 22 - 65535; i--) {
    if (b.getUint32(i, Endian.little) == 0x06054b50) {
      end = i;
      break;
    }
  }
  if (end < 0) throw const FormatException('not a zip');
  final int count = b.getUint16(end + 10, Endian.little);
  int p = b.getUint32(end + 16, Endian.little);
  final out = <String, Uint8List>{};
  for (int k = 0; k < count; k++) {
    if (b.getUint32(p, Endian.little) != 0x02014b50) {
      throw const FormatException('bad zip directory');
    }
    final int flags = b.getUint16(p + 8, Endian.little);
    final int method = b.getUint16(p + 10, Endian.little);
    final int csize = b.getUint32(p + 20, Endian.little);
    final int nlen = b.getUint16(p + 28, Endian.little);
    final int xlen = b.getUint16(p + 30, Endian.little);
    final int clen = b.getUint16(p + 32, Endian.little);
    final int local = b.getUint32(p + 42, Endian.little);
    final nameBytes = zip.sublist(p + 46, p + 46 + nlen);
    final String full = (flags & 0x0800) != 0
        ? utf8.decode(nameBytes, allowMalformed: true)
        : latin1.decode(nameBytes);
    p += 46 + nlen + xlen + clen;

    final String base = full.split('/').last.split('\\').last;
    if (full.startsWith('__MACOSX') || base.startsWith('.')) continue;
    if (!base.toLowerCase().endsWith('.bmp') || base.length <= 4) continue;
    if ((flags & 0x0001) != 0) continue; // password protected: skip

    final int ln = b.getUint16(local + 26, Endian.little);
    final int lx = b.getUint16(local + 28, Endian.little);
    final int start = local + 30 + ln + lx;
    final raw = zip.sublist(start, start + csize);
    Uint8List data;
    if (method == 0) {
      data = raw;
    } else if (method == 8) {
      data = Uint8List.fromList(ZLibDecoder(raw: true).convert(raw));
    } else {
      continue; // a packing method we can't read
    }
    if (data.length < 54 || data[0] != 0x42 || data[1] != 0x4D) continue; // not a BMP

    String name = base.substring(0, base.length - 4);
    name = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    if (name.isEmpty) continue;
    out[name] = data;
  }
  return out;
}

/// A standard .zip file holding [files] (name -> contents), stored without
/// compression. [when] is used as every file's date.
Uint8List makeZip(Map<String, Uint8List> files, DateTime when) {
  final dosTime = (when.hour << 11) | (when.minute << 5) | (when.second ~/ 2);
  final dosDate = ((when.year - 1980) << 9) | (when.month << 5) | when.day;
  final out = BytesBuilder();
  final central = BytesBuilder();
  int count = 0;

  void u16(BytesBuilder b, int v) => b.add([v & 0xFF, (v >> 8) & 0xFF]);
  void u32(BytesBuilder b, int v) =>
      b.add([v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF]);

  files.forEach((name, data) {
    final nameBytes = utf8.encode(name);
    final crc = _crc32(data);
    final offset = out.length;
    // Local file header
    u32(out, 0x04034b50);
    u16(out, 20); // version needed
    u16(out, 0x0800); // flags: names are UTF-8
    u16(out, 0); // stored (no compression)
    u16(out, dosTime);
    u16(out, dosDate);
    u32(out, crc);
    u32(out, data.length);
    u32(out, data.length);
    u16(out, nameBytes.length);
    u16(out, 0); // no extra field
    out.add(nameBytes);
    out.add(data);
    // Central directory entry
    u32(central, 0x02014b50);
    u16(central, 20); // made by
    u16(central, 20); // version needed
    u16(central, 0x0800);
    u16(central, 0);
    u16(central, dosTime);
    u16(central, dosDate);
    u32(central, crc);
    u32(central, data.length);
    u32(central, data.length);
    u16(central, nameBytes.length);
    u16(central, 0); // extra
    u16(central, 0); // comment
    u16(central, 0); // disk
    u16(central, 0); // internal attributes
    u32(central, 0); // external attributes
    u32(central, offset);
    central.add(nameBytes);
    count++;
  });

  final centralStart = out.length;
  final centralBytes = central.toBytes();
  out.add(centralBytes);
  // End of central directory
  u32(out, 0x06054b50);
  u16(out, 0);
  u16(out, 0);
  u16(out, count);
  u16(out, count);
  u32(out, centralBytes.length);
  u32(out, centralStart);
  u16(out, 0); // no comment
  return out.toBytes();
}

final List<int> _crcTable = List<int>.generate(256, (n) {
  int c = n;
  for (int k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(Uint8List data) {
  int c = 0xFFFFFFFF;
  for (final b in data) {
    c = _crcTable[(c ^ b) & 0xFF] ^ (c >> 8);
  }
  return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}
