import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

// localhost works for `flutter run -d chrome` against the gateway from
// Refdoc/KarigarConnect_ClaudeCode_BuildPlan.md Phase 0/1. On an Android
// emulator this would need to become 10.0.2.2 instead. Port is 8010, not
// the plan's 8000, because 8000 is already used by an unrelated local
// process on this dev machine — see infra/docker-compose.yml.
const String kGatewayBaseUrl = 'http://localhost:8010';
const String kCatalogingBaseUrl = 'http://localhost:8001';
const String kPricingBaseUrl = 'http://localhost:8002';
const String kPublishingBaseUrl = 'http://localhost:8003';

// No auth/login system exists (out of scope per the build plan) — every
// screen acts on this seeded artisan (Asha Devi, Jaipur block printing) as
// a stand-in for "the logged-in artisan". New catalog entries created by
// the onboarding→camera→voice flow are attributed to them too, so the
// Catalog/Orders/Earnings tabs all show a consistent, connected story.
const String kDemoArtisanId = '22222222-2222-2222-2222-222222222221';

class ApiClient {
  Future<List<dynamic>> fetchProducts() async {
    final res = await http.get(Uri.parse('$kGatewayBaseUrl/products'));
    if (res.statusCode != 200) {
      throw Exception('gateway returned ${res.statusCode}');
    }
    return jsonDecode(res.body) as List<dynamic>;
  }

  Future<Map<String, dynamic>> fetchProduct(String id) async {
    final res = await http.get(Uri.parse('$kGatewayBaseUrl/products/$id'));
    if (res.statusCode != 200) {
      throw Exception('gateway returned ${res.statusCode}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<List<dynamic>> fetchArtisanProducts(String artisanId) async {
    final res = await http.get(Uri.parse('$kGatewayBaseUrl/artisans/$artisanId/products'));
    if (res.statusCode != 200) {
      throw Exception('gateway returned ${res.statusCode}');
    }
    return jsonDecode(res.body) as List<dynamic>;
  }

  Future<Map<String, dynamic>> fetchEarnings(String artisanId) async {
    final res = await http.get(Uri.parse('$kGatewayBaseUrl/artisans/$artisanId/earnings'));
    if (res.statusCode != 200) {
      throw Exception('gateway returned ${res.statusCode}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<List<dynamic>> fetchOrders(String artisanId) async {
    final res = await http.get(Uri.parse('$kGatewayBaseUrl/artisans/$artisanId/orders'));
    if (res.statusCode != 200) {
      throw Exception('gateway returned ${res.statusCode}');
    }
    return jsonDecode(res.body) as List<dynamic>;
  }

  Future<Map<String, dynamic>> submitVoiceCommand(String orderId, Uint8List voiceWav) async {
    final req = http.MultipartRequest(
      'POST', Uri.parse('$kCatalogingBaseUrl/orders/voice-command'),
    );
    req.fields['order_id'] = orderId;
    req.files.add(http.MultipartFile.fromBytes('voice', voiceWav, filename: 'command.wav'));
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode != 200) {
      throw Exception('cataloging returned ${res.statusCode}: ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// Transcribes a spoken self-introduction and extracts name/language/
  /// craft/location from it — the voice-first onboarding step.
  Future<Map<String, dynamic>> parseProfile(Uint8List voiceWav) async {
    final req = http.MultipartRequest(
      'POST', Uri.parse('$kCatalogingBaseUrl/onboarding/parse-profile'),
    );
    req.files.add(http.MultipartFile.fromBytes('voice', voiceWav, filename: 'profile.wav'));
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode != 200) {
      throw Exception('cataloging returned ${res.statusCode}: ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// Runs the full AI cataloging pipeline on a captured photo + spoken
  /// product description: quality-check, segmentation, staging,
  /// transcription, attribute extraction, bilingual listing generation.
  Future<Map<String, dynamic>> runCatalogingPipeline({
    required Uint8List photoBytes,
    required Uint8List voiceWav,
    String artisanId = kDemoArtisanId,
  }) async {
    final req = http.MultipartRequest('POST', Uri.parse('$kCatalogingBaseUrl/pipeline/run'));
    req.fields['artisan_id'] = artisanId;
    req.files.add(http.MultipartFile.fromBytes('photo', photoBytes, filename: 'photo.jpg'));
    req.files.add(http.MultipartFile.fromBytes('voice', voiceWav, filename: 'voice.wav'));
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode != 200) {
      throw Exception('cataloging returned ${res.statusCode}: ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// Generic transcription for voice commands (tab-switching, "repeat
  /// that", etc.) — the same Whisper adapter used everywhere else.
  Future<Map<String, dynamic>> transcribe(Uint8List voiceWav) async {
    final req = http.MultipartRequest('POST', Uri.parse('$kCatalogingBaseUrl/voice/transcribe'));
    req.files.add(http.MultipartFile.fromBytes('voice', voiceWav, filename: 'command.wav'));
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode != 200) {
      throw Exception('cataloging returned ${res.statusCode}: ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// Runs the fair dynamic pricing engine on a just-cataloged product.
  Future<Map<String, dynamic>> priceProduct(String productId) async {
    final res = await http.post(
      Uri.parse('$kPricingBaseUrl/pricing/final'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'product_id': productId}),
    );
    if (res.statusCode != 200) {
      throw Exception('pricing returned ${res.statusCode}: ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// Pushes a product to every listing channel at once: WhatsApp catalog,
  /// the storefront, and the government-backed ONDC + India Handmade
  /// networks (services/publishing/channels.js already implements all four).
  Future<Map<String, dynamic>> publishAll(String productId) async {
    final res = await http.post(
      Uri.parse('$kPublishingBaseUrl/publish/all'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'product_id': productId}),
    );
    if (res.statusCode != 200) {
      throw Exception('publishing returned ${res.statusCode}: ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }
}
