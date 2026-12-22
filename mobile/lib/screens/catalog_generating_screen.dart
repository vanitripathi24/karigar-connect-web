import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../models/artisan_profile.dart';
import '../services/api_client.dart';
import '../services/tts_service.dart';
import 'main_shell.dart';

const _kStages = [
  'Quality Check',
  'Background Segmentation',
  'Lifestyle Staging',
  'Voice Transcription',
  'Attribute Extraction',
  'Bilingual Listing Generation',
  'Fair Price Calculation',
];

/// Runs the real AI cataloging pipeline (Phase 3) then the pricing engine
/// (Phase 4) on the just-captured photo + voice description, showing the
/// pipeline's stage names as a progress checklist while it works — this is
/// a genuine backend call, not a canned animation; the checklist just
/// steps forward on a timer since there's no streaming progress API.
class CatalogGeneratingScreen extends StatefulWidget {
  final ArtisanProfile profile;
  final Uint8List photoBytes;
  final Uint8List voiceWav;

  const CatalogGeneratingScreen({
    super.key,
    required this.profile,
    required this.photoBytes,
    required this.voiceWav,
  });

  @override
  State<CatalogGeneratingScreen> createState() => _CatalogGeneratingScreenState();
}

class _CatalogGeneratingScreenState extends State<CatalogGeneratingScreen> {
  final _api = ApiClient();
  int _visibleStage = 0;
  Timer? _ticker;
  String? _error;

  @override
  void initState() {
    super.initState();
    TtsService.instance.setLanguage(widget.profile.language);
    WidgetsBinding.instance.addPostFrameCallback((_) => TtsService.instance
        .speak('धन्यवाद! अब मैं आपकी फोटो और आवाज़ से पूरा कैटलॉग बना रहा हूँ। कृपया प्रतीक्षा करें।'));
    _ticker = Timer.periodic(const Duration(milliseconds: 900), (_) {
      if (_visibleStage < _kStages.length - 1) setState(() => _visibleStage++);
    });
    _run();
  }

  Future<void> _run() async {
    try {
      final pipelineResult = await _api.runCatalogingPipeline(
        photoBytes: widget.photoBytes,
        voiceWav: widget.voiceWav,
      );
      final productId = pipelineResult['product_id'] as String;
      setState(() => _visibleStage = _kStages.length - 1);

      try {
        await _api.priceProduct(productId);
      } catch (_) {
        // Pricing is best-effort here — the product still exists and is
        // viewable without a price yet if this fails.
      }

      final product = await _api.fetchProduct(productId);
      if (!mounted) return;

      _ticker?.cancel();
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => MainShell(
            highlightProduct: product,
            highlightPhotoBytes: widget.photoBytes,
          ),
        ),
        (route) => false,
      );
    } catch (e) {
      _ticker?.cancel();
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.charcoal,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_error == null) ...[
                const CircularProgressIndicator(color: Colors.white),
                const SizedBox(height: 8),
              ] else
                Icon(Icons.error_outline, color: KColors.brickRed, size: 40),
              const SizedBox(height: 24),
              Text(
                _error == null ? 'AI कैटलॉग बना रहे हैं...' : 'कुछ गड़बड़ हुई',
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
              ),
              Text(
                _error ?? 'Generating your catalog listing',
                style: const TextStyle(color: Colors.white70),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              ..._kStages.asMap().entries.map((entry) {
                final done = entry.key < _visibleStage || (_error == null && entry.key <= _visibleStage);
                final active = entry.key == _visibleStage && _error == null;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Icon(
                        done ? Icons.check_circle : Icons.circle_outlined,
                        color: done ? KColors.sage : Colors.white38,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Text(entry.value,
                          style: TextStyle(
                            color: active ? Colors.white : Colors.white60,
                            fontWeight: active ? FontWeight.bold : FontWeight.normal,
                          )),
                    ],
                  ),
                );
              }),
              if (_error != null) ...[
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('Go Back'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
