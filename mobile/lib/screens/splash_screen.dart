import 'package:flutter/material.dart';
import '../theme.dart';
import 'onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _entrance =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..forward();
  late final AnimationController _ripple =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 2500), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const OnboardingScreen()),
      );
    });
  }

  @override
  void dispose() {
    _entrance.dispose();
    _ripple.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.sand,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(flex: 2),
            _buildMedallion(),
            const SizedBox(height: 28),
            FadeTransition(
              opacity: _entrance,
              child: Column(
                children: [
                  Text('Karigar Connect',
                      style: Theme.of(context)
                          .textTheme
                          .displayLarge
                          ?.copyWith(fontSize: 30, color: KColors.terracotta)),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _threadLine(),
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(color: KColors.ochre, shape: BoxShape.circle),
                      ),
                      _threadLine(),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Bridging Hands to Markets',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontStyle: FontStyle.italic, fontSize: 14, color: KColors.charcoal)),
                  const SizedBox(height: 4),
                  Text('शिल्पकार से संसार तक',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600, color: KColors.terracotta.withOpacity(0.8))),
                ],
              ),
            ),
            const Spacer(flex: 3),
            _buildLoadingDots(),
            const SizedBox(height: 12),
            Text('Team KarigarConnect · SIH 2026 · PS 90',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: KColors.charcoal.withOpacity(0.6))),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _threadLine() => Container(width: 48, height: 1.5, color: KColors.ochre.withOpacity(0.6));

  Widget _buildMedallion() {
    return SizedBox(
      width: 220,
      height: 220,
      child: AnimatedBuilder(
        animation: _ripple,
        builder: (context, child) {
          return Stack(
            alignment: Alignment.center,
            children: [
              _ring(200, 0.35, (_ripple.value)),
              _ring(170, 0.5, ((_ripple.value + 0.33) % 1.0)),
              _ring(140, 0.7, ((_ripple.value + 0.66) % 1.0)),
              child!,
            ],
          );
        },
        child: ScaleTransition(
          scale: CurvedAnimation(parent: _entrance, curve: Curves.easeOutBack),
          child: Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: KColors.terracotta, width: 2),
              boxShadow: [
                BoxShadow(
                    color: KColors.terracotta.withOpacity(0.2), blurRadius: 20, spreadRadius: 2),
              ],
            ),
            child: Icon(Icons.palette_outlined, size: 48, color: KColors.terracotta),
          ),
        ),
      ),
    );
  }

  Widget _ring(double baseSize, double baseOpacity, double t) {
    final size = baseSize * (0.9 + 0.2 * t);
    final opacity = baseOpacity * (1 - t);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: KColors.ochre.withOpacity(opacity), width: 1.5),
      ),
    );
  }

  Widget _buildLoadingDots() {
    return AnimatedBuilder(
      animation: _ripple,
      builder: (context, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (i) {
            final phase = (_ripple.value * 3 - i) % 3;
            final active = phase >= 0 && phase < 1;
            return Container(
              width: active ? 10 : 8,
              height: active ? 10 : 8,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active ? KColors.terracotta : KColors.terracotta.withOpacity(0.25),
              ),
            );
          }),
        );
      },
    );
  }
}
