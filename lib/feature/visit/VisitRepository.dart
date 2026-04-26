// visit_repo.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const String baseUrl = "https://rentit-vp5s.onrender.com";

class VisitRepository {
  Future<List> fetchVisits() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token") ?? "";

    final res = await http.get(
      Uri.parse("$baseUrl/visit/my"),
      headers: {"Authorization": "Bearer $token"},
    );

    if (res.statusCode != 200) {
      throw Exception("Failed to fetch visits");
    }

    return jsonDecode(res.body);
  }

  Future<void> cancelVisit(int id) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token") ?? "";

    await http.patch(
      Uri.parse("$baseUrl/visit/$id/cancel"),
      headers: {"Authorization": "Bearer $token"},
    );
  }
}