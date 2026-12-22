import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../models/artisan_profile.dart';
import '../services/voice_capture.dart';
import '../services/tts_service.dart';
import 'catalog_generating_screen.dart';

enum _VoiceState { idle, listening, recorded }

/// After the photo is captured, ask the artisan to describe the product out
/// loud — matches the Stitch "product type & description" voice screen.
/// This recording is what /pipeline/run turns into attributes + a bilingual
/// listing (Phase 3).
class ProductVoiceScreen extends StatefulWidget {
  final ArtisanProfile profile;
  final Uint8List photoBytes;

  const ProductVoiceScreen({super.key, required this.profile, required this.photoBytes});

  @override
  State<ProductVoiceScreen> createState() => _ProductVoiceScreenState();
}

class _ProductVoiceScreenState extends State<ProductVoiceScreen> {
  final _voice = VoiceCapture();
  _VoiceState _state = _VoiceState.idle;
  Uint8List? _recordedWav;
  String? _error;

  @override
  void initState() {
    super.initState();
    TtsService.instance.setLanguage(widget.profile.language);
    WidgetsBinding.instance.addPostFrameCallback((_) => TtsService.instance.speak(
        'बहुत बढ़िया फोटो! अब बताइए, यह किस प्रकार का उत्पाद है, यह किस चीज़ से बना है, और इसकी क्या खासियत है?'));
  }

  Future<void> _onMicTap() async {
    if (_state == _VoiceState.listening) {
      final wav = await _voice.stop();
      setState(() { _state = _VoiceState.recorded; _recordedWav = wav; });
      return;
    }
    await TtsService.instance.stop();
    final started = await _voice.start();
    if (!started) {
      setState(() => _error = 'Microphone permission denied.');
      return;
    }
    setState(() { _state = _VoiceState.listening; _error = null; });
  }

  void _onContinue() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CatalogGeneratingScreen(
          profile: widget.profile,
          photoBytes: widget.photoBytes,
          voiceWav: _recordedWav!,
        ),
      ),
    );
  }

  @override
  void dispose() {
    TtsService.instance.stop();
    _voice.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.sand,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Text('Describe Your Product',
                        style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.memory(widget.photoBytes, height: 160, width: double.infinity, fit: BoxFit.cover),
              ),
              const SizedBox(height: 20),
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _question('1.', 'यह किस प्रकार का उत्पाद है?', 'What type of product is it?'),
                    const Divider(height: 24),
                    _question('2.', 'यह किस चीज़ से बना है और इसकी क्या खासियत है?',
                        "What is it made of & what makes it special?"),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              GestureDetector(
                onTap: _onMicTap,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _state == _VoiceState.listening ? KColors.brickRed : KColors.terracotta,
                    boxShadow: [
                      BoxShadow(
                        color: (_state == _VoiceState.listening ? KColors.brickRed : KColors.terracotta)
                            .withOpacity(0.25),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Icon(
                    _state == _VoiceState.listening
                        ? Icons.stop
                        : (_state == _VoiceState.recorded ? Icons.check : Icons.mic),
                    color: Colors.white,
                    size: 40,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                switch (_state) {
                  _VoiceState.idle => 'बोलें — आपकी आवाज़ से उत्पाद का विवरण दर्ज हो जाएगा',
                  _VoiceState.listening => 'सुन रहे हैं... (Listening)',
                  _VoiceState.recorded => 'रिकॉर्ड हो गया ✓ (Recorded)',
                },
                style: TextStyle(color: KColors.terracotta, fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: KColors.brickRed, fontSize: 12)),
              ],
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _state == _VoiceState.recorded ? _onContinue : null,
                  child: const Text('पुढे चला · Generate Catalog'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _question(String number, String hi, String en) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(number, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(hi, style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(en, style: TextStyle(color: KColors.charcoal.withOpacity(0.7), fontSize: 13)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: child,
    );
  }
}
