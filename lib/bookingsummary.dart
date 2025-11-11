import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'dart:ui'; // for BackdropFilter blur
import 'package:merlion_game_station/console.dart';
import 'package:merlion_game_station/foodpage.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:merlion_game_station/colors.dart';

class BookingSummaryPage extends StatefulWidget {
  final String bookingId;
  final Map<String, dynamic> summaryData;

  const BookingSummaryPage({
    super.key,
    required this.bookingId,
    required this.summaryData,
  });

  @override
  State<BookingSummaryPage> createState() => _BookingSummaryPageState();
}

class _BookingSummaryPageState extends State<BookingSummaryPage> {
  bool agreed = false;
  late Razorpay _razorpay;
  late Map<String, dynamic> summaryData;
  String consoleIconUrl = "";
  double _finalPrice = 0.0;
  bool _loadingPrice = true;

  List<Map<String, dynamic>> selectedFoodItems = [];
  double selectedFoodTotal = 0.0;

  /// TEST MODE: Popup uses test key. Keep true for testing.
  final bool testMode = true;
  static const String RAZORPAY_KEY_ID_TEST = "rzp_test_RWnQuPulRnk7Sy";

  // prevent multiple taps
  bool _payInProgress = false;

  @override
  void initState() {
    super.initState();
    summaryData = widget.summaryData;
    consoleIconUrl = summaryData["console_icon"] ?? "";

    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);

