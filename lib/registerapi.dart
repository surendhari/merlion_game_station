import 'dart:convert';

import 'package:http/http.dart' as http;

class RegisterApi {
  static const String baseUrl = "https://www.merliontek.com/demo_gamecenter/api/register";

  static Future<Map<String, dynamic>> registerUser({
    required String fullName,
    required String age,
    required String mobile,
    required String location,
    required String pincode,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(baseUrl),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "fullname": fullName,
          "age": age,
          "mobile_no": mobile,
          "location": location,
          "pincode": pincode,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        // normalize response for Flutter UI
        return {
          "success": data["success"] == true || data["status"] == "ok",
          "message": data["message"] ?? data["msg"] ?? "Unknown response"
        };
      } else {
        return {
          "success": false,
          "message": "Server error: ${response.statusCode}"
        };
      }
    } catch (e) {
      return {"success": false, "message": "Error: $e"};
    }
  }
}
