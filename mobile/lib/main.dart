import 'package:flutter/material.dart';
import 'theme.dart';
import 'screens/splash_screen.dart';

void main() {
  runApp(const KarigarConnectApp());
}

class KarigarConnectApp extends StatelessWidget {
  const KarigarConnectApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Karigar Connect',
      debugShowCheckedModeBanner: false,
      theme: buildKarigarTheme(),
      // Running as a single web page (not a real phone), so pin the whole
      // app into a phone-width frame — otherwise a wide desktop browser
      // window would stretch every screen edge-to-edge instead of reading
      // as "a mobile app".
      builder: (context, child) {
        final screenWidth = MediaQuery.sizeOf(context).width;
        final frameWidth = screenWidth < 430 ? screenWidth : 430.0;
        return Container(
          color: KColors.charcoal,
          alignment: Alignment.center,
          width: double.infinity,
          height: double.infinity,
          child: SizedBox(
            width: frameWidth,
            height: double.infinity,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(frameWidth < 430 ? 0 : 28),
                boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 40)],
              ),
              child: child,
            ),
          ),
        );
      },
      home: const SplashScreen(),
    );
  }
}
