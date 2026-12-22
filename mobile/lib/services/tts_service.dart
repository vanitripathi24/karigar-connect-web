import 'package:flutter_tts/flutter_tts.dart';

/// Thin wrapper around flutter_tts (native TTS on mobile/desktop, the Web
/// Speech API under the hood on web) — the "AI assistant" voice that
/// narrates every screen. A single shared instance so speech on one
/// screen is cancelled when another screen wants to speak.
class TtsService {
  TtsService._();
  static final TtsService instance = TtsService._();

  final _tts = FlutterTts();
  String _langCode = 'hi-IN';

  /// Maps the onboarding profile's chosen language to a BCP-47 tag so
  /// every later screen speaks in the artisan's own language.
  void setLanguage(String? languageName) {
    const map = {
      'hindi': 'hi-IN',
      'punjabi': 'pa-IN',
      'maithili': 'hi-IN', // no distinct Maithili voice on most TTS engines
      'urdu': 'ur-IN',
      'kashmiri': 'hi-IN',
      'gondi': 'hi-IN',
      'assamese': 'as-IN',
      'english': 'en-IN',
    };
    _langCode = map[languageName?.toLowerCase()] ?? 'hi-IN';
  }

  Future<void> speak(String text) async {
    await _tts.stop();
    await _tts.setLanguage(_langCode);
    await _tts.setPitch(1.0);
    await _tts.setSpeechRate(0.48);
    await _tts.speak(text);
  }

  Future<void> stop() => _tts.stop();
}
