import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:merlion_game_station/colors.dart';
import 'package:merlion_game_station/main.dart';
import 'registerapi.dart';

void main() {
  runApp(const CreateaccountApp());
}

class CreateaccountApp extends StatelessWidget {
  const CreateaccountApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Createaccount(),
    );
  }
}

class Createaccount extends StatefulWidget {
  const Createaccount({super.key});

  @override
  State<Createaccount> createState() => _CreateaccountState();
}

class _CreateaccountState extends State<Createaccount> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _pincodeController = TextEditingController();

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      filled: true,
      fillColor: AppColors.textbox,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 12, color: Colors.white30),
      errorStyle: const TextStyle(fontSize: 10, height: 1.1),
    );
  }
Future<void> _handleRegister() async {
  if (!_formKey.currentState!.validate()) return;

  final response = await RegisterApi.registerUser(
    fullName: _nameController.text.trim(),
    age: _ageController.text.trim(),
    mobile: _mobileController.text.trim(),
    location: _locationController.text.trim(),
    pincode: _pincodeController.text.trim(),
  );

  if (!mounted) return;

  final message = (response["message"] ?? "").toString().toLowerCase();

  if (response["success"] == true ||
      message.contains("account created successfully")) {
    // 🟢 Success
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          "🎉 Account created successfully 🆕 ",
          style: TextStyle(
              fontSize: 16, color: Colors.white, fontWeight: FontWeight.w600),
        ),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(color: Colors.white24, width: 1),
        ),
        elevation: 6,
        duration: Duration(seconds: 3),
      ),
    );

    // ✅ Clear inputs
    _nameController.clear();
    _ageController.clear();
    _mobileController.clear();
    _locationController.clear();
    _pincodeController.clear();

    // ✅ Navigate after delay
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const MainApp()),
      );
    }
  } else {
    // 🔴 Already have account or error
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          "       🤝 Already have an account? 👤",
          style: TextStyle(
              fontSize: 16, color: Colors.white, fontWeight: FontWeight.w600),
        ),
        backgroundColor: Color.fromARGB(230, 175, 70, 70),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.symmetric(horizontal: 30, vertical: 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(color: Colors.white24, width: 1),
        ),
        elevation: 6,
        duration: Duration(seconds: 3),
      ),
    );
  }
}

  Widget _buildField(
    String label,
    TextEditingController controller,
    String hint, {
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: AppColors.white, fontSize: 12)),
        const SizedBox(height: 2),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          decoration: _inputDecoration(hint),
          style: TextStyle(color: AppColors.white, fontSize: 12),
          validator: validator,
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        title: const Text(
          "Create Account",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                SizedBox(
                  height: 180,
                  width: 200,
                  child: Image.asset('assets/images/transparentlogo.png'),
                ),
                Text(
                  "Create your account to start booking gaming sessions",
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),

              _buildField(
  "Full Name",
  _nameController,
  "Enter your full name",
  inputFormatters: [
    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z\s]')), // ✅ Only letters & spaces
  ],
  validator: (value) {
    if (value == null || value.isEmpty) {
      return "Please enter  your full name";
    }
    if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(value)) {
      return "Name can contain only alphabets";
    }
    if (value.trim().length < 4) {
      return "Name must be at least 3 characters";
    }
    return null;
  },
),

                _buildField(
  "Age",
  _ageController,
  "Enter your age",
  keyboardType: TextInputType.number,
  inputFormatters: [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(2), // ✅ Only 2 digits allowed
  ],
  validator: (value) {
    if (value == null || value.isEmpty) {
      return "Please enter your age";
    }
    int? age = int.tryParse(value);
    if (age == null || age < 10 || age > 99) {
      return "Enter a valid age between 10 and 99";
    }
    return null;
  },
),

                _buildField(
                  "Mobile Number",
                  _mobileController,
                  "Enter your mobile number",
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10)
                  ],
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return "Please enter your mobile number";
                    }
                    if (value.length != 10) {
                      return "Mobile number must be 10 digits";
                    }
                    return null;
                  },
                ),
                _buildField(
                  "Location",
                  _locationController,
                  "Enter your location",
                   inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z\s]')), // ✅ Only letters & spaces
    ],
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return "Please enter your location";
                    }
                    if (value.length < 4) {
                      return "Location must be at least 3 characters";
                    }
                    return null;
                  },
                ),
               _buildField(
  "Password",
  _pincodeController,
  "Enter your password",
  keyboardType: TextInputType.text,
  inputFormatters: [
    // ❌ Removed digit-only filter
    LengthLimitingTextInputFormatter(20), // optional: limit up to 20 characters
  ],
  validator: (value) {
    if (value == null || value.isEmpty) {
      return "Please enter your password";
    }

    // ✅ Minimum 6 characters, must contain a letter, number, and special char
    if (value.length < 4) {
      return "Password must be at least 6 characters long";
    }

    if (!RegExp(r'^(?=.*[A-Za-z])(?=.*\d)(?=.*[@$!%*#?&]).+$').hasMatch(value)) {
      return "Include at least 1 letter, 1 number & 1 special character";
    }

    return null;
  },
),
                const SizedBox(height: 29),
                SizedBox(
                  height: 38,
                  child: ElevatedButton(
                    onPressed: _handleRegister,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.red,
                      foregroundColor: Colors.white,
                      padding:
                          const EdgeInsets.symmetric(horizontal: 122),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      "Create Account",
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Already have an account?",
                      style:
                          TextStyle(color: AppColors.white, fontSize: 15),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        "Sign in",
                        style: TextStyle(
                          color: const Color.fromARGB(255, 155, 2, 4),
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                          decoration: TextDecoration.underline,
                          decorationColor:
                              const Color.fromARGB(255, 145, 1, 3),
                          decorationThickness: 2,
                        ),
                      ),
                    )
                  ],
                )
              ],
            ),
          ),
        ),
      ),
    );
  }
}
