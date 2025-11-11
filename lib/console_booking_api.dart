import 'dart:convert';
import 'package:http/http.dart' as http;

// ----------------- Booking Date -----------------
class BookingDate {
  final String label;
  final String date;

  BookingDate({required this.label, required this.date});

  factory BookingDate.fromJson(Map<String, dynamic> json) {
    return BookingDate(
      label: json['label'] ?? "",
      date: json['date'] ?? "",
    );
  }
}

class BookingDatesApi {
  static const String baseUrl =
      "https://www.merliontek.com/demo_gamecenter/api/bookingdates";

  static Future<List<BookingDate>> fetchBookingDates(
      String consoleId) async {
    try {
      // Attach consoleId as query param
      final response = await http.get(
        Uri.parse("$baseUrl?console_id=$consoleId"),
      );

      print("🔹 API Status: ${response.statusCode}");
      print("🔹 API Response: ${response.body}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data is List) {
          return data.map((e) => BookingDate.fromJson(e)).toList();
        } else {
          throw Exception("Unexpected response format: $data");
        }
      } else {
        throw Exception("Failed to load booking dates: ${response.statusCode}");
      }
    } catch (e) {
      throw Exception("Error fetching booking dates: $e");
    }
  }
}

// ----------------- Booking Duration Model -----------------
class BookingDuration {
  final int id;
  final String hours;

  BookingDuration({required this.id, required this.hours});

  factory BookingDuration.fromJson(Map<String, dynamic> json) {
    return BookingDuration(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? "0") ?? 0,
      hours: json['hours']?.toString() ?? "",
    );
  }
}

class BookingDurationApi {
  static const String baseUrl = "https://www.merliontek.com/demo_gamecenter/api/bookingduration";

  static Future<List<BookingDuration>> fetchBookingDurations() async {
    try {
      final response = await http.get(Uri.parse(baseUrl));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data["success"] == true && data["data"] is List) {
          return (data["data"] as List)
              .map((e) => BookingDuration.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
      }
      return [];
    } catch (e) {
      throw Exception("Error fetching durations: $e");
    }
  }
}


// ----------------- Booking Start Time -----------------
class BookingStartTime {
  final String time;
  final bool isBooked;
  final bool isPast; // NEW: indicates this slot is in the past (non-selectable)

  BookingStartTime({required this.time, required this.isBooked, this.isPast = false});

  factory BookingStartTime.fromJson(Map<String, dynamic> json) {
    bool booked = false;
    dynamic statusField = json['status'] ?? json['is_booked'] ?? json['booked'] ?? json['available'];
    if (statusField != null) {
      if (statusField is int) booked = statusField == 1;
      if (statusField is String) {
        booked = statusField == '1' ||
            statusField.toLowerCase() == 'true' ||
            statusField.toLowerCase() == 'booked';
      }
      if (statusField is bool) booked = statusField;
    }
    return BookingStartTime(
      time: json['time']?.toString() ?? "",
      isBooked: booked,
      isPast: false,
    );
  }

  BookingStartTime copyWith({String? time, bool? isBooked, bool? isPast}) {
    return BookingStartTime(
      time: time ?? this.time,
      isBooked: isBooked ?? this.isBooked,
      isPast: isPast ?? this.isPast,
    );
  }
}

class BookingStartTimeApi {
  static const String baseUrl = "https://www.merliontek.com/demo_gamecenter/api/bookingstart-times";

  static Future<List<BookingStartTime>> fetchStartTimes(String consoleId, String date) async {
    try {
      final url = "$baseUrl?date=$date&console_id=$consoleId";
      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200) return [];
      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded["success"] != true) return [];
      List slots = [];
      if (decoded.containsKey('consoles')) {
        final consoles = decoded['consoles'] as List;
        final foundConsole = consoles.cast<Map>().firstWhere(
          (c) => c['console_id'].toString() == consoleId,
          orElse: () => {},
        );
        if (foundConsole['slots'] is List) {
          slots = foundConsole['slots'];
        }
      } else if (decoded.containsKey('data')) {
        slots = decoded['data'] as List;
      } else if (decoded.containsKey('slots')) {
        slots = decoded['slots'] as List;
      }
      return slots.map<BookingStartTime>((e) => BookingStartTime.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (e) {
      throw Exception("Error fetching start times: $e");
    }
  }
}

// ----------------- Session Time API -----------------
class SessionTimeApi {
  static const String baseUrl = "https://www.merliontek.com/demo_gamecenter/api/session-time";

  static Future<String?> fetchSessionEndTime(int durationId, String startTime) async {
    try {
      final url = "$baseUrl?duration_id=$durationId&start_time=$startTime";
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data["success"] == true) {
          return data["end_time"]?.toString();
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }
}

// ----------------- Booking Players -----------------
class BookingPlayer {
  final int noOfPlayers;
  BookingPlayer({required this.noOfPlayers});
  factory BookingPlayer.fromJson(Map<String, dynamic> json) {
    return BookingPlayer(
      noOfPlayers: json['no_of_players'] is int
          ? json['no_of_players']
          : int.tryParse(json['no_of_players']?.toString() ?? "0") ?? 0,
    );
  }
}

class BookingPlayersApi {
  static const String baseUrl = "https://www.merliontek.com/demo_gamecenter/api/bookingplayers";
  static Future<List<BookingPlayer>> fetchPlayers(String consoleId) async {
    try {
      final url = "$baseUrl?console_id=$consoleId";
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data["success"] == true && data["data"] is List) {
          final consoles = data["data"] as List;
          final selectedConsole = consoles.cast<Map>().firstWhere(
            (c) => c["id"].toString() == consoleId,
            orElse: () => {},
          );
          if (selectedConsole.isNotEmpty && selectedConsole["players"] is List) {
            return (selectedConsole["players"] as List)
                .map((e) => BookingPlayer.fromJson(Map<String, dynamic>.from(e)))
                .toList();
          }
        }
      }
      return [];
    } catch (e) {
      throw Exception("Error fetching players: $e");
    }
  }
}


// ----------------- Booking Submit API -----------------
class BookingSubmitApi {
  static const String baseUrl = "https://www.merliontek.com/demo_gamecenter/api/booking-submit";
  static Future<Map<String, dynamic>> submitBooking({
    required String consoleId,
    required String consoleName,
    required String date,
    required String startTime,
    required String endTime,
    required String duration,
    required String mobileNo,
    required String players,
  }) async {
    try {
      final body = {
        "console_id": consoleId,
        "console_name": consoleName,
        "date": date,
        "start_time": startTime,
        "end_time": endTime,
        "duration": duration,
        "mobile_no": mobileNo,
        "players": players,
      };
      final response = await http.post(
        Uri.parse(baseUrl),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {"success": data["success"] ?? false, "data": data};
      } else {
        return {"success": false, "error": response.body};
      }
    } catch (e) {
      return {"success": false, "error": e.toString()};
    }
  }
}
