// 2.7 new file: Voice.
//
// Speak:  the app says what it's doing ("Playing Cloud5, brightness 3, speed
//         100 percent"), using the phone's own text-to-speech voice.
// Listen: a mic button on the main page. Tap it and say a command, e.g.
//         "change pattern to cloud 5", "brightness 3", "next pattern",
//         "be quiet". It only listens after a tap, for a few seconds.
// Both are off until turned on in Settings > Voice. The choice is kept on
// the phone (SharedPreferences "voice_speak" / "voice_listen").
//
// Packages: flutter_tts (speaking), speech_to_text (listening).
// Android: RECORD_AUDIO permission, plus <queries> for the speech and
// text-to-speech services (AndroidManifest.xml).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'package:PixelProps/app_theme.dart';
import 'package:PixelProps/appbar.dart';
import 'package:PixelProps/constants.dart' as Constants; // 2.7 top brightness
import 'package:PixelProps/ui_kit.dart';

class Voice {
  static const String _kSpeak = 'voice_speak';
  static const String _kListen = 'voice_listen';

  /// Say what the app is doing.
  static final ValueNotifier<bool> speakOn = ValueNotifier<bool>(false);

  /// Show the mic button and take spoken commands.
  static final ValueNotifier<bool> listenOn = ValueNotifier<bool>(false);

  /// True while the mic is open.
  static final ValueNotifier<bool> listening = ValueNotifier<bool>(false);

  static FlutterTts? _tts;
  static final SpeechToText _stt = SpeechToText();
  static bool _sttReady = false;
  static bool _loaded = false;
  static Completer<String?>? _pending; // the words heard, for listenOnce()

  /// Reads the saved on/off choices. Safe to call more than once.
  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      speakOn.value = prefs.getBool(_kSpeak) ?? false;
      listenOn.value = prefs.getBool(_kListen) ?? false;
    } catch (e) {
      print('Voice: could not read settings: $e');
    }
  }

  static Future<void> setSpeak(bool on) async {
    speakOn.value = on;
    if (!on) await shush();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kSpeak, on);
    } catch (e) {
      print('Voice: could not save: $e');
    }
  }

  /// Turning Listen on asks for the microphone. Returns false (and leaves it
  /// off) if speech recognition can't be used on this phone.
  static Future<bool> setListen(bool on) async {
    if (on && !await _initListen()) return false;
    listenOn.value = on;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kListen, on);
    } catch (e) {
      print('Voice: could not save: $e');
    }
    return true;
  }

  /// Says [text] if Speak is on. Anything still being said is cut short.
  static Future<void> say(String text) async {
    if (!speakOn.value || listening.value) return;
    try {
      _tts ??= FlutterTts();
      await _tts!.stop();
      await _tts!.speak(text);
    } catch (e) {
      print('Voice: could not speak: $e');
    }
  }

  /// Stops talking now.
  static Future<void> shush() async {
    try {
      await _tts?.stop();
    } catch (_) {}
  }

  static Future<bool> _initListen() async {
    if (_sttReady) return true;
    try {
      _sttReady = await _stt.initialize(
        onError: (SpeechRecognitionError e) {
          print('Voice: listen error ${e.errorMsg}');
          _finish(null);
        },
        onStatus: (String s) {
          if (s == 'done' || s == 'notListening') {
            // a final result may still be on its way: give it a moment
            Future.delayed(const Duration(milliseconds: 700), () => _finish(null));
          }
        },
      );
    } catch (e) {
      print('Voice: speech recognition not available: $e');
      _sttReady = false;
    }
    return _sttReady;
  }

  static void _finish(String? words) {
    final c = _pending;
    if (c != null && !c.isCompleted) c.complete(words);
  }

  /// Opens the mic for one command and returns the words heard, or null.
  static Future<String?> listenOnce() async {
    if (!await _initListen()) return null;
    if (_pending != null && !_pending!.isCompleted) return null; // already listening
    await shush(); // don't hear ourselves
    final c = Completer<String?>();
    _pending = c;
    listening.value = true;
    try {
      await _stt.listen(
        onResult: (SpeechRecognitionResult r) {
          if (r.finalResult) _finish(r.recognizedWords);
        },
        listenFor: const Duration(seconds: 8),
        pauseFor: const Duration(seconds: 3),
        listenOptions: SpeechListenOptions(
            partialResults: false, cancelOnError: true),
      );
    } catch (e) {
      print('Voice: could not listen: $e');
      _finish(null);
    }
    String? words;
    try {
      words = await c.future
          .timeout(const Duration(seconds: 13), onTimeout: () => null);
    } finally {
      listening.value = false;
      try {
        if (_stt.isListening) await _stt.stop();
      } catch (_) {}
    }
    return words;
  }
}

