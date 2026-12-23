// 2.7 Connection password for a prop (optional).
//
// The prop keeps the password and does the checking. With one set, a new
// connection gets "pass needed" to everything it sends until it sends the
// right password. This phone remembers the password for each prop, so it is
// only typed once.
//
//   app: *pw=TEXT    prop: "pass ok" or "pass wrong"
//   app: *npw=TEXT   prop: "pass set 1" (saved), "pass set 0" (removed: no TEXT) or "pass err"
//   app: j?          prop: ... "pass set 0" or "pass set 1" ... (no such line: older firmware)

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:PixelProps/constants.dart' as Constants;
import 'package:PixelProps/ui_kit.dart';

const int _minLength = 4, _maxLength = 16; // the prop's limits

/// How to get back in. The prop does this by itself, without the app.
const String _forgotten = 'Forgotten it? Switch the prop on, wait for the LEDs to light, then switch it off within 5 seconds. '
    'Wait 2 seconds and do it again. Then switch it on a third time and leave it on. '
    'The LEDs flash green when the password is removed.';

String _key(String propId) => 'prop_password_$propId';

Future<String?> loadPropPassword(String propId) async =>
    (await SharedPreferences.getInstance()).getString(_key(propId));

/// Remembers the password on this phone; null or empty forgets it.
Future<void> savePropPassword(String propId, String? password) async {
  final prefs = await SharedPreferences.getInstance();
  if (password == null || password.isEmpty) {
    await prefs.remove(_key(propId));
  } else {
    await prefs.setString(_key(propId), password);
  }
}

/// Why [s] can't be a password, or null if it is fine.
String? propPasswordProblem(String s) {
  if (s.length < _minLength || s.length > _maxLength) {
    return 'Use $_minLength to $_maxLength characters.';
  }
  if (!RegExp(r'^[\x20-\x7E]+$').hasMatch(s)) {
    return 'Use plain letters, numbers and symbols only.';
  }
  return null;
}

/// Answers the prop's "pass ..." lines while connecting.
class PropPasswordGate {
  PropPasswordGate({
    required this.propId,
    required this.send,
    required this.ask,
    required this.onOpen,
    required this.onCancel,
  });

  final String propId;
  final Future<void> Function(String text) send;

  /// Asks the person. [wrong]: the last one was refused. null: cancelled.
  final Future<String?> Function(bool wrong) ask;
  final void Function() onOpen;
  final void Function() onCancel;

  bool _asking = false; // the box is open
  bool _triedSaved = false; // this phone's saved password has been sent
  String? _sent; // the password waiting for "pass ok" or "pass wrong"
  DateTime? _sentAt;

  /// Call for a new connection.
  void restart() {
    _triedSaved = false;
    _sent = null;
  }

  /// True if [raw] was a password line, so nothing else needs to look at it.
  bool handle(String raw) {
    final s = raw.replaceAll('\u0000', '').trim();
    if (!s.startsWith('pass ')) return false;
    if (s == 'pass needed') {
      // Every message sent to a locked prop gets this, so ignore repeats
      final bool waiting = _sent != null &&
          DateTime.now().difference(_sentAt!) < const Duration(seconds: 3);
      if (!_asking && !waiting) _answer(false);
    } else if (s == 'pass wrong') {
      _sent = null;
      if (!_asking) _answer(true);
    } else if (s == 'pass ok') {
      final String? good = _sent;
      restart();
      if (good != null) {
        savePropPassword(propId, good);
        onOpen();
      }
    }
    return true;
  }

  Future<void> _answer(bool wrong) async {
    _asking = true;
    String? password;
    try {
      if (!wrong && !_triedSaved) {
        _triedSaved = true;
        password = await loadPropPassword(propId);
      }
      password ??= await ask(wrong);
      if (password != null) {
        _sent = password;
        _sentAt = DateTime.now();
      }
    } finally {
      _asking = false;
    }
    if (password == null) {
      onCancel();
      return;
    }
    try {
      await send('*pw=$password');
    } catch (e) {
      print("Could not send the prop's password: $e");
    }
  }
}

/// The box shown while connecting to a prop with a password.
Future<String?> askPropPassword(BuildContext context,
    {required String propName, required bool wrong}) {
  final ctl = TextEditingController();
  bool show = false;
  String? error = wrong ? 'Password not correct, please check.' : null;
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (context) => StatefulBuilder(
      builder: (context, setLocal) {
        void submit() {
          if (ctl.text.isEmpty) {
            setLocal(() => error = 'Enter the password.');
          } else {
            Navigator.of(context).pop(ctl.text);
          }
        }

        return AlertDialog(
          title: const Text('Prop password'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('$propName has a password. Enter it to connect.'),
                const SizedBox(height: 14),
                const FieldLabel('PASSWORD'),
                _PasswordField(
                  controller: ctl,
                  autofocus: true,
                  show: show,
                  onShow: () => setLocal(() => show = !show),
                  onChanged: () {
                    if (error != null) setLocal(() => error = null);
                  },
                  onSubmitted: submit,
                ),
                if (error != null) _ErrorText(error!),
                const HintText(_forgotten),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel')),
            TextButton(onPressed: submit, child: const Text('Connect')),
          ],
        );
      },
    ),
  );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(text,
            style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 13)),
      );
}

