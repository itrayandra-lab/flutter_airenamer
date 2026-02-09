import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  // API Base URL - Change this to your backend URL
  static const String baseUrl = 'https://api.raymaizing.com/api';
  
  // Endpoints
  static const String loginEndpoint = '/auth/login';
  static const String registerEndpoint = '/auth/register';
  static const String meEndpoint = '/auth/me';
  static const String logoutEndpoint = '/auth/logout';
  static const String trackUsageEndpoint = '/user/track-usage';
  static const String getUserUsageEndpoint = '/user/usage';
  
  // Storage keys
  static const String tokenKey = 'auth_token';
  static const String userKey = 'user_data';
  
  // Get stored token
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(tokenKey);
  }
  
  // Save token
  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(tokenKey, token);
  }
  
  // Remove token
  static Future<void> removeToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(tokenKey);
    await prefs.remove(userKey);
  }
  
  // Save user data
  static Future<void> saveUserData(Map<String, dynamic> userData) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(userKey, jsonEncode(userData));
  }
  
  // Get user data
  static Future<Map<String, dynamic>?> getUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final userDataString = prefs.getString(userKey);
    if (userDataString != null) {
      return jsonDecode(userDataString);
    }
    return null;
  }
  
  // Check if user is logged in
  static Future<bool> isLoggedIn() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }
  
  // Login
  static Future<Map<String, dynamic>> login(String email, String password) async {
    print('=== LOGIN DEBUG ===');
    print('Attempting login...');
    print('Email: $email');
    print('API URL: $baseUrl$loginEndpoint');
    
    try {
      print('Sending POST request...');
      
      final response = await http.post(
        Uri.parse('$baseUrl$loginEndpoint'),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      );
      
      print('Response Status Code: ${response.statusCode}');
      print('Response Body: ${response.body}');
      
      final data = jsonDecode(response.body);
      print('Parsed Data: $data');
      
      if (response.statusCode == 200 && data['success'] == true) {
        print('Login successful!');
        print('Token: ${data['data']['token']}');
        print('User: ${data['data']['user']}');
        
        // Save token and user data
        await saveToken(data['data']['token']);
        await saveUserData(data['data']['user']);
        
        print('Token and user data saved');
        print('=== LOGIN SUCCESS ===');
        
        return {
          'success': true,
          'message': data['message'],
          'user': data['data']['user'],
        };
      } else {
        print('Login failed!');
        print('Error message: ${data['message']}');
        print('=== LOGIN FAILED ===');
        
        return {
          'success': false,
          'message': data['message'] ?? 'Login failed',
        };
      }
    } catch (e) {
      print('Exception occurred!');
      print('Error: $e');
      print('Error Type: ${e.runtimeType}');
      print('=== LOGIN ERROR ===');
      
      return {
        'success': false,
        'message': 'Connection error: ${e.toString()}',
      };
    }
  }
  
  // Get current user profile
  static Future<Map<String, dynamic>> getProfile() async {
    print('=== GET PROFILE DEBUG ===');
    print('Fetching user profile...');
    
    try {
      final token = await getToken();
      print('Token: ${token != null ? "Found" : "Not found"}');
      
      if (token == null) {
        print('No token found, user not authenticated');
        print('=== PROFILE FAILED ===');
        return {
          'success': false,
          'message': 'Not authenticated',
        };
      }
      
      print('Sending GET request to: $baseUrl$meEndpoint');
      
      final response = await http.get(
        Uri.parse('$baseUrl$meEndpoint'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      
      print('Response Status Code: ${response.statusCode}');
      print('Response Body: ${response.body}');
      
      final data = jsonDecode(response.body);
      
      if (response.statusCode == 200 && data['success'] == true) {
        print('Profile fetched successfully');
        print('User data: ${data['data']['user']}');
        
        await saveUserData(data['data']['user']);
        print('User data saved');
        print('=== PROFILE SUCCESS ===');
        
        return {
          'success': true,
          'user': data['data']['user'],
        };
      } else {
        print('Failed to get profile');
        print('Error: ${data['message']}');
        print('=== PROFILE FAILED ===');
        
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to get profile',
        };
      }
    } catch (e) {
      print('Exception occurred!');
      print('Error: $e');
      print('=== PROFILE ERROR ===');
      
      return {
        'success': false,
        'message': 'Connection error: ${e.toString()}',
      };
    }
  }
  
  // Logout
  static Future<Map<String, dynamic>> logout() async {
    print('=== LOGOUT DEBUG ===');
    print('Logging out...');
    
    try {
      final token = await getToken();
      print('Token: ${token != null ? "Found" : "Not found"}');
      
      if (token != null) {
        print('Sending logout request to API...');
        
        await http.post(
          Uri.parse('$baseUrl$logoutEndpoint'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
        );
        
        print('Logout API call completed');
      }
      
      // Remove local data
      print('Removing local token and user data...');
      await removeToken();
      print('Local data removed');
      print('=== LOGOUT SUCCESS ===');
      
      return {
        'success': true,
        'message': 'Logged out successfully',
      };
    } catch (e) {
      print('Exception during logout: $e');
      
      // Still remove local data even if API call fails
      print('Removing local data anyway...');
      await removeToken();
      print('=== LOGOUT SUCCESS (with error) ===');
      
      return {
        'success': true,
        'message': 'Logged out successfully',
      };
    }
  }
  
  // Get user usage/quota information
  static Future<Map<String, dynamic>> getUserUsage() async {
    print('=== GET USER USAGE DEBUG ===');
    print('Fetching user usage data...');
    
    try {
      final token = await getToken();
      print('Token: ${token != null ? "Found" : "Not found"}');
      
      if (token == null) {
        print('No token found');
        print('=== USAGE FAILED ===');
        return {
          'success': false,
          'message': 'Not authenticated',
        };
      }
      
      print('Sending GET request to: $baseUrl$getUserUsageEndpoint');
      
      final response = await http.get(
        Uri.parse('$baseUrl$getUserUsageEndpoint'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      
      print('Response Status Code: ${response.statusCode}');
      print('Response Body: ${response.body}');
      
      final data = jsonDecode(response.body);
      
      if (response.statusCode == 200 && data['success'] == true) {
        print('Usage data fetched successfully');
        print('Usage: ${data['data']}');
        print('=== USAGE SUCCESS ===');
        
        return {
          'success': true,
          'data': data['data'],
        };
      } else {
        print('Failed to get usage data');
        print('Error: ${data['message']}');
        print('=== USAGE FAILED ===');
        
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to get usage data',
        };
      }
    } catch (e) {
      print('Exception occurred!');
      print('Error: $e');
      print('=== USAGE ERROR ===');
      
      return {
        'success': false,
        'message': 'Connection error: ${e.toString()}',
      };
    }
  }
  
  // Check if user has enough quota
  static Future<Map<String, dynamic>> checkQuota(int filesToProcess) async {
    print('=== CHECK QUOTA DEBUG ===');
    print('Checking quota for $filesToProcess files...');
    
    try {
      final usageResult = await getUserUsage();
      
      if (!usageResult['success']) {
        print('Failed to get usage data');
        print('=== QUOTA CHECK FAILED ===');
        return usageResult;
      }
      
      final usage = usageResult['data']['usage'];
      final remainingFiles = usage['remainingFiles'] ?? 0;
      final monthlyLimit = usage['monthlyLimit'] ?? 0;
      final filesProcessed = usage['filesProcessedThisMonth'] ?? 0;
      
      print('Monthly Limit: $monthlyLimit');
      print('Files Processed: $filesProcessed');
      print('Remaining Files: $remainingFiles');
      print('Files to Process: $filesToProcess');
      
      if (filesToProcess > remainingFiles) {
        print('Quota exceeded!');
        print('=== QUOTA EXCEEDED ===');
        
        return {
          'success': false,
          'message': 'Insufficient quota. You need $filesToProcess files but only have $remainingFiles remaining.',
          'data': {
            'files_requested': filesToProcess,
            'remaining_files': remainingFiles,
            'monthly_limit': monthlyLimit,
            'files_processed': filesProcessed,
            'quota_exceeded': true,
          },
        };
      } else {
        print('Quota available!');
        print('=== QUOTA OK ===');
        
        return {
          'success': true,
          'message': 'Quota available. Processing $filesToProcess files.',
          'data': {
            'files_requested': filesToProcess,
            'remaining_files': remainingFiles,
            'monthly_limit': monthlyLimit,
            'files_processed': filesProcessed,
            'quota_exceeded': false,
          },
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Quota check error: ${e.toString()}',
      };
    }
  }
  
  // Track file processing usage
  static Future<Map<String, dynamic>> trackUsage(int filesProcessed, Map<String, dynamic>? metadata) async {
    print('=== TRACK USAGE DEBUG ===');
    print('Tracking usage for $filesProcessed files...');
    
    try {
      final token = await getToken();
      print('Token: ${token != null ? "Found" : "Not found"}');
      
      if (token == null) {
        print('No token found');
        print('=== TRACK USAGE FAILED ===');
        return {
          'success': false,
          'message': 'Not authenticated',
        };
      }
      
      final usageData = {
        'files_processed': filesProcessed,
        'processing_date': DateTime.now().toIso8601String(),
        'metadata': metadata ?? {},
      };
      
      print('Usage data: $usageData');
      print('Sending POST request to: $baseUrl$trackUsageEndpoint');
      
      final response = await http.post(
        Uri.parse('$baseUrl$trackUsageEndpoint'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(usageData),
      );
      
      print('Response Status Code: ${response.statusCode}');
      print('Response Body: ${response.body}');
      
      final data = jsonDecode(response.body);
      
      if (response.statusCode == 200 && data['success'] == true) {
        print('Usage tracked successfully!');
        print('Response data: ${data['data']}');
        print('=== TRACK USAGE SUCCESS ===');
        
        return {
          'success': true,
          'message': data['message'] ?? 'Usage tracked successfully',
          'data': data['data'],
        };
      } else {
        print('Failed to track usage');
        print('Error: ${data['message']}');
        print('=== TRACK USAGE FAILED ===');
        
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to track usage',
        };
      }
    } catch (e) {
      print('Exception occurred!');
      print('Error: $e');
      print('=== TRACK USAGE ERROR ===');
      
      return {
        'success': false,
        'message': 'Usage tracking error: ${e.toString()}',
      };
    }
  }
}
