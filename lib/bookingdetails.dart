import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:merlion_game_station/colors.dart';
import 'package:intl/intl.dart';
import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;
import 'package:open_filex/open_filex.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';

class BookingDetailsPage extends StatefulWidget {
  final int bookingId;
  final String mobileNo;

  const BookingDetailsPage({
    super.key,
    required this.bookingId,
    required this.mobileNo,
    required booking,
  });

  @override
  State<BookingDetailsPage> createState() => _BookingDetailsPageState();
}

class _BookingDetailsPageState extends State<BookingDetailsPage> {
  late Future<Map<String, dynamic>> _bookingDetails;

  @override
  void initState() {
    super.initState();
    _bookingDetails = fetchBookingDetails(widget.bookingId, widget.mobileNo);
  }

  Future<Map<String, dynamic>> fetchBookingDetails(int bookingId, String mobileNo) async {
    final url =
        "https://www.merliontek.com/demo_gamecenter/api/booking-history?mobile_no=$mobileNo";

    final response = await http.get(Uri.parse(url));

    if (response.statusCode == 200) {
      final data = json.decode(response.body);

      final List allBookings = [
        ...(data['upcoming'] ?? []),
        ...(data['past'] ?? []),
      ];

      final booking = allBookings.firstWhere(
        (b) => b['id'] == bookingId,
        orElse: () => {},
      );

      if (booking.isEmpty) {
        throw Exception("Booking not found");
      }

      return booking;
    } else {
      throw Exception("Failed to load booking history: ${response.statusCode}");
    }
  }

  Color getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case "completed":
        return Colors.green;
      case "cancelled":
        return Colors.red;
      case "pending":
        return Colors.orange;
      case "upcoming":
        return const Color.fromARGB(197, 241, 74, 74);
      default:
        return Colors.blueGrey;
    }
  }

  String formatTo12Hour(String time) {
    try {
      final parsed = DateFormat('HH:mm').parse(time);
      return DateFormat('hh:mm a').format(parsed);
    } catch (e) {
      return time;
    }
  }

  String calculateDuration(String start, String end) {
    try {
      final startParts = start.split(":").map(int.parse).toList();
      final endParts = end.split(":").map(int.parse).toList();

      final startMinutes = startParts[0] * 60 + startParts[1];
      final endMinutes = endParts[0] * 60 + endParts[1];

      final diff = endMinutes - startMinutes;
      if (diff <= 0) return "0h 0m";

      final hours = diff ~/ 60;
      final minutes = diff % 60;

      return "${hours}h ${minutes}m";
    } catch (e) {
      return "0h 0m";
    }
  }