class _PasswordField extends StatelessWidget {
  const _PasswordField({
    required this.controller,
    required this.show,
    required this.onShow,
    required this.onChanged,
    required this.onSubmitted,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final bool show, autofocus;
  final VoidCallback onShow, onChanged, onSubmitted;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        autofocus: autofocus,
        obscureText: !show,
        autocorrect: false,
        enableSuggestions: false,
        maxLength: _maxLength,
        decoration: fieldDecoration(
          hint: '$_minLength to $_maxLength characters',
          icon: Icons.lock_outline_rounded,
        ).copyWith(
          suffixIcon: IconButton(
            icon: Icon(show
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined),
            tooltip: show ? 'Hide password' : 'Show password',
            onPressed: onShow,
          ),
        ),
        onChanged: (_) => onChanged(),
        onSubmitted: (_) => onSubmitted(),
      );
}

/// "Connection password" in Prop settings. [isSet] is what the prop last
/// said; null means its firmware is too old for a password.
class PropPasswordCard extends StatefulWidget {
  const PropPasswordCard(this.bleCharacteristic, {required this.isSet, super.key});

  final BluetoothCharacteristic? bleCharacteristic;
  final bool? isSet;

  @override
  State<PropPasswordCard> createState() => _PropPasswordCardState();
}

class _PropPasswordCardState extends State<PropPasswordCard> {
  final _ctl = TextEditingController();
  StreamSubscription<String>? _sub;
  Timer? _timer;
  String? _pending; // sent to the prop, no reply yet; "" = remove
  bool _show = false;
  String? _error, _done;

  @override
  void initState() {
    super.initState();
    _sub = Constants.propMessages.stream.listen(_onMessage);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _timer?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _onMessage(String raw) {
    final String? p = _pending;
    if (p == null) return;
    final s = raw.replaceAll('\u0000', '').trim();
    if (s == (p.isEmpty ? 'pass set 0' : 'pass set 1')) {
      final id = widget.bleCharacteristic?.remoteId.str;
      if (id != null) savePropPassword(id, p);
      _ctl.clear();
      _finish(done: p.isEmpty ? 'Password removed.' : 'Password saved.');
    } else if (s == 'pass err') {
      _finish(error: "The prop didn't accept that password.");
    }
  }

  void _finish({String? done, String? error}) {
    _timer?.cancel();
    if (!mounted) return;
    setState(() {
      _pending = null;
      _done = done;
      _error = error;
    });
  }

  void _send(String password) {
    FocusScope.of(context).unfocus();
    setState(() {
      _pending = password;
      _error = _done = null;
    });
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 4),
        () => _finish(error: "The prop didn't reply. Please try again."));
    widget.bleCharacteristic
        ?.write('*npw=$password'.codeUnits)
        .catchError((e) => print("Could not send the new password: $e"));
  }

  void _save() {
    final String? problem = propPasswordProblem(_ctl.text);
    if (problem != null) {
      setState(() {
        _error = problem;
        _done = null;
      });
    } else {
      _send(_ctl.text);
    }
  }

  Future<void> _remove() async {
    final bool? yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove password?'),
        content: const Text('Anyone nearby with the app will be able to connect to this prop.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Remove')),
        ],
      ),
    );
    if (yes == true && mounted) _send('');
  }

  @override
  Widget build(BuildContext context) {
    final bool? isSet = widget.isSet;
    if (isSet == null) {
      return const SectionCard(
        title: 'Connection password',
        icon: Icons.lock_outline_rounded,
        children: [HintText("Update the prop's firmware to use a password.")],
      );
    }
    final bool busy = _pending != null;
    return SectionCard(
      title: 'Connection password',
      icon: Icons.lock_outline_rounded,
      subtitle: isSet
          ? 'On. Phones need the password to connect to this prop.'
          : 'Off. Anyone nearby with the app can connect to this prop.',
      children: [
        FieldLabel(isSet ? 'NEW PASSWORD' : 'PASSWORD'),
        _PasswordField(
          controller: _ctl,
          show: _show,
          onShow: () => setState(() => _show = !_show),
          onChanged: () {
            if (_error != null || _done != null) {
              setState(() => _error = _done = null);
            }
          },
          onSubmitted: busy ? () {} : _save,
        ),
        if (_error != null) _ErrorText(_error!),
        if (_done != null) HintText(_done!),
        const SizedBox(height: 10),
        SecondaryButton(
          icon: Icons.lock_rounded,
          label: isSet ? 'Change password' : 'Set password',
          onPressed: busy ? null : _save,
        ),
        if (isSet) ...[
          const SizedBox(height: 8),
          SecondaryButton(
            icon: Icons.lock_open_rounded,
            label: 'Remove password',
            onPressed: busy ? null : _remove,
          ),
        ],
        const HintText('This phone remembers the password. Other phones ask for it when they connect.'),
        if (isSet) const HintText(_forgotten),
      ],
    );
  }
}