// ------------------------------------------------------------ understanding

/// What a spoken sentence asks for.
class VoiceCommand {
  VoiceCommand(this.kind, this.heard,
      {this.pattern, this.wanted, this.brightness, this.speed});

  /// play, bright, speed, next, previous, lightsOn, lightsOff, what,
  /// quiet, talk, notFound, unknown
  final String kind;
  final String heard;
  final String? pattern; // a name from the prop's list
  final String? wanted; // the name that was said (for notFound)
  final int? brightness; // 1-7 (1-5 on older firmware)
  final int? speed; // percent, 1-100

  static const Map<String, int> _units = {
    'zero': 0, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5,
    'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11,
    'twelve': 12, 'thirteen': 13, 'fourteen': 14, 'fifteen': 15,
    'sixteen': 16, 'seventeen': 17, 'eighteen': 18, 'nineteen': 19,
  };
  static const Map<String, int> _tens = {
    'twenty': 20, 'thirty': 30, 'forty': 40, 'fifty': 50, 'sixty': 60,
    'seventy': 70, 'eighty': 80, 'ninety': 90,
  };

  /// Lower case, number words turned into digits ("twenty five" -> "25").
  static String _words(String s) {
    final t = s
        .toLowerCase()
        .replaceAll('%', ' percent')
        .replaceAll(RegExp(r"[^a-z0-9 ]"), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final out = <String>[];
    for (int i = 0; i < t.length; i++) {
      final w = t[i];
      if (w == 'hundred' || (w == 'a' && i + 1 < t.length && t[i + 1] == 'hundred')) {
        if (w == 'a') continue;
        if (out.isNotEmpty && out.last == '1') out.removeLast();
        out.add('100');
      } else if (_tens.containsKey(w)) {
        int v = _tens[w]!;
        if (i + 1 < t.length && _units.containsKey(t[i + 1]) && _units[t[i + 1]]! < 10) {
          v += _units[t[i + 1]]!;
          i++;
        }
        out.add('$v');
      } else if (_units.containsKey(w)) {
        out.add('${_units[w]}');
      } else {
        out.add(w);
      }
    }
    return out.join(' ');
  }

  /// A name reduced to letters and digits, for matching ("Cloud_5" -> "cloud5").
  static String _key(String s) => _words(s).replaceAll(' ', '');

  static int _distance(String a, String b) {
    final prev = List<int>.generate(b.length + 1, (i) => i);
    for (int i = 1; i <= a.length; i++) {
      int last = prev[0];
      prev[0] = i;
      for (int j = 1; j <= b.length; j++) {
        final keep = prev[j];
        prev[j] = [
          prev[j] + 1,
          prev[j - 1] + 1,
          last + (a[i - 1] == b[j - 1] ? 0 : 1)
        ].reduce((x, y) => x < y ? x : y);
        last = keep;
      }
    }
    return prev[b.length];
  }

  /// The pattern in [names] that best matches what was said, or null.
  static String? matchPattern(String said, List<String> names) {
    final k = _key(said);
    if (k.isEmpty) return null;
    String? best;
    int bestScore = 1 << 30;
    for (final n in names) {
      final nk = _key(n);
      if (nk.isEmpty) continue;
      int score;
      if (nk == k) {
        return n;
      } else if (nk.contains(k) || k.contains(nk)) {
        score = (nk.length - k.length).abs(); // closest length wins
      } else {
        final d = _distance(nk, k);
        final allowed = k.length <= 4 ? 1 : (k.length ~/ 3);
        if (d > allowed) continue;
        score = 100 + d;
      }
      if (score < bestScore) {
        bestScore = score;
        best = n;
      }
    }
    return best;
  }

  static bool _has(String t, List<String> phrases) =>
      phrases.any((p) => RegExp('(^| )${RegExp.escape(p)}( |\$)').hasMatch(t));

  static VoiceCommand parse(String heard, List<String> patterns) {
    String t = _words(heard);
    // "brightness to 3" / "speed at 50": drop the little word before the number
    t = t.replaceAllMapped(
        RegExp(r'\b(brightness|bright|speed) (to|too|at|of|for) (\d+)'),
        (m) => '${m[1]} ${m[3]}');
    // "brightness to" / "brightness for" with no number: heard "2" / "4"
    t = t.replaceAllMapped(RegExp(r'\b(brightness|bright) (to|too)\b'),
        (m) => '${m[1]} 2');
    t = t.replaceAllMapped(RegExp(r'\b(brightness|bright) for\b'),
        (m) => '${m[1]} 4');

    if (_has(t, ['be quiet', 'quiet', 'shut up', 'stop talking', 'silence', 'hush'])) {
      return VoiceCommand('quiet', heard);
    }
    if (_has(t, ['talk to me', 'start talking', 'speak again', 'talk again', 'voice on'])) {
      return VoiceCommand('talk', heard);
    }
    if (_has(t, ['lights off', 'lights out', 'leds off', 'light off', 'turn off', 'switch off'])) {
      return VoiceCommand('lightsOff', heard);
    }
    if (_has(t, ['lights on', 'leds on', 'light on', 'turn on', 'switch on'])) {
      return VoiceCommand('lightsOn', heard);
    }
    if (_has(t, ['what is playing', 'whats playing', 'what s playing', 'what pattern'])) {
      return VoiceCommand('what', heard);
    }
    if (_has(t, ['next', 'next pattern', 'skip'])) {
      return VoiceCommand('next', heard);
    }
    if (_has(t, ['previous', 'previous pattern', 'go back', 'last pattern'])) {
      return VoiceCommand('previous', heard);
    }

    int? bright;
    int? speed;
    final b = RegExp(r'\b(?:brightness|bright)\s+(\d+)').firstMatch(t);
    if (b != null) bright = int.parse(b[1]!).clamp(1, Constants.maxBrightness()); // 2.7 was 5
    final s = RegExp(r'\bspeed\s+(\d+)').firstMatch(t);
    if (s != null) speed = int.parse(s[1]!).clamp(1, 100);

    // What's left once the command words are taken out is the pattern name
    String name = t
        .replaceAll(RegExp(r'\b(?:brightness|bright)\s+\d+'), ' ')
        .replaceAll(RegExp(r'\bspeed\s+\d+(\s+percent)?'), ' ');
    for (final w in [
      'please', 'can you', 'could you', 'change the pattern to',
      'change pattern to', 'change to', 'switch to', 'set the pattern to',
      'set pattern to', 'put on', 'play', 'pattern', 'the', 'with', 'and',
      'at', 'set', 'change', 'to', 'percent', 'thanks', 'thank you',
    ]) {
      name = name.replaceAll(RegExp('(^| )${RegExp.escape(w)}(?= |\$)'), ' ');
    }
    name = name.trim().replaceAll(RegExp(r'\s+'), ' ');

    if (name.isNotEmpty) {
      final found = matchPattern(name, patterns);
      if (found != null) {
        return VoiceCommand('play', heard,
            pattern: found, brightness: bright, speed: speed);
      }
      if (bright == null && speed == null) {
        return VoiceCommand('notFound', heard, wanted: name);
      }
    }
    if (bright != null && speed != null) {
      return VoiceCommand('speed', heard, brightness: bright, speed: speed);
    }
    if (bright != null) return VoiceCommand('bright', heard, brightness: bright);
    if (speed != null) return VoiceCommand('speed', heard, speed: speed);
    return VoiceCommand('unknown', heard);
  }
}

// ------------------------------------------------------------ settings card

/// The Voice card on the Settings page.
class VoiceCard extends StatelessWidget {
  const VoiceCard({super.key});

