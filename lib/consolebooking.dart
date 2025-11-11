import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:merlion_game_station/bookingsummary.dart';
import 'package:merlion_game_station/colors.dart';
import 'package:merlion_game_station/console_booking_api.dart';

// ----------------- Console Booking -----------------
class ConsoleBooking extends StatelessWidget {
  final String consoleName;
  final String consoleId;
  const ConsoleBooking({super.key, required this.consoleName, required this.consoleId});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: SafeArea(
        child: ConsoleBookingPage(consoleName: consoleName, consoleId: consoleId),
      ),
    );
  }
}

// ----------------- Console Booking Page -----------------
class ConsoleBookingPage extends StatefulWidget {
  final String consoleName;
  final String consoleId;
  const ConsoleBookingPage({
    super.key,
    required this.consoleName,
    required this.consoleId,
  });

  @override
  State<ConsoleBookingPage> createState() => _ConsoleBookingPageState();
}

class _ConsoleBookingPageState extends State<ConsoleBookingPage> {
  List<BookingDate> dates = [];
  bool isLoading = true;
  int selectedDate = 0;

  List<BookingPlayer> players = [];
  bool isPlayersLoading = true;
  String? selectedPlayer;

  List<BookingDuration> durations = [];
  bool isDurationLoading = true;

  List<BookingStartTime> startTimes = [];
  bool isStartTimeLoading = false;

  String? selectedDuration;
  String? selectedTime;
  String? apiEndTime;
  String? mobileNo;

  bool isFetchingPrice = false;
  double? livePrice;

  @override
  void initState() {
    super.initState();
    _loadBookingDates();
    _loadDurations();
    _loadPlayers();
    _loadMobileNo();
  }

