import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:merlion_game_station/bookingdetails.dart';
import 'package:merlion_game_station/colors.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

class History extends StatefulWidget {
  const History({super.key});

  @override
  State<History> createState() => _HistoryPageState();
}

class BookingModel {
  final int id;
  final String consoleName;
  final String sessionHours;
  final String date;
  final String startTime;
  final String endTime;
  final String statusLabel;
  final String totalCost;
  final String imageUrl;
  final int noOfPlayers;
  final List<dynamic> foodItems; // ✅ Added Food Items

  BookingModel({
    required this.id,
    required this.consoleName,
    required this.sessionHours,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.statusLabel,
    required this.totalCost,
    required this.imageUrl,
    required this.noOfPlayers,
    required this.foodItems,
  });

  factory BookingModel.fromJson(Map<String, dynamic> json) {
    return BookingModel(
      id: json['id'] ?? 0,
      consoleName: json['console_name'] ?? "Unknown",
      sessionHours: json['session_hours'] ?? "00:00",
      date: json['date'] ?? "",
      startTime: json['start_time'] ?? "",
      endTime: json['end_time'] ?? "",
      statusLabel: json['status_label'] ?? "",
      totalCost: json['total_cost']?.toString() ?? "0",
      imageUrl: json['console_icon'] ?? "",
      noOfPlayers: json['no_of_players'] ?? 1,
      foodItems: json['fandb_items'] ?? [], // ✅ Now available
    );
  }
}

class _HistoryPageState extends State<History> {
  late Future<Map<String, List<BookingModel>>> _bookingList;

  @override
  void initState() {
    super.initState();
    _bookingList = fetchBookingHistory();
  }

  Future<Map<String, List<BookingModel>>> fetchBookingHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final mobileNo = prefs.getString("mobile_no");

    if (mobileNo == null || mobileNo.isEmpty) {
      throw Exception("Mobile number not found in local storage");
    }

    final url =
        "https://www.merliontek.com/demo_gamecenter/api/booking-history?mobile_no=$mobileNo";

    final response = await http.get(Uri.parse(url));

    if (response.statusCode == 200) {
      final Map<String, dynamic> jsonData = json.decode(response.body);

      final upcomingList = (jsonData['upcoming'] as List? ?? [])
          .map((e) => BookingModel.fromJson(e))
          .toList();

      final pastList = (jsonData['past'] as List? ?? [])
          .map((e) => BookingModel.fromJson(e))
          .toList();

      return {"upcoming": upcomingList, "past": pastList};
    } else {
      throw ("Failed to load booking history");
    }
  }

  // ✅ 12-Hour Format Converter
  String _formatTo12Hour(String time) {
    try {
      if (time.isEmpty) return "";
      final parsedTime = DateFormat("HH:mm:ss").parse(time);
      return DateFormat("hh:mm a").format(parsedTime);
    } catch (_) {
      try {
        final parsedTime = DateFormat("HH:mm").parse(time);
        return DateFormat("hh:mm a").format(parsedTime);
      } catch (_) {
        return time;
      }
    }
  }

  // ✅ Grand Total Calculator (Console + Food)
  double _calculateGrandTotal(BookingModel booking) {
    double console = double.tryParse(booking.totalCost) ?? 0;
    double foodTotal = 0;

    for (var f in booking.foodItems) {
      double price = double.tryParse(f["price"]?.toString() ?? "0") ?? 0;
      int qty = int.tryParse(f["quantity"]?.toString() ?? "1") ?? 1;
      foodTotal += price * qty;
    }
    return console + foodTotal;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        title: const Text(
          "History",
          style: TextStyle(
              color: AppColors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold),
        ),
        leading: const BackButton(color: AppColors.white),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(5.0),
          child: Container(
            color: Colors.grey.shade400,
            height: .5,
          ),
        ),
      ),
      body: FutureBuilder<Map<String, List<BookingModel>>>(
        future: _bookingList,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(
              child: Text(
                " ${snapshot.error}",
                style: const TextStyle(color: AppColors.white),
              ),
            );
          } else if (!snapshot.hasData) {
            return const Center(
              child: Text(
                "No bookings found",
                style: TextStyle(color: Colors.white),
              ),
            );
          }

          final upcoming = snapshot.data!['upcoming'] ?? [];
          final past = snapshot.data!['past'] ?? [];

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (upcoming.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    "Upcoming Bookings ",
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.white),
                  ),
                ),
              ...upcoming.map((b) => bookingCard(b,
                    const Color.fromARGB(255, 249, 6, 10),
                    amountColor: const Color.fromARGB(255, 255, 64, 43),
                  )),
              if (past.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    "Past Bookings",
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.white),
                  ),
                ),
              ...past.map((b) => bookingCard(b,
                    const Color.fromARGB(255, 49, 255, 8),
                    amountColor: const Color.fromARGB(255, 107, 255, 112),
                  )),
            ],
          );
        },
      ),
    );
  }

  Widget bookingCard(BookingModel booking, Color statusColor,
      {Color? amountColor}) {
    final grandTotal = _calculateGrandTotal(booking); // ✅ Using full total

    return InkWell(
      onTap: () async {
        final prefs = await SharedPreferences.getInstance();
        final mobileNo = prefs.getString("mobile_no") ?? "";
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                BookingDetailsPage(bookingId: booking.id, mobileNo: mobileNo, booking: null,),
          ),
        );
      },
      child: Card(
        color: AppColors.textbox,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(7),
          side: const BorderSide(
            color: AppColors.white,
            width: 0.5,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: booking.imageUrl.isNotEmpty
                    ? Image.network(
                        booking.imageUrl,
                        width: 70,
                        height: 70,
                        fit: BoxFit.cover,
                        errorBuilder: (context, _, __) => 
                          Container(color: Colors.grey.shade800, width: 70, height: 70),
                      )
                    : Container(
                        width: 70,
                        height: 70,
                        color: Colors.grey.shade800,
                        child: const Icon(Icons.videogame_asset,
                            color: Colors.white, size: 20),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(booking.consoleName,
                        style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold)),
                    Text("${booking.sessionHours} Hours session",
                        style:
                            const TextStyle(color: Colors.grey, fontSize: 12)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.calendar_today,
                            size: 14, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text(booking.date,
                            style: const TextStyle(
                                color: Colors.grey, fontSize: 12)),
                      ],
                    ),
                    Row(
                      children: [
                        const Icon(Icons.access_time,
                            size: 14, color: Colors.grey),
                        Text(
                          "${_formatTo12Hour(booking.startTime)} - ${_formatTo12Hour(booking.endTime)}",
                          style: const TextStyle(
                              color: Colors.grey, fontSize: 12),
                        ),
                        const SizedBox(width: 12),
                        const Icon(Icons.person,
                            size: 14, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text("${booking.noOfPlayers}",
                            style: const TextStyle(
                                color: Colors.grey, fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                    decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(15)),
                    child: Text(
                      booking.statusLabel,
                      style: const TextStyle(
                          color: Color.fromARGB(255, 163, 162, 162),
                          fontSize: 13,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    "₹${grandTotal.toStringAsFixed(2)}", // ✅ Full total here
                    style: TextStyle(
                        color: amountColor ??
                            const Color.fromARGB(255, 252, 84, 72),
                        fontWeight: FontWeight.bold,
                        fontSize: 16),
                  ),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }
}
