import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(const Lmaw9afMobileApp());
}

class Lmaw9afMobileApp extends StatelessWidget {
  const Lmaw9afMobileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lmaw9af (الموقف)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF10B981), // Emerald
          primary: const Color(0xFF059669),
          surface: Colors.white,
        ),
        fontFamily: 'Segoe UI',
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}
