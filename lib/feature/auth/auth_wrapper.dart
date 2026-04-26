import 'package:flutter/material.dart';
import 'package:rentit/screen/nav/mainnavigationscreen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rentit/main/rental_home.dart';
import 'package:rentit/feature/auth/signin.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {

  Future<bool> checkLogin() async {
    final prefs = await SharedPreferences.getInstance();

    final token = prefs.getString("token");
    final userId = prefs.getInt("userId");

    debugPrint("TOKEN: $token");
    debugPrint("USER ID: $userId");

    // ✅ BOTH must exist
    return token != null && userId != null;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: checkLogin(),
      builder: (context, snapshot) {

        // 🔄 Loading
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // 🔐 Logged in → Home
        if (snapshot.data == true) {
          return const MainNavigationScreen();
        }

        // ❌ Not logged in → Login screen
        return const SignInScreen();
      },
    );
  }
}