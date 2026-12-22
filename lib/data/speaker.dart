import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Reads text out loud. Override in tests.
abstract interface class Speaker {
  /// Starts reading [text] in the app's language [code]. False when the phone has no voice for it.
  /// [onDone] is called once, when the reading ends or is stopped.
  Future<bool> speak(String text, String code, {required VoidCallback onDone});
  Future<void> stop();
}

/// The phone's own voice: nothing is recorded or sent anywhere.
class PhoneSpeaker implements Speaker {
  /// The voices that will do for each language, the best one first.
  static const voices = {
    'si': ['si-LK'],
    'ta': ['ta-LK', 'ta-IN'],
    'en': ['en-GB', 'en-US', 'en-IN'],
  };

  FlutterTts? _tts;
  VoidCallback? _onDone;

  void _done() {
    final f = _onDone;
    _onDone = null;
    f?.call();
  }

  @override
  Future<bool> speak(String text, String code, {required VoidCallback onDone}) async {
    try {
      final tts = _tts ??= FlutterTts()
        ..setCompletionHandler(_done)
        ..setCancelHandler(_done)
        ..setErrorHandler((_) => _done());
      for (final voice in voices[code] ?? const <String>[]) {
        // A phone without any voice engine may never answer.
        if (await tts.isLanguageAvailable(voice).timeout(const Duration(seconds: 4)) != true) continue;
        await tts.setLanguage(voice);
        await tts.setSpeechRate(0.45); // a little slower than usual
        _onDone = onDone;
        if (await tts.speak(text) == 1) return true;
        _onDone = null;
        return false;
      }
    } on Object catch (e) {
      debugPrint('Reading aloud failed: $e');
      _onDone = null;
    }
    return false;
  }

  @override
  Future<void> stop() async {
    try {
      await _tts?.stop();
    } on Object catch (e) {
      debugPrint('Stopping the voice failed: $e');
    }
    _done();
  }
}

final speakerProvider = Provider<Speaker>((ref) => PhoneSpeaker());

/// Whether something is being read aloud now.
class ReadAloud extends Notifier<bool> {
  @override
  bool build() => false;

  /// Reads [text], or stops what is being read. False when the phone has no voice for the language.
  Future<bool> toggle(String text, String code) async {
    final speaker = ref.read(speakerProvider);
    if (state) {
      await speaker.stop();
      state = false;
      return true;
    }
    state = true;
    final ok = await speaker.speak(text, code, onDone: () => state = false);
    if (!ok) state = false;
    return ok;
  }

  Future<void> stop() async {
    if (state) await toggle('', '');
  }
}

final readAloudProvider = NotifierProvider<ReadAloud, bool>(ReadAloud.new);
