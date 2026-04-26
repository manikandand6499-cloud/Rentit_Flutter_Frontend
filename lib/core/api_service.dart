import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  static const String baseUrl = "https://rentit-vp5s.onrender.com";

  static const Map<String, String> _headers = {
    "Content-Type": "application/json",
    "ngrok-skip-browser-warning": "true",
  };

  /// SEND OTP
  static Future<void> sendOtp(String mobile) async {
    final response = await http.post(
      Uri.parse("$baseUrl/auth/send-otp"),
      headers: _headers,
      body: jsonEncode({"mobile": mobile}),
    );

    print("SEND OTP STATUS: ${response.statusCode}");
    print("SEND OTP BODY: ${response.body}");

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception("Failed to send OTP");
    }
  }

  /// VERIFY OTP (🔥 FIXED)
  static Future<Map<String, dynamic>> verifyOtp(
    String mobile,
    String otp,
  ) async {
    final response = await http.post(
      Uri.parse("$baseUrl/auth/verify-otp"),
      headers: _headers,
      body: jsonEncode({
        "mobile": mobile,
        "otp": otp,
      }),
    );

    print("VERIFY OTP STATUS: ${response.statusCode}");
    print("VERIFY OTP BODY: ${response.body}");

    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = jsonDecode(response.body);

      // ✅ SAFE CHECK
      if (data["token"] == null || data["user"] == null) {
        throw Exception("Invalid response format");
      }

      return data; // ✅ RETURN FULL JSON
    } else {
      throw Exception("OTP verification failed");
    }
  }
}