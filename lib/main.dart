import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart'; // 1. Add this import
import 'core/constants/app_colors.dart';
import 'screens/login_screen.dart';

Future<void> main() async { // 2. Make main async
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize( // 3. Initialize Supabase
    url: 'https://zmgmuteuxhkksqjkkoxc.supabase.co',        // <-- Paste your Project URL here
    anonKey: 'sb_publishable_6TmFw6hs_uZSL8QEEqOMcw_V4MhBCH9', // <-- Paste your Anon Key here
  );

  runApp(const ShareTripApp());
}

class ShareTripApp extends StatelessWidget {
  const ShareTripApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ShareTrip',
      theme: ThemeData(
        fontFamily: 'Inter',
        scaffoldBackgroundColor: AppColors.bgLight,
      ),
      home: const LoginScreen(),
    );
  }
}