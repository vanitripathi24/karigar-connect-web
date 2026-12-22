import 'dart:math';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/api_client.dart';
import '../services/tts_service.dart';

/// Growth stages tied to cumulative earnings — a straightforward
/// custom-paint tree, not photorealistic, per Phase 6 of the build plan.
class EarningsGardenScreen extends StatefulWidget {
  const EarningsGardenScreen({super.key});

  @override
  State<EarningsGardenScreen> createState() => _EarningsGardenScreenState();
}

class _EarningsGardenScreenState extends State<EarningsGardenScreen> {
  final _api = ApiClient();
  late Future<Map<String, dynamic>> _earningsFuture = _api.fetchEarnings(kDemoArtisanId);
  bool _spoken = false;

  void _speakSummary(double total, int orderCount) {
    if (_spoken) return;
    _spoken = true;
    TtsService.instance.speak(total <= 0
        ? 'अभी आपकी कमाई शुरू नहीं हुई है। जैसे ही कोई ऑर्डर स्वीकार होगा, आपका पेड़ बढ़ने लगेगा।'
        : 'आपकी कुल कमाई $total रुपये है, $orderCount ऑर्डर से।');
  }

  @override
  void dispose() {
    TtsService.instance.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.sand,
      appBar: AppBar(
        backgroundColor: KColors.sand,
        elevation: 0,
        foregroundColor: KColors.charcoal,
        title: const Text('Earnings Garden'),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _earningsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Could not load earnings.\n${snapshot.error}', textAlign: TextAlign.center));
          }
          final total = (snapshot.data?['total'] as num?)?.toDouble() ?? 0;
          final entries = (snapshot.data?['entries'] as List?) ?? [];
          WidgetsBinding.instance.addPostFrameCallback((_) => _speakSummary(total, entries.length));
          return RefreshIndicator(
            onRefresh: () async => setState(() => _earningsFuture = _api.fetchEarnings(kDemoArtisanId)),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                SizedBox(
                  height: 260,
                  child: CustomPaint(painter: _TreePainter(total: total), child: Container()),
                ),
                Center(
                  child: Text('₹${total.toStringAsFixed(0)}',
                      style: Theme.of(context)
                          .textTheme
                          .displayLarge
                          ?.copyWith(color: KColors.terracotta, fontSize: 32)),
                ),
                Center(
                  child: Text('Total earned · ${entries.length} completed order${entries.length == 1 ? '' : 's'}',
                      style: Theme.of(context).textTheme.bodyMedium),
                ),
                const SizedBox(height: 24),
                Text('Recent earnings', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                ...entries.map((e) => Card(
                      child: ListTile(
                        leading: Icon(Icons.spa_outlined, color: KColors.sage),
                        title: Text('₹${e['amount']}'),
                        subtitle: Text(e['created_at'].toString()),
                      ),
                    )),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TreePainter extends CustomPainter {
  final double total;
  _TreePainter({required this.total});

  // 0 = seed, 1 = sprout, 2 = sapling, 3 = full tree.
  double get _stage {
    if (total <= 0) return 0;
    if (total < 1000) return 1;
    if (total < 5000) return 2;
    return 3;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final groundY = size.height - 20;
    final trunkPaint = Paint()..color = KColors.terracotta;
    final leafPaint = Paint()..color = KColors.sage;
    final soilPaint = Paint()..color = KColors.charcoal.withOpacity(0.15);

    canvas.drawRect(Rect.fromLTWH(0, groundY, size.width, 20), soilPaint);

    final stage = _stage;
    final cx = size.width / 2;

    if (stage == 0) {
      canvas.drawCircle(Offset(cx, groundY - 4), 5, Paint()..color = KColors.ochre);
      return;
    }

    final double trunkHeight = 20 + 100 * min(stage / 3, 1.0);
    final double trunkWidth = 6 + 10 * min(stage / 3, 1.0);
    final trunkRect = Rect.fromLTWH(cx - trunkWidth / 2, groundY - trunkHeight, trunkWidth, trunkHeight);
    canvas.drawRRect(RRect.fromRectAndRadius(trunkRect, const Radius.circular(4)), trunkPaint);

    final canopyRadius = 20.0 + 55 * min(stage / 3, 1.0);
    final canopyCenter = Offset(cx, groundY - trunkHeight);
    canvas.drawCircle(canopyCenter, canopyRadius, leafPaint);
    canvas.drawCircle(canopyCenter.translate(-canopyRadius * 0.5, canopyRadius * 0.25), canopyRadius * 0.7,
        leafPaint..color = KColors.sage.withOpacity(0.8));
    canvas.drawCircle(canopyCenter.translate(canopyRadius * 0.5, canopyRadius * 0.25), canopyRadius * 0.7,
        leafPaint..color = KColors.sage.withOpacity(0.8));

    if (stage >= 3) {
      final fruitPaint = Paint()..color = KColors.brickRed;
      final rnd = Random(42);
      for (var i = 0; i < 6; i++) {
        final angle = rnd.nextDouble() * 2 * pi;
        final r = canopyRadius * 0.7;
        canvas.drawCircle(canopyCenter.translate(cos(angle) * r, sin(angle) * r), 4, fruitPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TreePainter oldDelegate) => oldDelegate.total != total;
}