  @override
  Widget build(BuildContext context) {
    Voice.load();
    return ValueListenableBuilder<bool>(
      valueListenable: Voice.speakOn,
      builder: (context, speak, _) => ValueListenableBuilder<bool>(
        valueListenable: Voice.listenOn,
        builder: (context, listen, _) {
          final state = speak && listen
              ? 'Speaks and listens'
              : speak
                  ? 'Speaks'
                  : listen
                      ? 'Listens'
                      : 'Off';
          return Card(
              child: ListTile(
            leading: const Icon(Icons.record_voice_over_rounded,
                color: AppColors.orange),
            title: const Text('Voice'),
            subtitle: Text('$state · hear what the app is doing, give spoken commands'),
            trailing: const Icon(Icons.arrow_forward_ios),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (context) => const VoicePage())),
          ));
        },
      ),
    );
  }
}

// ------------------------------------------------------------ settings page

class VoicePage extends StatefulWidget {
  const VoicePage({super.key});

  @override
  State<VoicePage> createState() => _VoicePageState();
}

class _VoicePageState extends State<VoicePage> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Voice.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  Widget _line(String said, String does) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.mic_none_rounded, size: 16, color: AppColors.orange),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(
                  text: '"$said"',
                  style: const TextStyle(
                      color: AppColors.text, fontWeight: FontWeight.w600)),
              TextSpan(
                  text: '  $does',
                  style: const TextStyle(color: AppColors.subtitleText)),
            ])),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: 'Voice',
      appBar: PagesAppBar(doleading: true, ptitle: 'Voice'),
      children: [
        SectionCard(
          title: 'Voice',
          icon: Icons.record_voice_over_rounded,
          subtitle: 'Both are off until you turn them on.',
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: Voice.speakOn,
              builder: (context, on, _) => SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Speak'),
                subtitle: const Text('Says what the app is doing'),
                value: on,
                onChanged: (v) async {
                  await Voice.setSpeak(v);
                  if (v) Voice.say('Voice on. I will tell you what I am doing.');
                },
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: Voice.listenOn,
              builder: (context, on, _) => SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Listen'),
                subtitle: const Text(
                    'Adds a mic button to the main page. Tap it, then say a command'),
                value: on,
                onChanged: _busy
                    ? null
                    : (v) async {
                        setState(() => _busy = true);
                        final ok = await Voice.setListen(v);
                        if (!mounted) return;
                        setState(() => _busy = false);
                        if (!ok) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                              content: Text(
                                  "Couldn't start listening. Allow the microphone for Pixel Props, and check the phone has a speech recogniser (Google app).")));
                        }
                      },
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.volume_up_rounded, size: 18),
                label: const Text('Test the voice'),
                onPressed: () {
                  if (!Voice.speakOn.value) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Turn on Speak first.')));
                    return;
                  }
                  Voice.say('Hello from Pixel Props.');
                },
              ),
            ),
          ],
        ),
        SectionCard(
          title: 'What it says',
          icon: Icons.volume_up_rounded,
          children: const [
            Text(
                'With Speak on, the app tells you when it:\n'
                '•  plays a pattern: its name, brightness and speed\n'
                '•  sends a sequence to the prop: its name and how many patterns\n'
                '•  does something you asked for by voice\n\n'
                'The prop doesn\'t tell the app when it moves to the next pattern of a sequence yet, so that isn\'t announced.',
                style: TextStyle(color: AppColors.subtitleText, height: 1.4)),
          ],
        ),
        SectionCard(
          title: 'How to give a command',
          icon: Icons.mic_rounded,
          children: const [
            Text(
                '1.  Turn on Listen.\n'
                '2.  On the main page, tap the orange mic button (bottom right).\n'
                '3.  When it turns red, say one command. It stops listening after a short pause.\n'
                '4.  The app shows what it heard, and does it.\n\n'
                'Pattern names only need to be close: "cloud five" finds Cloud5. '
                'Only patterns already on the prop can be played.',
                style: TextStyle(color: AppColors.subtitleText, height: 1.4)),
          ],
        ),
        SectionCard(
          title: 'Things you can say',
          icon: Icons.list_alt_rounded,
          children: [
            _line('Change pattern to cloud 5', 'plays Cloud5'),
            _line('Play fire brightness 3 speed 80', 'plays Fire at brightness 3, speed 80%'),
            _line('Brightness 4', 'brightness 1 to ${Constants.maxBrightness()}, straight away'), // 2.7
            _line('Speed 60', 'plays the last pattern again at 60%'),
            _line('Next pattern  /  Previous pattern', 'steps through the patterns on the prop'),
            _line('Lights off  /  Lights on', 'the same as the LEDs on/off switch'),
            _line("What's playing", 'says the last pattern played'),
            _line('Be quiet', 'stops talking and turns Speak off'),
            _line('Talk to me', 'turns Speak back on'),
          ],
        ),
        const NoteBox(
            'It only listens after you tap the mic, for a few seconds. On many phones '
            'speech recognition needs an internet connection; some can work offline '
            'if the offline speech pack is downloaded. Wind and loud music make it '
            'harder to understand.',
            icon: Icons.info_outline_rounded),
      ],
    );
  }
}
