import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../theme.dart';
import '../models/artisan_profile.dart';
import '../services/tts_service.dart';
import 'product_voice_screen.dart';

/// Guided capture: every [_kCheckInterval] this grabs a real still from the
/// live camera and runs a cheap on-device heuristic on it (average
/// brightness for "well lit", center-vs-edge luminance contrast as a
/// stand-in for "subject roughly centered"). That's the "simple heuristic
/// first" version called for in Phase 2 — a real ML quality/segmentation
/// model replaces it in Phase 3.
class CameraCaptureScreen extends StatefulWidget {
  final ArtisanProfile profile;
  const CameraCaptureScreen({super.key, required this.profile});

  @override
  State<CameraCaptureScreen> createState() => _CameraCaptureScreenState();
}

enum _GuidanceState { searching, tooDark, offCenter, good }

const _kCheckInterval = Duration(milliseconds: 900);
const _kGoodStreakToCapture = 2; // ~1.8s of holding a good frame
const _kBrightnessThreshold = 70; // 0-255 scale
const _kContrastThreshold = 18; // center-vs-edge luminance gap

class _CameraCaptureScreenState extends State<CameraCaptureScreen> {
  CameraController? _controller;
  Timer? _timer;
  bool _busy = false;
  bool _captured = false;
  int _goodStreak = 0;
  String? _initError;
  _GuidanceState _state = _GuidanceState.searching;
  _GuidanceState? _lastSpokenState;
  DateTime? _lastSpokenAt;

  @override
  void initState() {
    super.initState();
    TtsService.instance.setLanguage(widget.profile.language);
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => TtsService.instance.speak('कैमरा तैयार है। वस्तु को फ्रेम में लाएं, मैं आपको दिशा बताता रहूँगा।'));
    _init();
  }

  Future<void> _init() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _initError = 'No camera found on this device.');
        return;
      }
      final controller = CameraController(cameras.first, ResolutionPreset.medium,
          enableAudio: false);
      await controller.initialize();
      if (!mounted) return;
      setState(() => _controller = controller);
      _timer = Timer.periodic(_kCheckInterval, (_) => _checkFrame());
    } catch (e) {
      setState(() => _initError = 'Camera unavailable: $e');
    }
  }

  Future<void> _checkFrame() async {
    final controller = _controller;
    if (controller == null || _busy || _captured || !controller.value.isInitialized) return;
    _busy = true;
    try {
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      _analyze(bytes);
    } catch (_) {
      // A transient capture failure just means we try again next tick.
    } finally {
      _busy = false;
    }
  }

  void _analyze(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return;
    final small = img.copyResize(decoded, width: 80);
    final w = small.width, h = small.height;

    double sumAll = 0;
    int countAll = 0;
    double sumCenter = 0;
    int countCenter = 0;
    final cx0 = w * 0.3, cx1 = w * 0.7, cy0 = h * 0.25, cy1 = h * 0.75;

    for (var y = 0; y < h; y += 2) {
      for (var x = 0; x < w; x += 2) {
        final p = small.getPixel(x, y);
        final lum = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
        sumAll += lum;
        countAll++;
        if (x >= cx0 && x <= cx1 && y >= cy0 && y <= cy1) {
          sumCenter += lum;
          countCenter++;
        }
      }
    }

    final avgAll = sumAll / countAll;
    final avgCenter = sumCenter / countCenter;
    final lit = avgAll >= _kBrightnessThreshold;
    final centered = (avgCenter - avgAll).abs() >= _kContrastThreshold;

    if (!mounted) return;
    setState(() {
      if (!lit) {
        _state = _GuidanceState.tooDark;
        _goodStreak = 0;
      } else if (!centered) {
        _state = _GuidanceState.offCenter;
        _goodStreak = 0;
      } else {
        _state = _GuidanceState.good;
        _goodStreak++;
      }
    });

    _maybeSpeakGuidance();

    if (_goodStreak >= _kGoodStreakToCapture) {
      _finishCapture();
    }
  }

  static const _kSpokenGuidance = {
    _GuidanceState.searching: 'वस्तु को फ्रेम में रखें',
    _GuidanceState.tooDark: 'थोड़ी और रोशनी चाहिए',
    _GuidanceState.offCenter: 'वस्तु को बीच में लाएं',
    _GuidanceState.good: 'बहुत बढ़िया, ऐसे ही रुकिए',
  };

  void _maybeSpeakGuidance() {
    if (_captured) return;
    final now = DateTime.now();
    final changed = _state != _lastSpokenState;
    final coolDownPassed = _lastSpokenAt == null || now.difference(_lastSpokenAt!) > const Duration(seconds: 3);
    if (changed || (coolDownPassed && _state != _GuidanceState.good)) {
      TtsService.instance.speak(_kSpokenGuidance[_state]!);
      _lastSpokenAt = now;
      _lastSpokenState = _state;
    }
  }

  Future<void> _finishCapture() async {
    if (_captured) return;
    _captured = true;
    _timer?.cancel();
    await TtsService.instance.stop();
    final controller = _controller;
    if (controller == null) return;
    final file = await controller.takePicture();
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProductVoiceScreen(profile: widget.profile, photoBytes: bytes),
      ),
    );
  }

  Color get _frameColor {
    switch (_state) {
      case _GuidanceState.good:
        return KColors.sage;
      case _GuidanceState.searching:
      case _GuidanceState.tooDark:
      case _GuidanceState.offCenter:
        return KColors.ochre;
    }
  }

  String get _guidanceText {
    switch (_state) {
      case _GuidanceState.searching:
        return 'वस्तु को फ्रेम में रखें · Place the object in frame';
      case _GuidanceState.tooDark:
        return 'प्रकाश धीमा है · Move to better light';
      case _GuidanceState.offCenter:
        return 'वस्तु को केंद्र में लाएं · Center the object';
      case _GuidanceState.good:
        return 'दूरी सही है · Good — hold still';
    }
  }

  @override
  void dispose() {
    TtsService.instance.stop();
    _timer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            _topBar(context),
            Expanded(child: _preview()),
            _bottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const Expanded(
            child: Text('Product Photo',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _preview() {
    if (_initError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_initError!, style: const TextStyle(color: Colors.white70), textAlign: TextAlign.center),
        ),
      );
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        CameraPreview(controller),
        Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: 220,
            height: 300,
            decoration: BoxDecoration(
              border: Border.all(color: _frameColor, width: 3),
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        ),
        Positioned(
          top: 16,
          left: 16,
          right: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.55),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(_guidanceText,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                textAlign: TextAlign.center),
          ),
        ),
      ],
    );
  }

  Widget _bottomBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _frameColor, width: 4),
            ),
            child: Center(
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(shape: BoxShape.circle, color: _frameColor),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text('सही एंगल मिलते ही अपने आप फोटो लेगा · Auto-captures on good frame',
              style: TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }
}
