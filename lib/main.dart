import 'package:flutter/material.dart';
import 'screens/auth_wrapper.dart';
import 'services/hive_search_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize fast search if enabled
  _initializeFastSearch();
  
  runApp(const RaymaizingApp());
}

void _initializeFastSearch() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final fastSearchEnabled = prefs.getBool('fast_search_enabled') ?? false;
    
    if (!fastSearchEnabled) {
      return; // Fast search disabled, skip initialization
    }
    
    final searchService = HiveSearchService();
    await searchService.initialize();
    
    // Get user's Documents folder
    final homeDir = Platform.environment['USERPROFILE'] ?? 
                    Platform.environment['HOME'] ?? 
                    Directory.current.path;
    
    final documentsPath = '$homeDir\\Documents';
    
    // Start indexing in background (non-blocking)
    searchService.startIndexing(documentsPath);
    
  } catch (e) {
    // Silent fail
  }
}

class RaymaizingApp extends StatelessWidget {
  const RaymaizingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RAYMAIZING - File Manager',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF1E1E1E),
        primaryColor: const Color(0xFF0A84FF),
        cardColor: const Color(0xFF2C2C2E),
        dividerColor: const Color(0xFF38383A),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: Color(0xFFFFFFFF)),
          bodyMedium: TextStyle(color: Color(0xFFFFFFFF)),
          titleLarge: TextStyle(color: Color(0xFFFFFFFF), fontWeight: FontWeight.w600),
          bodySmall: TextStyle(color: Color(0xFF8E8E93)),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF8E8E93)),
      ),
      home: const AuthWrapper(),
      debugShowCheckedModeBanner: false,
    );
  }
}