Future<void> _generatePdf(Map<String, dynamic> booking, BuildContext context) async {
  final pdf = pw.Document();

  // ✅ Load logo
  final logoBytes = await rootBundle.load('assets/images/Merlion-Game-Station-mobile.png');
  final logo = pw.MemoryImage(logoBytes.buffer.asUint8List());

  final consoleName = booking["console_name"] ?? "Unknown Console";
  final date = booking["date"] ?? "";
  String startTime = booking["start_time"] ?? "";
  String endTime = booking["end_time"] ?? "";
  String duration = booking["duration"] ?? "";

  if (duration.isEmpty || duration.toLowerCase() == "n/a") {
    duration = calculateDuration(startTime, endTime);
  }
  try {
    startTime = DateFormat("hh:mm a").format(DateFormat("HH:mm").parse(startTime));
    endTime = DateFormat("hh:mm a").format(DateFormat("HH:mm").parse(endTime));
  } catch (_) {}

  final players = "${booking["no_of_players"] ?? "0"} Player(s)";
  final consolePrice = booking["total_cost"]?.toString() ?? "0";

  // ✅ Safe food parsing
  final List foodItems = booking["fandb_items"] is List ? booking["fandb_items"] : [];
  double foodTotal = 0;
  final List<List<dynamic>> foodRows = [];

  for (int i = 0; i < foodItems.length; i++) {
    final f = foodItems[i];
    final qty = int.tryParse(f["quantity"]?.toString() ?? "0") ?? 0;
    final price = double.tryParse(f["price"]?.toString() ?? "0") ?? 0;
    foodTotal += qty * price;

    foodRows.add([
      (i + 1).toString(),
      f["name"] ?? "",
      qty.toString(),
      price.toStringAsFixed(2),
    ]);
  }

  final grandTotal = (double.tryParse(consolePrice) ?? 0) + foodTotal;

  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(20),
      footer: (ctx) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text("Page ${ctx.pageNumber} of ${ctx.pagesCount}",
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
      ),
      build: (context) => [
        // ✅ Header
        pw.Center(
          child: pw.Column(
            children: [
              pw.Image(logo, width: 70, height: 70),
              pw.SizedBox(height: 3),
              pw.Text("Merlion Game Station",
                  style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
              pw.Text("Booking Invoice",
                  style: pw.TextStyle(fontSize: 11, color: PdfColors.grey600)),
            ],
          ),
        ),
        pw.Divider(),

        // ✅ Booking Details Box
        pw.Container(
          decoration: pw.BoxDecoration(
            color: PdfColors.grey100,
            borderRadius: pw.BorderRadius.circular(8),
            border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
          ),
          padding: const pw.EdgeInsets.all(10),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text("Booking Details",
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
              _buildRow("Console", consoleName),
              _buildRow("Date", date),
              _buildRow("Duration", duration),
              _buildRow("Time", "$startTime - $endTime"),
              _buildRow("Players", players),
              pw.Divider(),
              _buildRow("Console Price", "$consolePrice"),
            ],
          ),
        ),

        // ✅ Food Table in SAME PAGE (if space) — then auto goes to next page
        if (foodRows.isNotEmpty) ...[
          pw.SizedBox(height: 15),
          pw.Text("Food & Beverage",
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),

          pw.Table.fromTextArray(
            headers: ["S.No", "Item", "Qty", "Price"],
            data: foodRows,
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            cellStyle: const pw.TextStyle(fontSize: 10),
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.3),
            columnWidths: {
              0: const pw.FlexColumnWidth(0.5),
              1: const pw.FlexColumnWidth(2),
              2: const pw.FlexColumnWidth(1),
              3: const pw.FlexColumnWidth(1),
            },
          ),

          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text("Food Total: ${foodTotal.toStringAsFixed(2)}",
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
          ),
        ],

        // ✅ Grand Total
        pw.SizedBox(height: 10),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text("Grand Total: ${grandTotal.toStringAsFixed(2)}",
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16, color: PdfColors.red)),
        ),
      
    
  

  
      // Footer Address
          pw.SizedBox(height: 18),
          pw.Divider(),
          pw.SizedBox(height: 6),
          pw.Center(
            child: pw.Column(
              children: [
                pw.Text(
                  "3/162, Mettur Main Rd, Barathi Nagar, TK, Pachanampatti,Omalur, Tamil Nadu 636455 ",
                  style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 10),
                  textAlign: pw.TextAlign.center,
                ),
                pw.Text(
                  "Phone: 95850 69933",
                  style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 10),
                  textAlign: pw.TextAlign.center,
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  "Thank you for choosing Merlion Game Station!",
                  style: pw.TextStyle(
                    color: PdfColors.red,
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

   // ✅ Save & Open PDF
  final dir = await getApplicationDocumentsDirectory();
  final file = File("${dir.path}/booking_invoice.pdf");
  await file.writeAsBytes(await pdf.save());
  await OpenFilex.open(file.path);
}

    

  pw.Widget _buildRow(String title, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(title, style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 11)),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text(
                value,
                style: pw.TextStyle(
                  color: PdfColors.black,
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                ),
                textAlign: pw.TextAlign.right,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // ⚠️ UI not changed at all
    return Scaffold(
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: const BackButton(color: AppColors.white),
        title: const Text(
          "Booking Details",
          style: TextStyle(
            color: AppColors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.print, color: Colors.white),
            onPressed: () async {
              final details = await _bookingDetails;
              await _generatePdf(details, context);
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(
            color: Colors.grey.shade400,
            height: 0.5,
          ),
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _bookingDetails,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: Colors.white));
          } else if (snapshot.hasError) {
            return Center(
              child: Text(
                "Error: ${snapshot.error}",
                style: const TextStyle(color: Colors.red),
              ),
            );
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(
              child: Text("No booking details found",
                  style: TextStyle(color: Colors.white)),
            );
          }

          final booking = snapshot.data!;
          final consoleName = booking["console_name"] ?? "Unknown Console";
          final sessionHours = "${booking["session_hours"] ?? ""} Hours session";
          final date = booking["date"] ?? "";

          final startTime = formatTo12Hour(booking["start_time"] ?? "");
          final endTime = formatTo12Hour(booking["end_time"] ?? "");
          final time = "$startTime - $endTime";

          final players = "${booking["no_of_players"] ?? "0"} Player(s)";
          final status = booking["status_label"] ?? "";
          final consolePrice = booking["total_cost"] ?? "0";
          final imageUrl = booking["console_icon"] ?? "";

          String duration = booking["duration"] ?? "";
          if (duration.isEmpty) {
            duration = calculateDuration(
              booking["start_time"] ?? "00:00",
              booking["end_time"] ?? "00:00",
            );
          }

          final List foodItems = booking["fandb_items"] ?? [];

          double foodTotal = 0;
          for (var item in foodItems) {
            double price = double.tryParse(item["price"]?.toString() ?? "0") ?? 0;
            int qty = int.tryParse(item["quantity"]?.toString() ?? "1") ?? 1;
            foodTotal += price * qty;
          }

          final double grandTotal =
              (double.tryParse(consolePrice.toString()) ?? 0) + foodTotal;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Console",
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),

                Card(
                  color: AppColors.textbox,
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(7),
                    side: BorderSide(color: AppColors.white, width: 0.5),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: imageUrl.isNotEmpty
                                  ? Image.network(
                                      imageUrl,
                                      width: 60,
                                      height: 60,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) =>
                                          Container(
                                            width: 60,
                                            height: 60,
                                            color: Colors.grey.shade700,
                                            child: const Icon(Icons.image_not_supported, color: Colors.white),
                                          ),
                                    )
                                  : Container(
                                      width: 60,
                                      height: 60,
                                      color: Colors.grey.shade700,
                                      child: const Icon(Icons.videogame_asset, color: Colors.white),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(consoleName,
                                      style: const TextStyle(
                                          color: AppColors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold)),
                                  Text(sessionHours,
                                      style: const TextStyle(
                                          color: Colors.grey, fontSize: 14)),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 3),
                              decoration: BoxDecoration(
                                color: getStatusColor(status).withOpacity(0.2),
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Text(
                                status,
                                style: TextStyle(
                                    color: getStatusColor(status),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        detailRow(Icons.calendar_today_outlined, "Date", date),
                        detailRow(Icons.access_time, "Duration", duration),
                        detailRow(Icons.access_time, "Time", time),
                        detailRow(Icons.person, "Players", players),
                        detailRow(Icons.currency_rupee, "Console Price", "₹$consolePrice"),
                      ],
                    ),
                  ),
                ),

                if (foodItems.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const Text(
                    "Ordered Food",
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Card(
                    color: AppColors.textbox,
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                      side: BorderSide(color: AppColors.white, width: 0.5),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: foodItems.map((food) {
                          final name = food["name"] ?? "Unnamed Item";
                          final qty = food["quantity"]?.toString() ?? "1";
                          final price = food["price"]?.toString() ?? "0";
                          final img = food["image"] ?? "";

                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: img.isNotEmpty
                                      ? Image.network(
                                          img,
                                          width: 50,
                                          height: 50,
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error, stackTrace) =>
                                              Container(
                                                width: 50,
                                                height: 50,
                                                color: Colors.grey.shade700,
                                                child: const Icon(Icons.image_not_supported, color: Colors.white),
                                              ),
                                        )
                                      : Container(
                                          width: 50,
                                          height: 50,
                                          color: Colors.grey.shade700,
                                          child: const Icon(Icons.fastfood, color: Colors.white),
                                        ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(name,
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 15)),
                                      Text("Qty: $qty",
                                          style: const TextStyle(
                                              color: Colors.grey, fontSize: 13)),
                                    ],
                                  ),
                                ),
                                Text("₹$price",
                                    style: const TextStyle(
                                        color: Color.fromARGB(255, 248, 85, 73),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15)),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 20),
                Card(
                  color: AppColors.textbox,
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(7),
                    side: BorderSide(color: AppColors.white, width: 0.5),
                  ),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 25),
                    child: Row(
                      children: [
                        SizedBox(
                          height: 30,
                          width: 30,
                          child: Image.asset(
                            "assets/images/money.png",
                            errorBuilder: (context, error, stackTrace) {
                              return const Icon(Icons.image_not_supported,
                                  color: Colors.white, size: 20);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          "Total Amount",
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600),
                        ),
                        const Spacer(),
                        Text(
                          "₹${grandTotal.toStringAsFixed(2)}",
                          style: const TextStyle(
                              color: Color.fromARGB(255, 248, 85, 73),
                              fontSize: 18,
                              fontWeight: FontWeight.bold),
                        )
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: Colors.grey, size: 18),
          const SizedBox(width: 10),
          Text(label,
              style: const TextStyle(color: Colors.grey, fontSize: 14)),
          const Spacer(),
          Text(value,
              style: const TextStyle(color: AppColors.white, fontSize: 14)),
        ],
      ),
    );
  }
}
