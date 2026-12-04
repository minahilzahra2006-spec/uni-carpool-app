import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://owmzggmbrjvauzkobqnf.supabase.co',
    anonKey: 'sb_publishable_yXfMXET8BDJ0ge1t2kKSWA_9smCGxo4',
  );

  runApp(const ProviderScope(child: UniCarpoolApp()));
}

class UniCarpoolApp extends StatelessWidget {
  const UniCarpoolApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Uni Carpool',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E)),
        useMaterial3: true,
      ),
      home: const SplashScreen(),
    );
  }
}