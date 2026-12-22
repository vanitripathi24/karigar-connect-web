import 'package:flutter/material.dart';
import '../theme.dart';
import '../models/artisan_profile.dart';
import '../services/api_client.dart';
import '../services/voice_capture.dart';
import '../services/tts_service.dart';
import 'camera_capture_screen.dart';

const _kLanguages = ['Hindi', 'Punjabi', 'Maithili', 'Urdu', 'Kashmiri', 'Gondi', 'Assamese'];

const _kCrafts = <String, IconData>{
  'Block Printing': Icons.grid_on,
  'Phulkari Embroidery': Icons.auto_awesome_mosaic,
  'Madhubani Painting': Icons.brush,
  'Chikankari': Icons.texture,
  'Pashmina Weaving': Icons.texture_outlined,
  'Terracotta Pottery': Icons.local_florist,
  'Dhokra Casting': Icons.workspaces_outline,
  'Bamboo Craft': Icons.eco_outlined,
};

enum _VoiceState { idle, listening, processing, done }

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _api = ApiClient();
  final _voice = VoiceCapture();
  final _nameController = TextEditingController();
  final _locationController = TextEditingController();
  String? _language;
  String? _craft;
  _VoiceState _voiceState = _VoiceState.idle;
  String? _voiceError;

  @override
  void initState() {
    super.initState();
    TtsService.instance.setLanguage('hindi');
    WidgetsBinding.instance.addPostFrameCallback((_) => TtsService.instance.speak(
        'नमस्ते कारीगर जी! अपना नाम, अपना काम, और अपना शहर बोलें। मैं आपकी प्रोफाइल अपने आप बना दूँगा।'));
  }

  bool get _canContinue =>
      _nameController.text.trim().isNotEmpty &&
      _language != null &&
      _craft != null &&
      _locationController.text.trim().isNotEmpty;

  Future<void> _onMicTap() async {
    if (_voiceState == _VoiceState.listening) {
      setState(() => _voiceState = _VoiceState.processing);
      try {
        final wav = await _voice.stop();
        final result = await _api.parseProfile(wav);
        _applyParsedProfile(result);
        setState(() => _voiceState = _VoiceState.done);
      } catch (e) {
        setState(() { _voiceState = _VoiceState.idle; _voiceError = 'Could not process voice: $e'; });
      }
      return;
    }
    await TtsService.instance.stop();
    final started = await _voice.start();
    if (!started) {
      setState(() => _voiceError = 'Microphone permission denied.');
      return;
    }
    setState(() { _voiceState = _VoiceState.listening; _voiceError = null; });
  }

  void _applyParsedProfile(Map<String, dynamic> result) {
    final name = result['name'] as String?;
    final language = result['language'] as String?;
    final craft = result['craft_type'] as String?;
    final location = result['location'] as String?;

    if (name != null && name.toLowerCase() != 'unknown') _nameController.text = name;
    if (location != null && location.toLowerCase() != 'unknown') _locationController.text = location;

    if (language != null) {
      final match = _kLanguages.firstWhere(
        (l) => l.toLowerCase() == language.toLowerCase() || language.toLowerCase().contains(l.toLowerCase()),
        orElse: () => '',
      );
      if (match.isNotEmpty) _language = match;
    }
    if (craft != null) {
      final match = _kCrafts.keys.firstWhere(
        (c) => c.toLowerCase().contains(craft.toLowerCase()) || craft.toLowerCase().contains(c.toLowerCase().split(' ').first),
        orElse: () => '',
      );
      if (match.isNotEmpty) _craft = match;
    }
    setState(() {});

    if (_language != null) TtsService.instance.setLanguage(_language);
    final heard = [
      if (_nameController.text.isNotEmpty) _nameController.text,
      if (_craft != null) _craft,
      if (_locationController.text.isNotEmpty) _locationController.text,
    ].where((s) => s != null).join(', ');
    TtsService.instance.speak(heard.isEmpty
        ? 'माफ़ कीजिए, मैं समझ नहीं पाया। कृपया दोबारा बोलें, या नीचे टाइप करें।'
        : 'मैंने सुना: $heard। कृपया जांच लें और आगे बढ़ें दबाएं।');
  }

  void _onContinue() {
    final profile = ArtisanProfile(
      name: _nameController.text.trim(),
      language: _language!,
      craftType: _craft!,
      location: _locationController.text.trim(),
    );
    debugPrint(profile.toString());
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CameraCaptureScreen(profile: profile)),
    );
  }

  @override
  void dispose() {
    TtsService.instance.stop();
    _voice.dispose();
    _nameController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.sand,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('नमस्ते कारीगर जी!', style: Theme.of(context).textTheme.headlineMedium),
            Text('अपना परिचय दें · Introduce yourself',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(color: KColors.terracotta)),
            const SizedBox(height: 4),
            Text('अपना नाम, काम और शहर बोलें — हम अपने आप आपकी प्रोफाइल बना देंगे।',
                style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 24),
            _voiceSection(),
            const SizedBox(height: 28),
            const Divider(),
            const SizedBox(height: 12),
            Text('या टाइप करें · Or fill in manually', style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 16),
            Text('नाम / Name', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            _card(
              child: TextField(
                controller: _nameController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(hintText: 'Your name', border: InputBorder.none),
              ),
            ),
            const SizedBox(height: 20),
            Text('भाषा / Language', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            _card(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _kLanguages.map((lang) {
                  final selected = _language == lang;
                  return ChoiceChip(
                    label: Text(lang),
                    selected: selected,
                    selectedColor: KColors.terracotta,
                    labelStyle: TextStyle(color: selected ? Colors.white : KColors.charcoal),
                    onSelected: (_) => setState(() {
                      _language = lang;
                      TtsService.instance.setLanguage(lang);
                    }),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 20),
            Text('शिल्प / Craft', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            _card(
              child: GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 2.6,
                children: _kCrafts.entries.map((e) {
                  final selected = _craft == e.key;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _craft = e.key),
                    child: Container(
                      decoration: BoxDecoration(
                        color: selected ? KColors.terracotta.withOpacity(0.12) : KColors.sand,
                        border: Border.all(
                            color: selected ? KColors.terracotta : Colors.black12, width: 1.4),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          Icon(e.value,
                              size: 20,
                              color: selected ? KColors.terracotta : KColors.charcoal),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(e.key,
                                style: const TextStyle(fontSize: 12),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 20),
            Text('स्थान / Location', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            _card(
              child: TextField(
                controller: _locationController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'City, State',
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _canContinue ? _onContinue : null,
                child: const Text('आगे बढ़ें / Confirm & Next'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _voiceSection() {
    return Column(
      children: [
        GestureDetector(
          onTap: _onMicTap,
          child: Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _voiceState == _VoiceState.listening
                  ? KColors.brickRed
                  : KColors.terracotta,
              boxShadow: [
                BoxShadow(
                  color: (_voiceState == _VoiceState.listening ? KColors.brickRed : KColors.terracotta)
                      .withOpacity(0.25),
                  blurRadius: 24,
                  spreadRadius: 6,
                ),
              ],
            ),
            child: Center(
              child: _voiceState == _VoiceState.processing
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_voiceState == _VoiceState.listening ? Icons.stop : Icons.mic,
                            color: Colors.white, size: 36),
                        const SizedBox(height: 6),
                        Text(_voiceState == _VoiceState.listening ? 'TAP TO STOP' : 'TAP TO SPEAK',
                            style: const TextStyle(
                                color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11)),
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_voiceState == _VoiceState.listening)
          _pill('सुन रहे हैं... (Listening freely)', KColors.sage)
        else if (_voiceState == _VoiceState.processing)
          _pill('समझ रहे हैं... (Processing)', KColors.ochre)
        else if (_voiceState == _VoiceState.done)
          _pill('पहचाना गया ✓ (Detected — check below)', KColors.sage),
        if (_voiceError != null) ...[
          const SizedBox(height: 8),
          Text(_voiceError!, style: TextStyle(color: KColors.brickRed, fontSize: 12)),
        ],
      ],
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)],
      ),
      child: child,
    );
  }
}