  Future<void> _loadMobileNo() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      mobileNo = prefs.getString("mobile_no") ?? "";
    });
  }

  Future<void> _saveMobileNo(String number) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString("mobile_no", number);
  }

  Future<void> _loadPlayers() async {
    try {
      final fetchedPlayers = await BookingPlayersApi.fetchPlayers(widget.consoleId);
      if (!mounted) return;
      setState(() {
        players = fetchedPlayers;
        isPlayersLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isPlayersLoading = false);
    }
  }

  Future<void> _loadBookingDates() async {
    try {
      final fetchedDates = await BookingDatesApi.fetchBookingDates(widget.consoleId);
      if (!mounted) return;
      setState(() {
        dates = fetchedDates;
        isLoading = false;
      });
      if (dates.isNotEmpty) _loadStartTimes(dates[0].date);
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  Future<void> _loadDurations() async {
    try {
      final fetchedDurations = await BookingDurationApi.fetchBookingDurations();
      if (!mounted) return;
      setState(() {
        durations = fetchedDurations;
        isDurationLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isDurationLoading = false);
    }
  }

  Future<void> _loadStartTimes(String date) async {
    if (!mounted) return;
    setState(() => isStartTimeLoading = true);
    try {
      final fetchedStartTimes = await BookingStartTimeApi.fetchStartTimes(widget.consoleId, date);

      DateTime now = DateTime.now();
      DateTime slotDate;
      try {
        slotDate = DateFormat("dd-MM-yyyy").parse(date);
      } catch (e) {
        try {
          slotDate = DateFormat("yyyy-MM-dd").parse(date);
        } catch (e) {
          slotDate = DateTime(now.year, now.month, now.day);
        }
      }

      bool isBeforeDay = DateTime(slotDate.year, slotDate.month, slotDate.day)
          .isBefore(DateTime(now.year, now.month, now.day));
      bool isSameDay = slotDate.year == now.year &&
          slotDate.month == now.month &&
          slotDate.day == now.day;

      final adjusted = fetchedStartTimes.map((s) {
        bool past = false;
        if (isBeforeDay) {
          past = true;
        } else if (isSameDay) {
          try {
            final parts = s.time.split(":");
            int hour = int.parse(parts[0]);
            int minute = int.parse(parts.length > 1 ? parts[1] : "0");
            final slotDateTime = DateTime(slotDate.year, slotDate.month, slotDate.day, hour, minute);
            if (slotDateTime.isBefore(now) || slotDateTime.isAtSameMomentAs(now)) {
              past = true;
            }
          } catch (e) {
            past = false;
          }
        }
        return s.copyWith(isPast: past);
      }).toList();

      if (!mounted) return;
      setState(() {
        startTimes = adjusted;
        isStartTimeLoading = false;
        selectedTime = null;
        apiEndTime = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isStartTimeLoading = false);
    }
  }

  // ✅ Slot Count Calculation
  int _getSlotCount(String duration) {
    if (duration.contains(":")) {
      final parts = duration.split(":");
      int h = int.tryParse(parts[0]) ?? 0;
      int m = int.tryParse(parts[1]) ?? 0;
      return ((h * 60 + m) / 30).ceil();
    } else if (duration.contains("hour")) {
      int h = int.tryParse(duration.split(" ")[0]) ?? 1;
      return ((h * 60) / 30).ceil();
    } else if (duration.contains("mins")) {
      int m = int.tryParse(duration.split(" ")[0]) ?? 30;
      return (m / 30).ceil();
    }
    return 1;
  }

  // ✅ Session End Time
  String _getSessionEndTime(String startTime, String duration) {
    final parts = startTime.split(":");
    int hour = int.parse(parts[0]);
    int minute = int.parse(parts[1]);

    int durHour = 0;
    int durMinute = 0;

    if (duration.contains(":")) {
      final split = duration.split(":");
      durHour = int.tryParse(split[0]) ?? 0;
      durMinute = int.tryParse(split[1]) ?? 0;
    } else if (duration.contains("hour")) {
      durHour = int.tryParse(duration.split(" ")[0]) ?? 0;
    } else if (duration.contains("mins")) {
      durMinute = int.tryParse(duration.split(" ")[0]) ?? 0;
    }

    int endHour = hour + durHour;
    int endMinute = minute + durMinute;
    if (endMinute >= 60) {
      endHour += endMinute ~/ 60;
      endMinute = endMinute % 60;
    }
    if (endHour >= 24) {
      endHour = endHour % 24;
    }
    String formattedHour = endHour.toString().padLeft(2, '0');
    String formattedMinute = endMinute.toString().padLeft(2, '0');

    return "$formattedHour:$formattedMinute";
  }

  // ✅ Improved Consecutive Slot Validation
  bool _canSelectSlot(int startIndex, int slotCount) {
    if (startIndex + slotCount > startTimes.length) return false;
    for (int i = startIndex; i < startIndex + slotCount; i++) {
      if (startTimes[i].isBooked || startTimes[i].isPast) {
        return false;
      }
    }
    if (startIndex > 0 && startTimes[startIndex - 1].isBooked) {
      return true;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    int slotCount = selectedDuration != null ? _getSlotCount(selectedDuration!) : 1;
    int startIndex =
        selectedTime != null ? startTimes.indexWhere((t) => t.time == selectedTime) : -1;

    return Scaffold(
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Console Booking",
              style: TextStyle(color: AppColors.white, fontWeight: FontWeight.w500, fontSize: 22),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: AppColors.red, borderRadius: BorderRadius.circular(30)),
              child: Text(
                widget.consoleName,
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Divider(color: Colors.white38),
              _stepTitle("1 Select Date"),
              const SizedBox(height: 8),
              if (isLoading)
                const Center(child: CircularProgressIndicator())
              else if (dates.isEmpty)
                const Text("No dates available", style: TextStyle(color: Colors.white))
              else
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: List.generate(dates.length, (index) {
                    final isSelected = index == selectedDate;
                    final dateItem = dates[index];
                   return GestureDetector(
  onTap: () {
    setState(() {
      selectedDate = index;
      // ✅ Reset values
      selectedDuration = null;
      selectedTime = null;
      apiEndTime = null;
      selectedPlayer = null;
    });

    // ✅ Load times for new date
    _loadStartTimes(dateItem.date);
  },
                      child: Container(
                        width: 70,
                        height: 80,
                        decoration: BoxDecoration(
                          color: isSelected ? AppColors.red : AppColors.textbox,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.white, width: 0.5),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(dateItem.label,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                textAlign: TextAlign.center),
                            const SizedBox(height: 4),
                            Text(dateItem.date,
                                style: const TextStyle(color: Colors.white70, fontSize: 11),
                                textAlign: TextAlign.center),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              const SizedBox(height: 20),

              _stepTitle("2 Select Duration"),
              const SizedBox(height: 8),
              if (isDurationLoading)
                const Center(child: CircularProgressIndicator())
              else if (durations.isEmpty)
                const Text("No durations available", style: TextStyle(color: Colors.white))
              else
             Center(
  child: Container(
    width: MediaQuery.of(context).size.width * 0.9,
    decoration: BoxDecoration(
      color: const Color.fromARGB(255, 57, 60, 67),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.white24, width: 1.2),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: selectedDuration,
        isExpanded: true,
        dropdownColor: const Color.fromARGB(255, 57, 60, 67),
        borderRadius: BorderRadius.circular(12),
        menuMaxHeight: 250,
        icon: const Icon(
          Icons.arrow_drop_down_rounded,
          color: Colors.white70,
          size: 28,
        ),
        hint: const Text(
          "Select Duration",
          style: TextStyle(color: Colors.white70, fontSize: 15),
        ),
        selectedItemBuilder: (BuildContext context) {
          return durations.map((d) {
            return Row(
              children: [
                const Icon(Icons.access_time_rounded,
                    color: Colors.white60, size: 20),
                const SizedBox(width: 8),
                Text(
                  d.hours,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                    fontSize: 15,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            );
          }).toList();
        },
        items: durations.map((d) {
          return DropdownMenuItem<String>(
            value: d.hours,
            child: Row(
              children: [
                const Icon(Icons.access_time_rounded,
                    color: Colors.white54, size: 20),
                const SizedBox(width: 8),
                Text(
                  d.hours,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                    fontSize: 15,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          );
        }).toList(),
        onChanged: (value) {
  setState(() {
    selectedDuration = value;
    selectedTime = null;        // ✅ Reset selected time
    apiEndTime = null;          // ✅ Reset end time

    // ✅ Recalculate slot count & refresh UI
    _getSlotCount(selectedDuration!);

    // ✅ If a date is already picked, re-fetch available start times
    if (dates.isNotEmpty) {
      _loadStartTimes(dates[selectedDate].date);
    }
  });
}

      ),
    ),
  ),
)
,
              const SizedBox(height: 20),

              // ✅ Step 3: Start Time
              _stepTitle("3 Select Start Time"),
              const SizedBox(height: 8),
              if (isStartTimeLoading)
                const Center(child: CircularProgressIndicator())
              else if (startTimes.isEmpty)
                const Text("No start times available", style: TextStyle(color: Colors.white))
              else
                Wrap(
                  spacing: 15,
                  runSpacing: 15,
                  children: startTimes.asMap().entries.map((entry) {
                    int index = entry.key;
                    BookingStartTime slot = entry.value;
                    bool isSelected =
                        startIndex != -1 && index >= startIndex && index < startIndex + slotCount;

                   Color slotColor;
if (slot.isBooked) {
  // 🔹 If slot time is in the past, show as grey (already over)
  if (slot.isPast) {
    slotColor = const Color.fromARGB(255, 70, 68, 68); // past booked = grey
  } else {
    slotColor = const Color.fromARGB(182, 206, 9, 12); // future booked = red
  }
} else if (slot.isPast) {
  slotColor = const Color.fromARGB(255, 70, 68, 68); // past available = grey
} else {
  slotColor = isSelected
      ? const Color.fromARGB(182, 206, 9, 12) // selected = red
      : const Color.fromARGB(163, 40, 130, 20); // available = green
}


                  String formattedTime = '';
try {
  final parsedTime = DateFormat('HH:mm').parse(slot.time);
  formattedTime = DateFormat('hh:mm a').format(parsedTime); // ✅ ensures leading zero + AM/PM
} catch (e) {
  formattedTime = slot.time;
}

                    return GestureDetector(
                     onTap: (slot.isBooked || slot.isPast)
    ? null 
                          : () {
                              if (selectedDuration == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: const Text(
                                      "    ⏰ Please select the duration 👉",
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
                                return;
                              }

                              int slotCount = _getSlotCount(selectedDuration!);
                              if (_canSelectSlot(index, slotCount)) {
                                setState(() {
                                  selectedTime = slot.time;
                                  apiEndTime = _getSessionEndTime(
                                      slot.time, selectedDuration ?? "00:30");
                                });
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: const Text(
                                      "🧩 Oops! Not enough continuous slots left ⏳",
                                      style: TextStyle(
                                          fontSize: 14,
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
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10.6, vertical: 5),
                        decoration: BoxDecoration(
                          color: slotColor,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.white, width: 0.5),
                        ),
                        child: RichText(
  text: TextSpan(
    children: [
      TextSpan(
        text: formattedTime.split(' ')[0], // e.g., "09:00"
        style: const TextStyle(
          color: AppColors.white,
          fontWeight: FontWeight.bold,
          fontSize: 15, // main time size
        ),
      ),
      const WidgetSpan(child: SizedBox(width: 2)), // small space
      TextSpan(
        text: formattedTime.split(' ').length > 1 ? formattedTime.split(' ')[1] : '', // "AM"/"PM"
        style: const TextStyle(
          color: Colors.white70,
          fontWeight: FontWeight.w900,
          fontSize: 11, // smaller size for AM/PM
        ),
      ),
    ],
  ),
),

                      ),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 20),

              if (selectedTime != null && selectedDuration != null)
                Center(
                  child: Container(
                    width: 200,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.deepPurple.shade800,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.deepPurple.shade100, width: 0.5),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Session Ends at:",
                          style: TextStyle(
                              color: AppColors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold),
                        ),
                        Text(
                          DateFormat('h:mm a')
                              .format(DateFormat('HH:mm').parse(_getSessionEndTime(
                            selectedTime!,
                            selectedDuration!,
                          ))), // ✅ End time also in 12-hour format
                          style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 20),

              _stepTitle("4 Select Players"),
              const SizedBox(height: 10),
            Center(
  child: Container(
    width: MediaQuery.of(context).size.width * 0.9,
    decoration: BoxDecoration(
      color: const Color.fromARGB(255, 57, 60, 67),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.white24, width: 1.2),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: selectedPlayer,
        isExpanded: true,
        dropdownColor: const Color.fromARGB(255, 57, 60, 67),
        borderRadius: BorderRadius.circular(12),
        menuMaxHeight: 250,
        icon: const Icon(
          Icons.arrow_drop_down_rounded,
          color: Colors.white70,
          size: 28,
        ),
        hint: const Text(
          "Select Players",
          style: TextStyle(color: Colors.white70, fontSize: 15),
        ),
        selectedItemBuilder: (BuildContext context) {
          return players.map((p) {
            final count = p.noOfPlayers;
            final label = "$count ${count == 1 ? "Player" : "Players"}";
            return Row(
              children: [
                const Icon(Icons.person_outline,
                    color: Colors.white60, size: 20),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                    fontSize: 15,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            );
          }).toList();
        },
        items: players.map((p) {
          final count = p.noOfPlayers;
          final label = "$count ${count == 1 ? "Player" : "Players"}";
          return DropdownMenuItem<String>(
            value: count.toString(),
            child: Row(
              children: [
                const Icon(Icons.person_outline,
                    color: Colors.white54, size: 20),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                    fontSize: 15,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          );
        }).toList(),
        onChanged: (value) {
          setState(() => selectedPlayer = value);
        },
      ),
    ),
  ),
)
,
             const SizedBox(height: 30),

              // ✅ Continue Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.red,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () async {
                    if (selectedDuration == null ||
                        selectedTime == null ||
                        selectedPlayer == null ||
                        (mobileNo == null || mobileNo!.trim().isEmpty)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text(
                            "       📝 Please select all the fields ✨",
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
                      return;
                    }

                    final selectedDateItem = dates[selectedDate];
                    await _saveMobileNo(mobileNo!);

                    Map<String, dynamic> summaryData = {
                      "console_id": widget.consoleId,
                      "hours_id":
                          durations.firstWhere((d) => d.hours == selectedDuration).id,
                      "no_of_players": int.parse(selectedPlayer!),
                      "console_name": widget.consoleName,
                      "date": selectedDateItem.date,
                      "start_time": selectedTime,
                      "end_time": apiEndTime ??
                          _getSessionEndTime(selectedTime!, selectedDuration!),
                      "duration": selectedDuration!,
                      "mobile_no": mobileNo!,
                    };

                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            BookingSummaryPage(bookingId: '', summaryData: summaryData),
                      ),
                    );
                  },
                  child: const Text(
                    "Continue",
                    style: TextStyle(
                        color: AppColors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepTitle(String text) {
    final parts = text.split(' ');
    final stepNumber = parts.first;
    final stepText = parts.sublist(1).join(' ');

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: const BoxDecoration(
            color: AppColors.red,
            shape: BoxShape.circle,
          ),
          child: Text(
            stepNumber,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          stepText,
          style:
              const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

} 