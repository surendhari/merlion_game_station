import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:merlion_game_station/bookingdetails.dart';
import 'package:merlion_game_station/colors.dart';
import 'package:merlion_game_station/consolebooking.dart';
import 'package:merlion_game_station/history.dart';
import 'package:merlion_game_station/profile.dart';
import 'package:merlion_game_station/ps4consoles.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart'; // ✅ for time formatting

class ConsolePage extends StatefulWidget {
  const ConsolePage({super.key});

  @override
  State<ConsolePage> createState() => _ConsolePageState();
}

class _ConsolePageState extends State<ConsolePage> {
  String? selectedConsole;
  String _userName = "Guest";
  String _profileImage = "";
  List consoles = [];
  List myBookings = [];

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _fetchConsoles();
    _fetchMyBookings();
  }

  Future<void> _loadUserData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _userName = prefs.getString("fullname") ?? "Guest";
      _profileImage = prefs.getString("profile_image") ?? "";
    });
  }

  Future<void> _fetchConsoles() async {
    try {
      final response = await http
          .get(Uri.parse("https://www.merliontek.com/demo_gamecenter/api/consoles"));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final rawConsoles = (data["data"] ?? []) as List;
        final filteredConsoles = rawConsoles.where((c) {
          final idStr = c["id"]?.toString() ?? "";
          final status = c["status"];
          return idStr.isNotEmpty && status == 1;
        }).toList();

        setState(() {
          consoles = filteredConsoles;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Failed to load consoles")));
      }
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  Future<void> _fetchMyBookings() async {
    final prefs = await SharedPreferences.getInstance();
    final mobileNo = prefs.getString("mobile_no") ?? "";
    debugPrint("Mobile No from prefs: $mobileNo");

    if (mobileNo.isEmpty) {
      debugPrint("Mobile number not found in SharedPreferences.");
      return;
    }

    try {
      final response = await http.get(Uri.parse(
          "https://www.merliontek.com/demo_gamecenter/api/my-bookings?mobile_no=$mobileNo"));

      debugPrint("My Bookings API Response: ${response.body}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final bookingsList =
            data["data"] != null ? List.from(data["data"]) : [];
        setState(() {
          myBookings = bookingsList;
        });
        debugPrint("Fetched ${myBookings.length} bookings");
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error fetching bookings: $e")));
    }
  }

  // ✅ Convert 24-hour format to 12-hour format (AM/PM)
  String formatTime(String time24) {
    if (time24.isEmpty) return "";
    try {
      final parsedTime = DateFormat("HH:mm").parse(time24);
      return DateFormat("h:mm a").format(parsedTime); // Example: 13:00 → 1:00 PM
    } catch (e) {
      return time24; // return original if parsing fails
    }
  }

  String _getBookingDateLabel(String date) {
    final now = DateTime.now();
    final bookingDate = DateTime.tryParse(date);
    if (bookingDate == null) return date;

    final today = DateTime(now.year, now.month, now.day);
    final bookDay =
        DateTime(bookingDate.year, bookingDate.month, bookingDate.day);
    if (bookDay == today) return "Today";
    if (bookDay == today.subtract(const Duration(days: 1))) return "Yesterday";
    return "${_monthName(bookDay.month.toString().padLeft(2, '0'))} ${bookDay.day}";
  }

  String _monthName(String monthNum) {
    switch (monthNum) {
      case "01":
        return "Jan";
      case "02":
        return "Feb";
      case "03":
        return "Mar";
      case "04":
        return "Apr";
      case "05":
        return "May";
      case "06":
        return "Jun";
      case "07":
        return "Jul";
      case "08":
        return "Aug";
      case "09":
        return "Sep";
      case "10":
        return "Oct";
      case "11":
        return "Nov";
      case "12":
        return "Dec";
      default:
        return "";
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              PreferredSize(
                preferredSize: const Size.fromHeight(100),
                child: Container(
                  color: AppColors.primary,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) => ProfilePage()),
                              ).then((_) {
                                _loadUserData();
                                _fetchMyBookings();
                              });
                            },
                            child: CircleAvatar(
                              radius: 20,
                              backgroundColor: Colors.blue,
                              backgroundImage: _profileImage.isNotEmpty
                                  ? NetworkImage(_profileImage)
                                  : null,
                              child: _profileImage.isEmpty
                                  ? const Icon(Icons.person, color: Colors.white)
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Hello, $_userName',
                                  style: const TextStyle(
                                      color: AppColors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold)),
                              const Text('Welcome to Merlion Game Station',
                                  style: TextStyle(
                                      color: Colors.white60, fontSize: 10)),
                            ],
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.logout_rounded, color: Colors.white),
                        onPressed: () async {
                          bool? confirmLogout = await showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              backgroundColor: AppColors.primary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              title: const Text(
                                "Logout",
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold),
                              ),
                              content: const Text(
                                "Are you sure you want to logout?",
                                style: TextStyle(color: Colors.white70),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context, false),
                                  child: const Text(
                                    "Cancel",
                                    style: TextStyle(
                                        color: AppColors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text(
                                    "Logout",
                                    style: TextStyle(
                                        color: Colors.red,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          );

                          if (confirmLogout == true) {
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setBool("isLoggedIn", false);
                            if (!mounted) return;
                            Navigator.pushNamedAndRemoveUntil(
                              context,
                              "/",
                              (route) => false,
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text(
                                  "👋 You’re Free! Logged Out🚪 ",
                                  style: TextStyle(
                                      fontSize: 16,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600),
                                ),
                                backgroundColor:
                                    const Color.fromARGB(230, 175, 70, 70),
                                behavior: SnackBarBehavior.floating,
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 30, vertical: 20),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                  side: const BorderSide(
                                      color: Colors.white24, width: 1),
                                ),
                                elevation: 6,
                                duration: const Duration(seconds: 3),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(color: Colors.white38),
              const Padding(
                padding: EdgeInsets.only(left: 30),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Text("Choose Your Console",
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold)),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 0),
                child: GridView.builder(
                  itemCount: consoles.length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3, crossAxisSpacing: 20, mainAxisSpacing: 0),
                  itemBuilder: (context, index) {
                    final consoleItem = consoles[index];
                    return _ConsoleItem(
                      title: consoleItem["console_name"],
                      imagePath: consoleItem["console_icon"] ??
                          "assets/images/default_console_image.png",
                      onSelected: (title) {
                        setState(() => selectedConsole = title);
                        if (consoleItem["id"].toString() == "ps4") {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const ps4()),
                          ).then((_) {
                            _fetchMyBookings();
                          });
                        } else {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ConsoleBookingPage(
                                consoleName: consoleItem["console_name"],
                                consoleId: consoleItem["id"].toString(),
                              ),
                            ),
                          ).then((_) {
                            _fetchMyBookings();
                          });
                        }
                      },
                    );
                  },
                ),
              ),
              const Divider(color: Colors.white38),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 25),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "My Bookings",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const History()),
                        ).then((_) {
                          _fetchMyBookings();
                        });
                      },
                      child: const Text(
                        "View All",
                        style: TextStyle(
                            color: Color.fromARGB(255, 249, 23, 26), fontSize: 15),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                height: 350,
                child: myBookings.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text("No bookings found",
                            style: TextStyle(color: Colors.white70)),
                      )
                    : Padding(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
                        child: ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: myBookings.length,
                          itemBuilder: (context, index) {
                            final booking = myBookings[index];
                            final consoleName = booking["console_name"] ?? "-";
                            final date = booking["date"] ?? "";
                            final startTime = formatTime(booking["start_time"] ?? "");
                            final endTime = formatTime(booking["end_time"] ?? "");
                            final duration = booking["hours"] ?? "";
                            final dateLabel = _getBookingDateLabel(date);

                            return GestureDetector(
                              onTap: () async {
                                final prefs =
                                    await SharedPreferences.getInstance();
                                final mobileNo =
                                    prefs.getString("mobile_no") ?? '';
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => BookingDetailsPage(
                                      booking: booking,
                                      bookingId: booking['id'],
                                      mobileNo: mobileNo,
                                    ),
                                  ),
                                ).then((_) {
                                  _fetchMyBookings();
                                });
                              },
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.textbox,
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                      color: Colors.white, width: 0.5),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 25,
                                      backgroundImage: booking['console_icon'] !=
                                                  null &&
                                              booking['console_icon'].isNotEmpty
                                          ? NetworkImage(booking['console_icon'])
                                          : null,
                                      backgroundColor: Colors.transparent,
                                      child: booking['console_icon'] == null ||
                                              booking['console_icon'].isEmpty
                                          ? const Icon(Icons.videogame_asset,
                                              color: Colors.white, size: 30)
                                          : null,
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(consoleName,
                                              style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16)),
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              const Icon(
                                                  Icons.access_time_rounded,
                                                  color: Colors.white54,
                                                  size: 15),
                                             // const SizedBox(width: 2),
                                              Text(
                                                  '$startTime - ${endTime.isNotEmpty ? endTime : "--"}',
                                                  style: const TextStyle(
                                                      color: Colors.white60,
                                                      fontSize: 13)),
                                              const SizedBox(width: 4),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 2),
                                                decoration: BoxDecoration(
                                                    color: Colors.red[800],
                                                    borderRadius:
                                                        BorderRadius.circular(8)),
                                                child: Text(duration,
                                                    style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 12)),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      children: [
                                        Text(dateLabel,
                                            style: const TextStyle(
                                                color: Colors.white54,
                                                fontSize: 12)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConsoleItem extends StatelessWidget {
  final String title;
  final String imagePath;
  final Function(String) onSelected;

  const _ConsoleItem(
      {required this.title, required this.imagePath, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onSelected(title),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
                shape: BoxShape.circle, color: Colors.black26),
            child: Center(
              child: Image.network(imagePath,
                  height: 56, width: 56, fit: BoxFit.contain),
            ),
          ),
          const SizedBox(height: 6),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
