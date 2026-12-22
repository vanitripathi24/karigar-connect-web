import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/api_client.dart';
import '../services/voice_capture.dart';
import '../services/tts_service.dart';
import 'catalog_tab_screen.dart';
import 'voice_orders_screen.dart';
import 'earnings_garden_screen.dart';

/// Ties Catalog, Voice Orders, and Earnings Garden together behind one
/// bottom navigation bar, plus a floating mic that accepts spoken
/// navigation commands ("catalog", "orders", "earnings", "repeat that")
/// — say something and the matching action happens.
///
/// Only the active tab is built (not an IndexedStack of all three) so
/// each tab's on-load narration only speaks when you actually switch to
/// it, instead of all three talking over each other at once.
class MainShell extends StatefulWidget {
  final Map<String, dynamic>? highlightProduct;
  final Uint8List? highlightPhotoBytes;

  const MainShell({super.key, this.highlightProduct, this.highlightPhotoBytes});

  @override
  State<MainShell> createState() => _MainShellState();
}

enum _CommandState { idle, listening, processing }

class _MainShellState extends State<MainShell> {
  final _api = ApiClient();
  final _voice = VoiceCapture();
  int _tab = 0;
  int _instanceTick = 0;
  _CommandState _commandState = _CommandState.idle;
  String? _lastHeard;

  Future<void> _onMicTap() async {
    if (_commandState == _CommandState.listening) {
      setState(() => _commandState = _CommandState.processing);
      try {
        final wav = await _voice.stop();
        final result = await _api.transcribe(wav);
        final transcript = (result['text'] as String? ?? '').toLowerCase();
        setState(() => _lastHeard = transcript);
        _handleCommand(transcript);
      } catch (e) {
        TtsService.instance.speak('माफ़ कीजिए, मैं सुन नहीं पाया।');
      } finally {
        if (mounted) setState(() => _commandState = _CommandState.idle);
      }
      return;
    }
    await TtsService.instance.stop();
    if (!await _voice.start()) return;
    setState(() { _commandState = _CommandState.listening; _lastHeard = null; });
  }

  void _handleCommand(String transcript) {
    bool has(List<String> words) => words.any((w) => transcript.contains(w));

    if (has(['catalog', 'product', 'कैटलॉग', 'उत्पाद', 'सामान'])) {
      setState(() { _tab = 0; _instanceTick++; });
    } else if (has(['order', 'ऑर्डर'])) {
      setState(() { _tab = 1; _instanceTick++; });
    } else if (has(['earning', 'money', 'income', 'कमाई', 'पैसा', 'पैसे'])) {
      setState(() { _tab = 2; _instanceTick++; });
    } else if (has(['repeat', 'again', 'दोबारा', 'फिर']) ) {
      setState(() => _instanceTick++);
    } else {
      TtsService.instance.speak('माफ़ कीजिए, कृपया कैटलॉग, ऑर्डर, कमाई, या दोबारा बोलें।');
    }
  }

  @override
  void dispose() {
    _voice.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tab = switch (_tab) {
      0 => CatalogTabScreen(
          key: ValueKey('catalog-$_instanceTick'),
          highlightProduct: _instanceTick == 0 ? widget.highlightProduct : null,
          highlightPhotoBytes: _instanceTick == 0 ? widget.highlightPhotoBytes : null,
        ),
      1 => VoiceOrdersScreen(key: ValueKey('orders-$_instanceTick')),
      _ => EarningsGardenScreen(key: ValueKey('earnings-$_instanceTick')),
    };
    return Scaffold(
      body: Stack(
        children: [
          tab,
          Positioned(
            left: 0,
            right: 0,
            bottom: 90,
            child: Column(
              children: [
                if (_lastHeard != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    constraints: const BoxConstraints(maxWidth: 200),
                    decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(10)),
                    child: Text('"$_lastHeard"', style: const TextStyle(color: Colors.white, fontSize: 11)),
                  ),
                FloatingActionButton(
                  heroTag: 'voice-command-fab',
                  backgroundColor: _commandState == _CommandState.listening ? KColors.brickRed : KColors.terracotta,
                  onPressed: _onMicTap,
                  child: _commandState == _CommandState.processing
                      ? const SizedBox(
                          width: 20, height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : Icon(_commandState == _CommandState.listening ? Icons.stop : Icons.mic),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        backgroundColor: KColors.sand,
        indicatorColor: KColors.terracotta.withOpacity(0.15),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront), label: 'Catalog'),
          NavigationDestination(icon: Icon(Icons.notifications_outlined), selectedIcon: Icon(Icons.notifications), label: 'Orders'),
          NavigationDestination(icon: Icon(Icons.eco_outlined), selectedIcon: Icon(Icons.eco), label: 'Earnings'),
        ],
      ),
    );
  }
}
