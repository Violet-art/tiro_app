import 'dart:convert';

// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;

import '../utils/constants.dart';

class ApiService {
  static const String baseUrl =
      AppConstants.baseUrl;

  static Future<dynamic> getRequest(
    String endpoint,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl$endpoint'),
        headers: {
          'Content-Type':
              'application/json',
        },
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception(
        'GET request failed: $e',
      );
    }
  }

  static Future<dynamic> postRequest(
    String endpoint,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl$endpoint'),
        headers: {
          'Content-Type':
              'application/json',
        },
        body: jsonEncode(body),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception(
        'POST request failed: $e',
      );
    }
  }

  static Future<dynamic> putRequest(
    String endpoint,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl$endpoint'),
        headers: {
          'Content-Type':
              'application/json',
        },
        body: jsonEncode(body),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception(
        'PUT request failed: $e',
      );
    }
  }

  static Future<dynamic> deleteRequest(
    String endpoint,
  ) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl$endpoint'),
        headers: {
          'Content-Type':
              'application/json',
        },
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception(
        'DELETE request failed: $e',
      );
    }
  }

  static dynamic _handleResponse(
    http.Response response,
  ) {
    switch (response.statusCode) {
      case 200:
      case 201:
        return jsonDecode(response.body);

      case 400:
        throw Exception(
          'Bad Request',
        );

      case 401:
        throw Exception(
          'Unauthorized',
        );

      case 404:
        throw Exception(
          'Not Found',
        );

      case 500:
        throw Exception(
          'Server Error',
        );

      default:
        throw Exception(
          'Unexpected error: '
          '${response.statusCode}',
        );
    }
  }
}