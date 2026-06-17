import '../models/user.dart';
import 'api_service.dart';

class AuthService {
  // Login
  static Future<User> login({
    required String email,
    required String password,
  }) async {
    try {
      final response =
          await ApiService.postRequest(
        '/auth/login',
        {
          'email': email,
          'password': password,
        },
      );

      return User.fromJson(
        response['user'],
      );
    } catch (e) {
      throw Exception(
        'Login failed: $e',
      );
    }
  }

  // Register
  static Future<User> register({
    required String name,
    required String email,
    required String phoneNumber,
    required String password,
    required String userType,
  }) async {
    try {
      final response =
          await ApiService.postRequest(
        '/auth/register',
        {
          'name': name,
          'email': email,
          'phoneNumber': phoneNumber,
          'password': password,
          'userType': userType,
        },
      );

      return User.fromJson(
        response['user'],
      );
    } catch (e) {
      throw Exception(
        'Registration failed: $e',
      );
    }
  }

  // Logout
  static Future<void> logout() async {
    // Clear local storage or token here
  }

  // Check authentication status
  static Future<bool> isLoggedIn() async {
    // Implement token check
    return false;
  }
}