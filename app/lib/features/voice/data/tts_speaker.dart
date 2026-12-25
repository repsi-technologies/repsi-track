import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:logging/logging.dart';

final _log = Logger('voice');

abstract interface class Speaker {
  /// Says [text]. [urgent] cuts off what is being said.
  Future<void> say(String text, {bool urgent = false});
  Future<void> stop();
}

/// The phone's own voice. Best effort: a phone without one stays silent, and
/// the ride is never disturbed.
class TtsSpeaker implements Speaker {
  final _tts = FlutterTts();
  Future<void>? _ready;

  Future<void> _setUp() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      // Music gets quieter for a moment and goes on.
      await _tts.setSharedInstance(true);
      await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
        IosTextToSpeechAudioCategoryOptions.mixWithOthers,
        IosTextToSpeechAudioCategoryOptions.duckOthers,
      ], IosTextToSpeechAudioMode.voicePrompt);
    }
    // The texts are English, whatever the phone's language is.
    await _tts.setLanguage('en-IN');
  }

  @override
  Future<void> say(String text, {bool urgent = false}) async {
    try {
      await (_ready ??= _setUp());
      if (urgent) await _tts.stop();
      // Android: lower the music while speaking.
      await _tts.speak(text, focus: true);
    } catch (e) {
      _log.info('not spoken: $e');
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (e) {
      _log.info('not stopped: $e');
    }
  }
}
