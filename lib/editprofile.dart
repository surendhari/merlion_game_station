import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:merlion_game_station/colors.dart';
import 'package:shared_preferences/shared_preferences.dart';

class EditProfilePage extends StatefulWidget {
  final String name;
  final String age;
  final String mobile;
  final String location;
  final String pin;

  const EditProfilePage({
    super.key,
    required this.name,
    required this.age,
    required this.mobile,
    required this.location,
    required this.pin,
  });

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController nameCtrl;
  late TextEditingController ageCtrl;
  late TextEditingController mobileCtrl;
  late TextEditingController locationCtrl;
  late TextEditingController pinCtrl;

  File? _profileImage;
  bool _isLoading = false; // 🔹 Loading flag

  @override
  void initState() {
    super.initState();
    nameCtrl = TextEditingController(text: widget.name);
    ageCtrl = TextEditingController(text: widget.age);
    mobileCtrl = TextEditingController(text: widget.mobile);
    locationCtrl = TextEditingController(text: widget.location);
    pinCtrl = TextEditingController(text: widget.pin);
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final pickedFile =
        await picker.pickImage(source: source, imageQuality: 75);
    if (pickedFile != null) {
      setState(() {
        _profileImage = File(pickedFile.path);
      });
    }
  }

  void showCustomSnackBarprofile(BuildContext context) {
    final overlay = Overlay.of(context);
    final overlayEntry = OverlayEntry(
      builder: (context) => Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.green[800],
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle, color: Colors.white, size: 28),
                const SizedBox(width: 12),
                const Text(
                  "🌟 Profile updated successfully 🧩",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    overlay.insert(overlayEntry);
    Future.delayed(const Duration(seconds: 2), () {
      overlayEntry.remove();
    });
  }

  void _showImagePickerOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.primary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library, color: Colors.white),
                title: const Text("Choose from Gallery",
                    style: TextStyle(color: AppColors.white)),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt, color: Colors.white),
                title: const Text("Take a Photo",
                    style: TextStyle(color: AppColors.white)),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _updateProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true); // 🔹 Start loading
    try {
      var request = http.MultipartRequest(
        "POST",
        Uri.parse(
            "https://www.merliontek.com/demo_gamecenter/api/profile/update-image"),
      );

      request.fields["fullname"] = nameCtrl.text;
      request.fields["age"] = ageCtrl.text;
      request.fields["mobile_no"] = mobileCtrl.text;
      request.fields["location"] = locationCtrl.text;
      request.fields["pincode"] = pinCtrl.text;

      if (_profileImage != null) {
        request.files.add(await http.MultipartFile.fromPath(
          "profile_image",
          _profileImage!.path,
        ));
      }

      request.headers["Authorization"] = "Bearer YOUR_TOKEN_HERE";

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      setState(() => _isLoading = false); // 🔹 Stop loading

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final user = data["user"];

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString("fullname", user["fullname"] ?? nameCtrl.text);
        await prefs.setString("age", user["age"] ?? ageCtrl.text);
        await prefs.setString(
            "mobile_no", user["mobile_no"] ?? mobileCtrl.text);
        await prefs.setString("location", user["location"] ?? locationCtrl.text);
        await prefs.setString("pincode", user["pincode"] ?? pinCtrl.text);
        await prefs.setString("profile_image", user["profile_image"] ?? "");

        showCustomSnackBarprofile(context);

        Navigator.pop(context, {
          'name': user["fullname"] ?? nameCtrl.text,
          'age': user["age"] ?? ageCtrl.text,
          'mobile': user["mobile_no"] ?? mobileCtrl.text,
          'location': user["location"] ?? locationCtrl.text,
          'pin': user["pincode"] ?? pinCtrl.text,
          'profile_image': user["profile_image"] ?? "",
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to update: ${response.statusCode}"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false); // 🔹 Stop loading on error
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    }
  }

  String? _validateName(String? value) {
    if (value == null || value.isEmpty) return 'Full name required';
    if (!RegExp(r'^[a-zA-Z ]+$').hasMatch(value)) return 'Only letters & spaces';
    return null;
  }

  String? _validateNumber(String? value, String fieldName) {
    if (value == null || value.isEmpty) return '$fieldName required';
    if (!RegExp(r'^\d+$').hasMatch(value)) return 'Only numbers allowed';
    if (fieldName == "Mobile Number" && value.length != 10) {
      return "Mobile number must be 10 digits";
    }
    if (fieldName == "Pin Code" && value.length != 6) {
      return "Pin code must be 6 digits";
    }
    if (fieldName == "Age") {
      final age = int.tryParse(value) ?? 0;
      if (age < 10 || age > 99) {
        return "Age must be between 10 and 100";
      }
    }
    return null;
  }

  String? _validateLocation(String? value) {
    if (value == null || value.isEmpty) return 'Location required';
    if (!RegExp(r'^[a-zA-Z ]+$').hasMatch(value)) return 'Only letters & spaces';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          backgroundColor: AppColors.primary,
          appBar: AppBar(
            backgroundColor: AppColors.primary,
            title: const Text("Edit Profile",
                style: TextStyle(color: AppColors.white)),
            iconTheme: const IconThemeData(color: AppColors.white),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _showImagePickerOptions,
                    child: Center(
                      child: _profileImage != null
                          ? CircleAvatar(
                              radius: 60,
                              backgroundImage: FileImage(_profileImage!),
                            )
                          : const CircleAvatar(
                              radius: 60,
                              backgroundColor: Colors.white24,
                              child: Icon(Icons.person,
                                  size: 85, color: Colors.white),
                            ),
                    ),
                  ),
                  const SizedBox(height: 40),
                  _buildTextFormField(
                      "Full Name", "Enter your full name", nameCtrl, _validateName),
                  const SizedBox(height: 10),
                  _buildTextFormField(
                      "Age", "Enter your age", ageCtrl,
                      (v) => _validateNumber(v, 'Age'),
                      keyboardType: TextInputType.number),
                  const SizedBox(height: 10),
                  _buildTextFormField(
                      "Mobile Number", "Enter mobile your number", mobileCtrl,
                      (v) => _validateNumber(v, 'Mobile Number'),
                      keyboardType: TextInputType.number),
                  const SizedBox(height: 10),
                  _buildTextFormField("Location", "Enter your location",
                      locationCtrl, _validateLocation),
                  const SizedBox(height: 10),
                // 🔑 Password Field (Updated)
Padding(
  padding: const EdgeInsets.symmetric(vertical: 8.0),
  child: StatefulBuilder(
    builder: (context, setState) {
     // bool _obscurePassword = true;

      return TextFormField(
        controller: pinCtrl,
       // obscureText: _obscurePassword,
        keyboardType: TextInputType.text,
        style: const TextStyle(color: Colors.white, fontSize: 14),
        maxLength: 20, // optional limit
        validator: (value) {
          if (value == null || value.isEmpty) {
            return "Please enter your password";
          }
          if (value.length < 6) {
            return "Password must be at least 6 characters long";
          }
          if (!RegExp(r'^(?=.*[A-Za-z])(?=.*\d)(?=.*[@$!%*#?&]).+$')
              .hasMatch(value)) {
            return "Include at least 1 letter, 1 number & 1 special character";
          }
          return null;
        },
        decoration: InputDecoration(
          counterText: "",
          labelText: "Password",
          hintText: "Enter your password",
          labelStyle: const TextStyle(color: Colors.white70),
          hintStyle: const TextStyle(color: Colors.white54),
          filled: true,
          fillColor: AppColors.textbox,
         
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: Colors.grey, width: 1.2),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: Colors.white, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: AppColors.red, width: 1.5),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: AppColors.red, width: 1.5),
          ),
        ),
      );
    },
  ),
),

                  const SizedBox(height: 20),
                  SizedBox(
                    height: 50,
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.red,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: _isLoading ? null : _updateProfile,
                      child: const Text(
                        "Submit",
                        style: TextStyle(
                            color: AppColors.white,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 90),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12.0),
                    child: Column(
                      children: [
                        Text(
                          "Share | Ratings | Terms & Conditions | Privacy Policy",
                          style:
                              TextStyle(color: AppColors.white, fontSize: 14),
                          textAlign: TextAlign.center,
                        ),
                        SizedBox(height: 6),
                        Text(
                          "App Version: 0.1.0",
                          style:
                              TextStyle(color: AppColors.white, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // 🔹 Loader overlay when uploading
        if (_isLoading)
          Container(
            color: Colors.black54,
            child: const Center(
              child: CircularProgressIndicator(
                color: Colors.white,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTextFormField(
      String label,
      String hint,
      TextEditingController controller,
      String? Function(String?) validator,
      {TextInputType keyboardType = TextInputType.text}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: TextFormField(
        controller: controller,
        validator: validator,
        keyboardType: keyboardType,
        style: const TextStyle(color: Colors.white, fontSize: 14),
        maxLength: label == "Mobile Number"
            ? 10
            : label == "Pin Code"
                ? 6
                : label == "Age"
                    ? 2
                    : null,
        decoration: InputDecoration(
          counterText: "",
          labelText: label,
          hintText: hint,
          labelStyle: const TextStyle(color: Colors.white70),
          hintStyle: const TextStyle(color: Colors.white54),
          filled: true,
          fillColor: AppColors.textbox,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: Colors.grey, width: 1.2),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide:
                const BorderSide(color: Color.fromARGB(255, 250, 250, 250), width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: AppColors.red, width: 1.5),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: AppColors.red, width: 1.5),
          ),
        ),
      ),
    );
  }
}
