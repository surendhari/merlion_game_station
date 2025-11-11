import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:merlion_game_station/colors.dart';

class FoodMenuPage extends StatefulWidget {
  final String bookingId;
  final List<Map<String, dynamic>>? previouslySelected; // ✅ added
  const FoodMenuPage({
    super.key,
    required this.bookingId,
    this.previouslySelected,
  });

  @override
  State<FoodMenuPage> createState() => _FoodMenuPageState();
}

class _FoodMenuPageState extends State<FoodMenuPage> {
  List<Map<String, dynamic>> foodItems = [];
  bool isLoading = true;
  bool hasError = false;

  @override
  void initState() {
    super.initState();
    fetchFoodItems();
  }

  Future<void> fetchFoodItems() async {
    try {
      final response = await http.get(
        Uri.parse('https://www.merliontek.com/demo_gamecenter/api/fandb/list'),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data["success"] == true && data["data"] != null) {
          final List<dynamic> items = data["data"];
          final activeItems =
              items.where((item) => item["status"] == 1).toList();

          setState(() {
            foodItems = activeItems.map<Map<String, dynamic>>((item) {
              return {
                "id": item["id"] ?? "",
                "name": item["name"] ?? "Unnamed",
                "price": double.tryParse(item["price"].toString()) ?? 0.0,
                "image": item["food_image"] ?? "",
                "selected": false,
                "quantity": 0,
              };
            }).toList();

            // ✅ Restore previous selections
            if (widget.previouslySelected != null &&
                widget.previouslySelected!.isNotEmpty) {
              for (var prev in widget.previouslySelected!) {
                final index = foodItems.indexWhere(
                    (item) => item["id"].toString() == prev["id"].toString());
                if (index != -1) {
                  foodItems[index]["selected"] = true;
                  foodItems[index]["quantity"] =
                      prev["quantity"] ?? 1;
                }
              }
            }

            isLoading = false;
          });
        } else {
          setState(() {
            hasError = true;
            isLoading = false;
          });
        }
      } else {
        setState(() {
          hasError = true;
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        hasError = true;
        isLoading = false;
      });
      print("❌ Fetch Error: $e");
    }
  }

  double get totalPrice {
    return foodItems.fold(0.0, (sum, item) {
      final price = (item["price"] ?? 0).toDouble();
      final qty = (item["quantity"] ?? 0);
      if (qty is int) {
        return sum + (price * qty);
      } else {
        return sum;
      }
    });
  }

  int get totalItems {
    return foodItems.fold(0, (sum, item) {
      final qty = (item["quantity"] ?? 0);
      if (qty is int) {
        return sum + qty;
      } else {
        return sum;
      }
    });
  }

  void toggleSelection(int index) {
    setState(() {
      bool selected = foodItems[index]["selected"] ?? false;
      foodItems[index]["selected"] = !selected;
      foodItems[index]["quantity"] = selected ? 0 : 1;
    });
  }

  void incrementQty(int index) {
    setState(() {
      int qty = (foodItems[index]["quantity"] ?? 0) as int;
      foodItems[index]["quantity"] = qty + 1;
    });
  }

  void decrementQty(int index) {
    setState(() {
      int qty = (foodItems[index]["quantity"] ?? 0) as int;
      if (qty > 1) {
        foodItems[index]["quantity"] = qty - 1;
      } else {
        foodItems[index]["quantity"] = 0;
        foodItems[index]["selected"] = false;
      }
    });
  }

  /// ✅ Sends selected data + bookingId + total_price to Booking Summary
  void onProceed() {
    final selectedItems = foodItems
        .where((item) =>
            (item["selected"] ?? false) && ((item["quantity"] ?? 0) as int) > 0)
        .toList();

    if (selectedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.orange,
          content: Text("⚠️ Please select at least one food item."),
        ),
      );
      return;
    }

    // ✅ Send all details to previous page (Booking Summary)
    Navigator.pop(context, {
      "booking_id": widget.bookingId,
      "items": selectedItems,
      "total_price": totalPrice,
      "total_quantity": totalItems,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E0E0E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0E0E),
        centerTitle: true,
        elevation: 0.5,
        shadowColor: AppColors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/images/Bits_and_bites.png', height: 85, width: 85),
            const SizedBox(width: 12),
            const Text(
              "Bits & Bites",
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.red))
          : hasError
              ? const Center(
                  child: Text(
                    "⚠️ Failed to load menu. Please try again later.",
                    style: TextStyle(color: Colors.white),
                  ),
                )
              : Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 17),
                  child: GridView.builder(
                    physics: const BouncingScrollPhysics(),
                    itemCount: foodItems.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 16,
                      childAspectRatio: .60,
                    ),
                    itemBuilder: (context, index) {
                      final item = foodItems[index];
                      final bool selected = item["selected"] ?? false;
                      final int qty = (item["quantity"] ?? 0) as int;

                      return GestureDetector(
                        onTap: () {
                          if (!selected) toggleSelection(index);
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A1A1A),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? Colors.red
                                  : Colors.white.withOpacity(0.5),
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(10)),
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: item["image"].isNotEmpty
                                            ? Image.network(
                                                item["image"],
                                                fit: BoxFit.cover,
                                                errorBuilder:
                                                    (context, error, stackTrace) =>
                                                        const Icon(
                                                            Icons.broken_image,
                                                            color: Colors.grey,
                                                            size: 100),
                                              )
                                            : Container(
                                                color: Colors.grey[900],
                                                child: const Icon(Icons.fastfood,
                                                    color: Colors.white54,
                                                    size: 60),
                                              ),
                                      ),
                                      if (selected)
                                        Container(
                                          color: Colors.black38,
                                          child: const Center(
                                            child: Icon(Icons.check_circle,
                                                color: Colors.white, size: 40),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 0, vertical: 2),
                                child: Column(
                                  children: [
                                    Text(
                                      item["name"],
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      "₹${(item["price"] ?? 0).toStringAsFixed(2)}",
                                      style: const TextStyle(
                                          color: Color.fromARGB(
                                              255, 8, 205, 80),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w900),
                                    ),
                                    selected
                                        ? Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              IconButton(
                                                icon: const Icon(
                                                    Icons
                                                        .remove_circle_outline,
                                                    color: Colors.red,
                                                    size: 22),
                                                onPressed: () =>
                                                    decrementQty(index),
                                              ),
                                              Text(
                                                qty.toString(),
                                                style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 16),
                                              ),
                                              IconButton(
                                                icon: const Icon(
                                                    Icons.add_circle_outline,
                                                    color: Colors.green,
                                                    size: 22),
                                                onPressed: () =>
                                                    incrementQty(index),
                                              ),
                                            ],
                                          )
                                        : const Text("Tap to Add",
                                            style: TextStyle(
                                                color: Colors.white54,
                                                fontSize: 11)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 3),
        decoration: const BoxDecoration(
          color: Colors.red,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Items: $totalItems | Total: ₹${totalPrice.toStringAsFixed(2)}",
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    totalItems > 0 ? Colors.green : Colors.grey.shade700,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: totalItems > 0 ? onProceed : null,
              child: const Text(
                "Proceed",
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