    _fetchPriceFromApi();
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _fetchPriceFromApi() async {
    try {
      const url = "https://www.merliontek.com/demo_gamecenter/api/get-price";
      final body = {
        "console_id": summaryData["console_id"].toString(),
        "hours_id": summaryData["hours_id"].toString(),
        "no_of_players": summaryData["no_of_players"].toString(),
      };

      final response = await http.post(
        Uri.parse(url),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data["success"] == true && data["price"] != null) {
          setState(() {
            _finalPrice = double.tryParse(data["price"].toString()) ?? 0.0;
            _loadingPrice = false;
          });
        } else {
          setState(() => _loadingPrice = false);
          Fluttertoast.showToast(
              msg: "Failed to fetch valid price",
              backgroundColor: Colors.orange);
        }
      } else {
        setState(() => _loadingPrice = false);
        Fluttertoast.showToast(
            msg: "Failed to fetch price", backgroundColor: Colors.orange);
      }
    } catch (e) {
      setState(() => _loadingPrice = false);
      Fluttertoast.showToast(
          msg: "Error fetching price: $e", backgroundColor: Colors.redAccent);
    }
  }

  String convertDateToMysqlFormat(String date) {
    try {
      final parts = date.split('-');
      if (parts.length == 3) {
        return "${parts[2]}-${parts[1]}-${parts[0]}";
      }
    } catch (_) {}
    return date;
  }

  String calculateEndTime(String startTime, String duration) {
    try {
      final startParts = startTime.split(":");
      final durationParts = duration.split(":");
      int startHour = int.parse(startParts[0]);
      int startMinute = int.parse(startParts[1]);
      int durHour = int.parse(durationParts[0]);
      int durMinute = int.parse(durationParts[1]);
      int endMinute = startMinute + durMinute;
      int endHour = startHour + durHour + (endMinute ~/ 60);
      endMinute = endMinute % 60;
      endHour = endHour % 24;
      return "${endHour.toString().padLeft(2, '0')}:${endMinute.toString().padLeft(2, '0')}";
    } catch (_) {
      return "00:00";
    }
  }

  String formatTo12Hour(String time) {
    try {
      final parsed = DateFormat("HH:mm").parse(time);
      return DateFormat("hh:mm a").format(parsed);
    } catch (_) {
      return time;
    }
  }

  double get combinedTotal {
    final total = (_finalPrice.isNaN ? 0.0 : _finalPrice) +
        (selectedFoodTotal.isNaN ? 0.0 : selectedFoodTotal);
    return total;
  }

  /// Flow:
  /// 1) Create order on server → this books the slot.
  /// 2) Open Razorpay (TEST key if testMode).
  /// 3) On success → DON'T call API again (avoids "already booked"); just navigate to ConsolePage.
  Future<void> _createOrderAndPay() async {
    if (_payInProgress) return;
    setState(() => _payInProgress = true);

    const createOrderUrl =
        "https://www.merliontek.com/demo_gamecenter/api/create-order";

    try {
      final fandbList = selectedFoodItems.map((f) {
        final int qty = (f["quantity"] ?? 0) as int;
        return {
          "food_id": f["id"],
          "name": f["name"],
          "price": f["price"],
          "quantity": qty,
          "subtotal": (f["price"] ?? 0) * qty,
        };
      }).toList();

      final bookingData = {
        "console_id": summaryData["console_id"],
        "hours_id": summaryData["hours_id"],
        "date": convertDateToMysqlFormat(summaryData["date"] ?? ""),
        "start_time": summaryData["start_time"] ?? "00:00",
        "end_time": calculateEndTime(
          summaryData["start_time"] ?? "00:00",
          summaryData["duration"] ?? "00:30",
        ),
        "players": summaryData["no_of_players"] ?? 1,
        "player_informations": [],
        "fandb_informations": fandbList,
        "duration": summaryData["duration"] ?? "00:30",
        "total_cost": combinedTotal.toInt(),
        "payment_type": 2,
        "filter_mobile_no": summaryData["mobile_no"] ?? "0000000000",
        "filter_name": summaryData["name"] ?? "Guest",
        // No reference yet; we will just navigate on success (no second API call)
        "reference_id": null,
      };

      // 1) Book slot by creating order
      final response = await http.post(
        Uri.parse(createOrderUrl),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "amount": combinedTotal.toInt(),
          "booking_data": bookingData,
        }),
      );

      final data = jsonDecode(response.body);

      if (data["status"] == true && data["data"] != null) {
        final orderId = (data["data"]["order_id"] ?? "").toString();

        // Parse amount from server (string or number)
        final rawAmount = data["data"]["amount"];
        double amount = 0.0;
        if (rawAmount is String) {
          amount = double.tryParse(rawAmount) ?? 0.0;
        } else if (rawAmount is num) {
          amount = rawAmount.toDouble();
        }

        // Use test key in test mode, else server key if provided
        final serverKey = (data["data"]["key"] ?? "").toString();
        final key = testMode
            ? RAZORPAY_KEY_ID_TEST
            : (serverKey.isNotEmpty ? serverKey : RAZORPAY_KEY_ID_TEST);

        if (orderId.isEmpty || amount <= 0) {
          Fluttertoast.showToast(
            msg: "Invalid order details from server",
            backgroundColor: Colors.redAccent,
          );
          setState(() => _payInProgress = false);
          return;
        }

        // 2) Open Razorpay popup
        _openCheckout(amount, "Game Booking Payment", key, orderId);
      } else {
        // If slot already booked, backend will say here, BEFORE we pay
        Fluttertoast.showToast(
          msg: data["message"]?.toString() ?? "Order creation failed",
          backgroundColor: Colors.redAccent,
        );
        setState(() => _payInProgress = false);
      }
    } catch (e) {
      Fluttertoast.showToast(
        msg: "Error creating order: $e",
        backgroundColor: Colors.redAccent,
      );
      setState(() => _payInProgress = false);
    }
  }

  // Razorpay callbacks
  void _handlePaymentSuccess(PaymentSuccessResponse response) async {
    // 3) Payment success → do not hit API again (prevents "already booked").
    Fluttertoast.showToast(
      msg: "Booking Successful!",
      backgroundColor: Colors.green,
    );
    if (!mounted) return;
    setState(() => _payInProgress = false);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => ConsolePage()),
    );
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    Fluttertoast.showToast(
      msg: "Payment Failed: ${response.message}",
      backgroundColor: Colors.red,
    );
    setState(() => _payInProgress = false);
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    Fluttertoast.showToast(
      msg: "Wallet Selected: ${response.walletName}",
      backgroundColor: Colors.orange,
    );
    // keep in-progress until they come back or close
  }

  void _openCheckout(
    double amount,
    String description,
    String key,
    String orderId,
  ) {
    final useKey = (key.isNotEmpty) ? key : RAZORPAY_KEY_ID_TEST;

    // When order_id is passed, Razorpay uses server amount (in paise).
    // Still pass integer to avoid SDK complaints.
    var options = {
      'key': useKey,
      'amount': amount.toInt(),
      'name': 'Merlion Game Station',
      'description': description,
      'order_id': orderId,
      'timeout': 180,
      'method': {
        'upi': true,
        'card': false,
        'netbanking': false,
        'wallet': false,
        'emi': false,
        'paylater': false,
      },
      // No UI change: prefill disabled.
    };

    try {
      _razorpay.open(options);
    } catch (e) {
      Fluttertoast.showToast(
        msg: "Error opening Razorpay: $e",
        backgroundColor: Colors.red,
      );
      setState(() => _payInProgress = false);
    }
  }

  Future<void> _openFoodMenu() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FoodMenuPage(
          bookingId: widget.bookingId,
          previouslySelected: selectedFoodItems,
        ),
      ),
    );

    if (result != null && result is Map<String, dynamic>) {
      final items = result["items"] as List<dynamic>? ?? [];
      final total = (result["total_price"] ?? 0).toDouble();
      setState(() {
        selectedFoodItems = items.map<Map<String, dynamic>>((it) {
          final m = Map<String, dynamic>.from(it);
          final qty = (m["quantity"] ?? 0) is int
              ? m["quantity"]
              : int.tryParse(m["quantity"].toString()) ?? 0;
          final price = (m["price"] ?? 0).toDouble();
          return {
            "id": m["id"] ?? m["food_id"] ?? "",
            "name": m["name"] ?? "",
            "price": price,
            "quantity": qty,
            "subtotal": price * qty
          };
        }).toList();
        selectedFoodTotal = total;
      });
    }
  }

  //───────────────────────────── TERMS DIALOG ─────────────────────────────

  void _showTermsDialog() {
    showGeneralDialog(
      context: context,
      barrierLabel: "TermsDialog",
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.4),
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, anim1, anim2) {
        return Align(
          alignment: Alignment.bottomCenter,
          child: Material(
            color: Colors.transparent,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12), // 💠 Frosted blur
                child: Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.2),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        offset: const Offset(0, -3),
                        blurRadius: 15,
                      )
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 🔻 Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "📜 Terms & Conditions",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.white70),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // 🔻 Scrollable content
                      const Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "1️⃣ Bookings are refundable only at the shop.\n\n"
                                "2️⃣ Online or phone refund requests will not be accepted.\n\n"
                                "3️⃣ Time slots must be used within the booked period.\n\n"
                                "4️⃣ Any damage to consoles, controllers, or accessories during gameplay will be charged.\n\n"
                                "5️⃣ Outside food and drinks are not permitted near gaming setups.\n\n"
                                "6️⃣ Management reserves the right to refuse service for misuse or misconduct.\n\n"
                                "✅ By continuing, you confirm that you have read and agree to these terms.",
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14.5,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // 🔻 Accept button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.red,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            setState(() => agreed = true);
                            Navigator.pop(context);
                          },
                          child: const Text(
                            "Accept & Continue",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, anim1, anim2, child) {
        return SlideTransition(
          position: Tween(begin: const Offset(0, 1), end: Offset.zero)
              .animate(CurvedAnimation(
            parent: anim1,
            curve: Curves.easeOutCubic,
          )),
          child: FadeTransition(
            opacity: anim1,
            child: child,
          ),
        );
      },
    );
  }

  // ✅ Only popup behavior, UI text unchanged
  Widget _buildAgreementCheckbox() {
    return GestureDetector(
      onTap: _showTermsDialog,
      child: Container(
        height: 45,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: AppColors.textbox,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Checkbox(
              value: agreed,
              activeColor: AppColors.red,
              checkColor: Colors.white,
              side: const BorderSide(color: Colors.white, width: 1.5),
              onChanged: (_) => _showTermsDialog(),
            ),
            const Expanded(
              child: Text(
                "By paying, you accept our terms. Come on time.",
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13.5,
                  height: 1.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  //──────────────────────────── UI BELOW (unchanged) ─────────────────────────────
  @override
  Widget build(BuildContext context) {
    String iconPath = summaryData["console_icon"] ?? consoleIconUrl;
    if (iconPath.isNotEmpty && !iconPath.startsWith("http")) {
      iconPath = "https://www.merliontek.com/demo_gamecenter/$iconPath";
    }

    return Scaffold(
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0.5,
        shadowColor: AppColors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text("Booking Summary",
            style: TextStyle(
                color: AppColors.white, fontWeight: FontWeight.w600)),
        centerTitle: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.all(14.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildConsoleCard(iconPath),
                const SizedBox(height: 20),
                if (selectedFoodItems.isNotEmpty) ...[
                  _buildFoodSummaryCard(),
                  const SizedBox(height: 20),
                ],
                _buildPriceCard(),
                const SizedBox(height: 20),
                const Text(
                  "Feeling hungry while gaming? 🍔 Click below to order your favorite snacks & drinks!",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 20),
                _buildFoodButton(),
                const SizedBox(height: 30),
                _buildAgreementCheckbox(),
                const SizedBox(height: 20),
                _buildPayButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConsoleCard(String iconPath) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.textbox,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 🎮 Console header
          Row(
            children: [
              if (iconPath.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    iconPath,
                    width: 45,
                    height: 45,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        const Icon(Icons.sports_esports_rounded,
                            color: Colors.white70, size: 40),
                  ),
                )
              else
                const Icon(Icons.sports_esports,
                    color: Colors.white70, size: 45),
              const SizedBox(width: 12),
              Text(
                summaryData["console_name"] ?? "-",
                style: const TextStyle(
                  letterSpacing: 1,
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),

          const Divider(color: Color.fromARGB(187, 255, 255, 255)),
          const SizedBox(height: 16),

          // 🗓️ Console details
          _buildDetailRow(
              Icons.calendar_today, "Date", summaryData["date"] ?? "-"),
          _buildDetailRow(
              Icons.timer, "Duration", summaryData["duration"] ?? "-"),
          _buildDetailRow(Icons.access_time, "Start Time",
              formatTo12Hour(summaryData["start_time"] ?? "00:00")),
          _buildDetailRow(
              Icons.schedule,
              "End Time",
              formatTo12Hour(calculateEndTime(
                  summaryData["start_time"] ?? "00:00",
                  summaryData["duration"] ?? "00:30"))),
          _buildDetailRow(Icons.people, "Players",
              summaryData["no_of_players"]?.toString() ?? "-"),

          const Divider(color: Color.fromARGB(187, 255, 255, 255)),

          // 💰 Console total
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Total",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                _loadingPrice
                    ? "Loading..."
                    : "₹${_finalPrice.toStringAsFixed(2)}",
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPriceCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.textbox,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 10),
          const Text(
            "Price Breakdown",
            style: TextStyle(
              color: AppColors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Divider(color: Color.fromARGB(203, 255, 255, 255)),

          // 🎮 Console section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  "Console Total",
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Colors.white70,
                    fontSize: 15,
                  ),
                ),
              ),
              Text(
                _loadingPrice
                    ? "Loading..."
                    : "₹${_finalPrice.toStringAsFixed(2)}",
                style: const TextStyle(
                  color: AppColors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          // 🍔 Food total (if any)
          if (selectedFoodTotal > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Food Total",
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    "₹${selectedFoodTotal.toStringAsFixed(2)}",
                    style: const TextStyle(
                      color: AppColors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

          const Divider(color: Color.fromARGB(203, 255, 255, 255)),

          // 🧾 Grand total
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Grand Total",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                "₹${combinedTotal.toStringAsFixed(2)}",
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFoodSummaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.textbox,
        borderRadius: BorderRadius.circular(10),
      ),
    child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Food & Beverages",
            style: TextStyle(
              color: AppColors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Divider(color: Color.fromARGB(203, 255, 255, 255)),

          ...selectedFoodItems.map((f) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 🍔 Food name
                  Expanded(
                    flex: 4,
                    child: Text(
                      f['name'],
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),

                  // 🔢 Quantity centered
                  Expanded(
                    flex: 2,
                    child: Center(
                      child: Text(
                        "x${f['quantity']}",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),

                  // 💰 Price
                  Expanded(
                    flex: 3,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        "₹${(f['subtotal'] ?? 0).toStringAsFixed(2)}",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),

          const Divider(color: Color.fromARGB(203, 255, 255, 255)),

          // 🔻 Total row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Total",
                style: TextStyle(
                  color: AppColors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                "₹${selectedFoodTotal.toStringAsFixed(2)}",
                style: const TextStyle(
                  color: AppColors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFoodButton() {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.red,
        padding: const EdgeInsets.symmetric(horizontal: 85, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 4,
        shadowColor: Colors.black.withOpacity(0.4),
      ),
      onPressed: _openFoodMenu,
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.fastfood, color: Colors.white, size: 28),
          SizedBox(width: 10),
          Text("Food & Beverage",
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5)),
        ],
      ),
    );
  }

  Widget _buildPayButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.red,
            padding: const EdgeInsets.symmetric(vertical: 10)),
        onPressed: (_loadingPrice || _payInProgress)
            ? null
            : () {
                if (agreed) {
                  _createOrderAndPay();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text("Please agree the terms and conditions",
                          style: TextStyle(
                              fontSize: 16,
                              color: Colors.white,
                              fontWeight: FontWeight.w600)),
                      backgroundColor:
                          const Color.fromARGB(230, 175, 70, 70),
                      behavior: SnackBarBehavior.floating,
                      margin: const EdgeInsets.symmetric(
                          horizontal: 30, vertical: 20),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                          side: const BorderSide(
                              color: Colors.white24, width: 1)),
                      elevation: 6,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              },
        child: Text(
          _loadingPrice
              ? "Fetching Price..."
              : (_payInProgress ? "Processing..." : "Pay ₹${combinedTotal.toStringAsFixed(2)}"),
          style: const TextStyle(
              fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, color: Colors.white70, size: 18),
          const SizedBox(width: 10),
          Text(title,
              style: const TextStyle(color: Colors.white70, fontSize: 13)),
          const Spacer(),
          Text(value,
              style: const TextStyle(color: Colors.white, fontSize: 13)),
        ],
      ),
    );
  }
}
