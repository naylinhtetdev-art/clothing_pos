import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/account_status_service.dart';

import 'create_profile_screen.dart';
import 'login_screen.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final AccountStatusService _accountService = AccountStatusService();

  @override
  void initState() {
    super.initState();
    _checkAccount();
  }

  Future<void> _checkAccount() async {
    await Future.delayed(const Duration(seconds: 2));

    if (!mounted) return;

    try {
      // 1. Check Firebase Authentication
      final user = FirebaseAuth.instance.currentUser;

      // 2. Already Logged In
      if (user != null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
        return;
      }

      // 3. Check Account Exists
      final hasAccount = await _accountService.hasAccount();

      if (!mounted) return;

      // 4. Account Exists -> Login Screen
      if (hasAccount) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
      }
      // 5. No Account -> Create Profile
      else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const CreateProfileScreen()),
        );
      }
    } catch (e) {
      debugPrint('Splash Error: $e');

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
