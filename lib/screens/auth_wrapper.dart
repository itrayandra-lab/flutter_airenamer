import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/login_modal.dart';
import 'home_screen.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _isChecking = true;
  bool _isLoggedIn = false;

  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  Future<void> _checkLoginStatus() async {
    final isLoggedIn = await ApiService.isLoggedIn();
    
    if (mounted) {
      setState(() {
        _isLoggedIn = isLoggedIn;
        _isChecking = false;
      });
    }
  }

  void _handleLoginSuccess() {
    setState(() {
      _isLoggedIn = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      // Show loading screen while checking login status
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            color: Color(0xFF0A84FF),
          ),
        ),
      );
    }

    if (_isLoggedIn) {
      // User is logged in, show home screen
      return const HomeScreen();
    } else {
      // User is not logged in, show login modal
      return Scaffold(
        body: Stack(
          children: [
            // Background (optional - you can add a background image or gradient)
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF1E1E1E),
                    Color(0xFF2C2C2E),
                  ],
                ),
              ),
            ),
            
            // Login modal
            LoginModal(
              onLoginSuccess: _handleLoginSuccess,
            ),
          ],
        ),
      );
    }
  }
}
