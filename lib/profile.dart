import 'dart:io';
import 'package:flutter/material.dart';
import 'package:merlion_game_station/colors.dart';
import 'package:merlion_game_station/editprofile.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String name = "";
  String age = "";
  String mobile = "";
  String location = "";
  String pin = "";
  String profileImage = ""; // profile image path or URL

  @override
  void initState() {
    super.initState();
    _loadUserData(); // load details when page opens
  }

  Future<void> _loadUserData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      name = prefs.getString("fullname") ?? "";
      age = prefs.getString("age") ?? "";
      mobile = prefs.getString("mobile_no") ?? "";
      location = prefs.getString("location") ?? "";
      pin = prefs.getString("pincode") ?? "";
      profileImage = prefs.getString("profile_image") ?? "";
    });
  }

  Future<void> _saveUserData(Map<String, dynamic> updatedData) async {
    final prefs = await SharedPreferences.getInstance();

    if (updatedData['name'] != null) {
      name = updatedData['name'].toString();
      await prefs.setString("fullname", name);
    }
    if (updatedData['age'] != null) {
      age = updatedData['age'].toString();
      await prefs.setString("age", age);
    }
    if (updatedData['mobile'] != null) {
      mobile = updatedData['mobile'].toString();
      await prefs.setString("mobile_no", mobile);
    }
    if (updatedData['location'] != null) {
      location = updatedData['location'].toString();
      await prefs.setString("location", location);
    }
    if (updatedData['pin'] != null) {
      pin = updatedData['pin'].toString();
      await prefs.setString("pincode", pin);
    }
    if (updatedData['profile_image'] != null) {
      profileImage = updatedData['profile_image'].toString();
      await prefs.setString("profile_image", profileImage);
    }

    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Profile",
          style: TextStyle(
            color: AppColors.white,
            fontWeight: FontWeight.w500,
            fontSize: 26,
          ),
        ),
        actions: [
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
                        color: Colors.white, fontWeight: FontWeight.bold),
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
      style: TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.w600),
    ),
    backgroundColor: const Color.fromARGB(230, 175, 70, 70),
    behavior: SnackBarBehavior.floating, // ✅ makes it float
    margin: const EdgeInsets.symmetric(horizontal: 30, vertical: 20), // ✅ adds spacing
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(15), // ✅ rounded corners
      side: const BorderSide(color: Colors.white24, width: 1),
    ),
    elevation: 6, // ✅ adds soft shadow
    duration: const Duration(seconds: 3), // optional
  ),
);

              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                icon: const Icon(Icons.create_outlined,
                    color: AppColors.white, size: 30),
                onPressed: () async {
                  final updatedData = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => EditProfilePage(
                        name: name,
                        age: age,
                        mobile: mobile,
                        location: location,
                        pin: pin,
                      ),
                    ),
                  );

                  if (updatedData != null) {
                    await _saveUserData(updatedData);
                  }
                },
              ),
            ),
            const SizedBox(height: 20),

            // ✅ Profile image (default user.png if empty)
            SizedBox(
              width: 160,
              height: 160,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 85,
                    backgroundColor: Colors.purpleAccent,
                    child: ClipOval(
                      child: _buildProfileImage(),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 50),

            // Details section
            Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.textbox,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.white),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  const Text(
                    "Details",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildDetailRow("Name", name),
                  _buildDetailRow("Age", age),
                  _buildDetailRow("Mobile Number", mobile),
                  _buildDetailRow("Location", location),
                  _buildDetailRow("Password", pin),
                ],
              ),
            ),

            const SizedBox(height: 115),

            Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: Column(
                children: const [
                  Text(
                    "Share | Ratings | Terms & Conditions | Privacy Policy",
                    style: TextStyle(color: AppColors.white, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 6),
                  Text(
                    "App Version: 0.1.0",
                    style: TextStyle(color: AppColors.white, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
Widget _buildProfileImage() {
  try {
    if (profileImage.isNotEmpty) {
      if (profileImage.startsWith("http")) {
        return Image.network(
          profileImage,
          width: 180,
          height: 180,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              Image.asset("assets/images/user.png", fit: BoxFit.cover),
        );
      } else {
        return Image.file(
          File(profileImage),
          width: 180,
          height: 180,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              Image.asset("assets/images/user.png", fit: BoxFit.cover),
        );
      }
    }
  } catch (e) {
    debugPrint("Profile image error: $e");
  }

  return Image.asset(
    "assets/images/user.png",
    width: 180,
    height: 180,
    fit: BoxFit.cover,
  );
}

  static Widget _buildDetailRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title,
              style: const TextStyle(color: AppColors.white, fontSize: 15)),
          Text(value.isNotEmpty ? value : "-",
              style: const TextStyle(color: AppColors.white, fontSize: 15)),
        ],
      ),
    );
  }
}
