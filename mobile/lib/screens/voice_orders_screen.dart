import 'dart:async';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/api_client.dart';
import '../services/voice_capture.dart';
import '../services/tts_service.dart';

/// Polls for this artisan's orders (Phase 6's "simple polling endpoint is
/// fine for localhost" — no push notifications needed) and lets them speak
/// accept/reject/ship, matched by the cataloging service's Whisper adapter.
class VoiceOrdersScreen extends StatefulWidget {
  const VoiceOrdersScreen({super.key});

  @override
  State<VoiceOrdersScreen> createState() => _VoiceOrdersScreenState();
}

class _VoiceOrdersScreenState extends State<VoiceOrdersScreen> {
  final _api = ApiClient();
  final _voice = VoiceCapture();
  List<dynamic> _orders = [];
  bool _loading = true;
  String? _recordingOrderId;
  String? _statusMessage;
  Timer? _pollTimer;
  int? _lastKnownOrderCount;

  @override
  void initState() {
    super.initState();
    _load();
    _pollTimer = Timer.periodic(const Duration(seconds: 8), (_) => _load());
  }

  @override
  void dispose() {
    TtsService.instance.stop();
    _pollTimer?.cancel();
    _voice.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final orders = await _api.fetchOrders(kDemoArtisanId);
      if (!mounted) return;
      final pending = orders.where((o) => o['status'] == 'pending').length;
      if (_lastKnownOrderCount == null) {
        TtsService.instance.speak(orders.isEmpty
            ? 'अभी तक कोई ऑर्डर नहीं आया है।'
            : 'आपके पास कुल ${orders.length} ऑर्डर हैं, जिनमें से $pending अभी बाकी हैं।');
      } else if (orders.length > _lastKnownOrderCount!) {
        TtsService.instance.speak('नया ऑर्डर आया है! कृपया देखें और बोलकर स्वीकार करें।');
      }
      _lastKnownOrderCount = orders.length;
      setState(() { _orders = orders; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _startRecording(String orderId) async {
    await TtsService.instance.stop();
    if (!await _voice.start()) return;
    setState(() => _recordingOrderId = orderId);
  }

  Future<void> _stopAndSubmit(String orderId) async {
    final wav = await _voice.stop();
    setState(() { _recordingOrderId = null; _statusMessage = 'Processing…'; });
    try {
      final result = await _api.submitVoiceCommand(orderId, wav);
      final intent = result['matched_intent'] as String?;
      setState(() => _statusMessage = intent != null
          ? 'Heard: "${result['transcript']}" → $intent'
          : 'Heard: "${result['transcript']}" — say accept, reject, or ship.');
      TtsService.instance.speak(intent != null
          ? 'ठीक है, ऑर्डर को $intent कर दिया गया है।'
          : 'माफ़ कीजिए, मैं समझ नहीं पाया। कृपया स्वीकार, अस्वीकार, या भेजें बोलें।');
      await _load();
    } catch (e) {
      setState(() => _statusMessage = 'Could not process voice command: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.sand,
      appBar: AppBar(
        backgroundColor: KColors.sand,
        elevation: 0,
        foregroundColor: KColors.charcoal,
        title: const Text('Voice Order Manager'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_statusMessage != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                      child: Text(_statusMessage!),
                    ),
                  if (_orders.isEmpty) const Text('No orders yet.'),
                  ..._orders.map(_orderCard),
                ],
              ),
            ),
    );
  }

  Widget _orderCard(dynamic order) {
    final status = order['status'] as String;
    final recording = _recordingOrderId == order['id'];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(order['title_en'] ?? order['title_hi'] ?? 'Untitled', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Qty ${order['quantity']} · ${order['buyer_name']}'),
            if (order['voice_notification_log'] != null) ...[
              const SizedBox(height: 6),
              Text('🔊 ${order['voice_notification_log']}',
                  style: TextStyle(color: KColors.terracotta, fontStyle: FontStyle.italic)),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                _statusChip(status),
                const Spacer(),
                if (status == 'pending')
                  ElevatedButton.icon(
                    onPressed: () => recording ? _stopAndSubmit(order['id']) : _startRecording(order['id']),
                    icon: Icon(recording ? Icons.stop : Icons.mic, size: 18),
                    label: Text(recording ? 'Stop' : 'Speak'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: recording ? KColors.brickRed : KColors.terracotta,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(String status) {
    final color = switch (status) {
      'accepted' => KColors.sage,
      'shipped' => KColors.ochre,
      'delivered' => KColors.sage,
      _ => KColors.charcoal.withOpacity(0.4),
    };
    return Chip(
      label: Text(status, style: const TextStyle(color: Colors.white, fontSize: 11)),
      backgroundColor: color,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
    );
  }
}
